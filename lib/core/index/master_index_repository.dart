/// مستودع فهرس شامل مُنشأ من ملفات الأصول (assets/) المحلية فقط.
///
/// لا يحتوي على أي طلبات شبكة. يبني الفهرس مرةً واحدة عند أول تشغيل
/// أو عند تغير بصمة المحتوى (FNV-1a)، ويُبحث فيه في الذاكرة بلا FTS5.
/// البناء محجوب بـ Completer: الاستدعاءات المتزامنة تنتظر نفس البناء،
/// ويمكن إعادة فتح المستودع بأمان بعد `close()`.
library;

import 'dart:async';
import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'package:noor/core/assets/asset_text_reader.dart';

import 'models/index_entry.dart';
import 'domain/search_normalizer.dart';

export 'models/index_entry.dart';

/// مفتاح أصل الفهرس الموحّد. يُقرأ من Flutter AssetBundle (لا `dart:io File`).
const String kMasterIndexAssetKey = 'assets/data/master_index.json';

/// بادئة ثابتة تُدمج مع بصمة المحتوى؛ تُزاد عند تغيير شكل السجلات.
const String kMasterIndexFingerprintSchema = 'master_index_v2|in_memory_v1';

/// طلب بحث واحد في الفهرس المحلي.
typedef IndexSearchRequest = ({
  String text,
  Set<IndexCategory> kinds,
  int limit,
});

/// نتيجة بحث واحدة في الفهرس المحلي.
final class SearchHit {
  const SearchHit({
    required this.recordId,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.reference,
    required this.target,
    required this.score,
  });

  final String recordId;
  final IndexCategory kind;
  final String title;
  final String subtitle;
  final String body;
  final String reference;
  final String target;

  /// درجة صلة محسوبة محليًا (الأصغر أفضل).
  final double score;
}

/// الحد الافتراضي/الأقصى لعدد نتائج البحث.
const int kDefaultSearchLimit = 20;
const int kMaxSearchLimit = 50;

/// حالات الفهرس الممكنة.
enum IndexBuildStatus { idle, building, ready, failed }

/// ملخص عملية البناء.
final class IndexBuildSummary {
  const IndexBuildSummary({
    required this.status,
    required this.recordCounts,
    required this.builtAtUtc,
    required this.durationMs,
    required this.fingerprint,
  });

  final IndexBuildStatus status;
  final Map<IndexCategory, int> recordCounts;
  final DateTime builtAtUtc;
  final int durationMs;

  /// بصمة محتوى الملفات المصدرية؛ تتغير فتفرض إعادة البناء.
  final String fingerprint;

  factory IndexBuildSummary.fromBuildState(IndexBuildState state) {
    final ready = state is IndexReady ? state.summary : null;
    return IndexBuildSummary(
      status: ready?.status ?? IndexBuildStatus.idle,
      recordCounts: ready?.recordCounts ?? const <IndexCategory, int>{},
      builtAtUtc: ready?.builtAtUtc ?? DateTime.now(),
      durationMs: ready?.durationMs ?? 0,
      fingerprint: ready?.fingerprint ?? '',
    );
  }
}

/// حالة الفهرس ككل.
sealed class IndexBuildState {
  const IndexBuildState();
}

/// لم يُبنَ بعد.
final class IndexIdle extends IndexBuildState {
  const IndexIdle();
}

/// جارٍ البناء.
final class IndexBuilding extends IndexBuildState {
  const IndexBuilding();
}

/// جاهز للبحث.
final class IndexReady extends IndexBuildState {
  final IndexBuildSummary summary;
  const IndexReady(this.summary);
}

/// فشل البناء.
final class IndexFailed extends IndexBuildState {
  final String message;
  const IndexFailed(this.message);
}

/// العقد الرئيسي المسؤول عن بناء الفهرس 100% بدون إنترنت
/// وتوفير خدمات البحث المحلي.
final class MasterIndexRepository {
  MasterIndexRepository._internal({AssetTextReader? reader})
    : _reader = reader ?? const RootBundleAssetTextReader();
  static final MasterIndexRepository _instance =
      MasterIndexRepository._internal();

  /// يبني مثيلًا بمقرئ أصول محقون (للاختبارات أو تعطيل AssetBundle).
  factory MasterIndexRepository({AssetTextReader? reader}) {
    if (reader != null) return MasterIndexRepository._internal(reader: reader);
    return _instance;
  }

  final AssetTextReader _reader;

  Database? _db;
  final List<IndexEntry> _entries = <IndexEntry>[];
  bool _built = false;
  String _currentFingerprint = '';
  String _sourceText = '';
  DateTime _builtAtUtc = DateTime.now();
  int _durationMs = 0;
  IndexBuildState _state = const IndexIdle();

  /// حاجز البناء: كل من يستدعي `ensureBuilt` في نفس اللحظة ينتظر نفس المستقبل.
  Completer<void>? _buildCompleter;
  StreamController<IndexBuildState> _stateController =
      StreamController<IndexBuildState>.broadcast();

  /// الحالة الحالية (مناسبة لـ initialData في StreamBuilder).
  IndexBuildState get state => _state;

  /// تيار تغيّر الحالة: خامل ← بناء ← جاهز/فاشل.
  Stream<IndexBuildState> get states => _stateController.stream;

  /// البصمة الحالية لملفات المصدر؛ تتغير فتفرض إعادة البناء.
  String get fingerprint => _currentFingerprint;

  /// البصمة الحالية (اسم بديل موحّد لـ `fingerprint`).
  String get currentFingerprint => _currentFingerprint;

  final _recordCountsMap = <IndexCategory, int>{};

  /// ملخص آخر بناء ناجح، أو null إن لم يُبنَ بعد.
  Future<IndexBuildSummary?> summary() async {
    if (!_built) return null;
    return IndexBuildSummary(
      status: IndexBuildStatus.ready,
      recordCounts: Map<IndexCategory, int>.from(_recordCountsMap),
      builtAtUtc: _builtAtUtc,
      durationMs: _durationMs,
      fingerprint: _currentFingerprint,
    );
  }

  /// يبني الفهرس إن لم يكن مبنيًا أو إن تغيرت بصمة المصادر.
  /// الاستدعاء المتزامن لا يبدأ بناءً ثانيًا.
  Future<void> ensureBuilt() => _guardedBuild(force: false);

  /// يفرض إعادة بناء كاملة (يُستدعى من زر «إعادة فهرسة»).
  Future<void> rebuild() => _guardedBuild(force: true);

  Future<void> _guardedBuild({required bool force}) {
    final pending = _buildCompleter;
    if (pending != null) return pending.future;
    if (!force && _built && _currentFingerprint == computeFingerprint()) {
      return Future<void>.value();
    }
    final completer = Completer<void>();
    _buildCompleter = completer;
    unawaited(_performBuild(completer, force: force));
    return completer.future;
  }

  Future<void> _performBuild(
    Completer<void> completer, {
    required bool force,
  }) async {
    _emitState(const IndexBuilding());
    final stopwatch = Stopwatch()..start();
    try {
      final loaded = await _loadEntries();
      final fingerprint = computeFingerprint();
      if (!force && _built && _currentFingerprint == fingerprint) {
        _emitState(
          IndexReady(
            IndexBuildSummary(
              status: IndexBuildStatus.ready,
              recordCounts: Map<IndexCategory, int>.from(_recordCountsMap),
              builtAtUtc: _builtAtUtc,
              durationMs: _durationMs,
              fingerprint: _currentFingerprint,
            ),
          ),
        );
        return;
      }
      if (loaded.isEmpty) {
        _clearBuiltState();
        _emitState(
          const IndexFailed('تعذّر تحميل الفهرس: لا سجلات صالحة في ملف الأصل.'),
        );
        return;
      }

      _entries
        ..clear()
        ..addAll(loaded);
      _recordCountsMap.clear();
      for (final e in _entries) {
        _recordCountsMap[e.category] = (_recordCountsMap[e.category] ?? 0) + 1;
      }

      _currentFingerprint = fingerprint;
      _builtAtUtc = DateTime.now().toUtc();
      _durationMs = stopwatch.elapsedMilliseconds;
      _built = true;
      _emitState(
        IndexReady(
          IndexBuildSummary(
            status: IndexBuildStatus.ready,
            recordCounts: Map<IndexCategory, int>.from(_recordCountsMap),
            builtAtUtc: _builtAtUtc,
            durationMs: _durationMs,
            fingerprint: _currentFingerprint,
          ),
        ),
      );
    } on Object catch (error) {
      _clearBuiltState();
      _emitState(IndexFailed('تعذّر تحميل الفهرس: $error'));
    } finally {
      if (!completer.isCompleted) completer.complete();
      _buildCompleter = null;
    }
  }

  void _emitState(IndexBuildState next) {
    _state = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  void _clearBuiltState() {
    _entries.clear();
    _recordCountsMap.clear();
    _built = false;
    _currentFingerprint = '';
  }

  /// بصمة FNV-1a حتمية لمحتوى أصل الفهرس المقروء فعليًا.
  /// قبل أول قراءة تُعاد بادئة الإصدار فقط؛ لا تُخترع بصمة ثابتة للأصل.
  String computeFingerprint() {
    final source = _sourceText;
    if (source.isEmpty) return kMasterIndexFingerprintSchema;
    var hash = 0x811c9dc5;
    final input = '$kMasterIndexFingerprintSchema|$source';
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// يحمّل السجلات من Flutter AssetBundle عبر [AssetTextReader].
  ///
  /// لا يوجد بديل صامت من القرص في الإنتاج؛ الحقن صريح للاختبارات فقط.
  /// السجلات الناقصة (id/titleAr/routeTarget فارغ أو تصنيف مجهول) تُستبعد،
  /// وكلها ناقصة ⇒ [IndexFailed] بدل إعلان جاهزية زائفة.
  Future<List<IndexEntry>> _loadEntries() async {
    final text = await _reader.readString(kMasterIndexAssetKey);
    _sourceText = text;
    final json = jsonDecode(text) as Map<String, dynamic>;
    final raw = (json['entries'] as List<dynamic>?) ?? const <dynamic>[];
    final out = <IndexEntry>[];
    for (final r in raw) {
      if (r is! Map) continue;
      final m = Map<String, dynamic>.from(r);
      final cat = IndexCategory.fromCode(m['category']?.toString() ?? '');
      final id = m['id']?.toString().trim() ?? '';
      final title = m['titleAr']?.toString().trim() ?? '';
      final target = m['routeTarget']?.toString().trim() ?? '';
      if (cat == null || id.isEmpty || title.isEmpty || target.isEmpty) {
        continue;
      }
      final metaRaw = m['metadata'];
      final metadata = (metaRaw is Map)
          ? Map<String, Object?>.from(metaRaw)
          : null;
      // لا يُفهرس أي محتوى حديث غير موثّق أو محجوب.
      if (cat == IndexCategory.hadith &&
          (metadata?['verified'] != true || metadata?['quarantined'] == true)) {
        continue;
      }
      out.add(
        IndexEntry(
          id: id,
          category: cat,
          titleAr: title,
          subtitleAr: m['subtitleAr']?.toString() ?? '',
          keywordsNormalized: m['keywordsNormalized']?.toString() ?? '',
          routeTarget: target,
          metadata: metadata,
        ),
      );
    }
    return out;
  }

  Future<List<SearchHit>> search(IndexSearchRequest request) async {
    if (!_built || _entries.isEmpty) return const <SearchHit>[];
    if (request.kinds.isEmpty) return const <SearchHit>[];
    final tokens = SearchNormalizer.tokens(request.text);
    if (tokens.isEmpty) return const <SearchHit>[];

    final limit = request.limit.clamp(1, kMaxSearchLimit);
    final hits = <SearchHit>[];
    for (final entry in _entries) {
      if (!request.kinds.contains(entry.category)) continue;
      final hay =
          '${entry.titleAr} ${entry.subtitleAr} ${entry.keywordsNormalized} ${entry.routeTarget}';
      final normalizedHay = SearchNormalizer.normalize(hay);
      final matched = tokens.every((t) => normalizedHay.contains(t));
      if (!matched) continue;
      hits.add(
        SearchHit(
          recordId: entry.id,
          kind: entry.category,
          title: entry.titleAr,
          subtitle: entry.subtitleAr,
          body: entry.keywordsNormalized,
          reference: entry.routeTarget,
          target: entry.routeTarget,
          score: 0,
        ),
      );
      if (hits.length >= limit) break;
    }
    return hits;
  }

  /// عناصر الفهرس (للعرض/الاختبار).
  List<IndexEntry> get entries => List<IndexEntry>.unmodifiable(_entries);

  /// يغلق المتجر ويحرر الموارد، ثم يعيد تهيئة حالته حتى يمكن فتحه مجددًا.
  Future<void> close() async {
    final pending = _buildCompleter;
    if (pending != null) {
      try {
        await pending.future;
      } catch (_) {}
    }
    if (!_stateController.isClosed) await _stateController.close();
    await _db?.close();
    _db = null;

    _clearBuiltState();
    _sourceText = '';
    _state = const IndexIdle();
    _buildCompleter = null;
    _stateController = StreamController<IndexBuildState>.broadcast();
  }
}
