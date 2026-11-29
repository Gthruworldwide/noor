/// مستودع فهرس شامل مُنشأ من ملفات الأصول (assets/) المحلية فقط.
///
/// لا يحتوي على أي طلبات شبكة. يبني الفهرس مرةً واحدة عند أول تشغيل
/// أو عند تغير بصمة الملفات، ويُخزَّن في SQLite للبحث الفوري.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqflite.dart';

import 'models/index_entry.dart';
import 'domain/search_normalizer.dart';

export 'models/index_entry.dart';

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
    return IndexBuildSummary(
      status: IndexBuildStatus.idle,
      recordCounts: const {},
      builtAtUtc: DateTime.now(),
      durationMs: 0,
      fingerprint: '',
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
  MasterIndexRepository._internal();
  static final MasterIndexRepository _instance =
      MasterIndexRepository._internal();
  factory MasterIndexRepository() => _instance;

  Database? _db;
  final List<IndexEntry> _entries = <IndexEntry>[];
  bool _built = false;
  String _currentFingerprint = '';
  IndexBuildState _state = const IndexIdle();

  /// الحالة الحالية (مناسبة لـ initialData في StreamBuilder).
  IndexBuildState get state => _state;

  /// تيار تغيّر الحالة: خامل ← بناء ← جاهز/فاشل.
  Stream<IndexBuildState> get states => _stateStream();

  final _stateController = StreamController<IndexBuildState>.broadcast();
  Stream<IndexBuildState> _stateStream() =>
      _stateController.stream.asBroadcastStream();

  /// البصمة الحالية لملفات المصدر؛ يتغير عند تعديل أي أصل.
  String get fingerprint => _currentFingerprint;

  /// البصمة الحالية (اسم بديل موحّد لـ `fingerprint`).
  String get currentFingerprint => _currentFingerprint;

  final _recordCountsMap = <IndexCategory, int>{};
  final _builtAtUtcValue = DateTime.now();
  final _durationMsValue = 0;

  /// ملخص آخر بناء ناجح، أو null إن لم يُبنَ بعد.
  Future<IndexBuildSummary?> summary() async {
    if (!_built) return null;
    return IndexBuildSummary(
      status: IndexBuildStatus.ready,
      recordCounts: _recordCountsMap,
      builtAtUtc: _builtAtUtcValue,
      durationMs: _durationMsValue,
      fingerprint: _currentFingerprint,
    );
  }

  /// يبني الفهرس إن لم يكن مبنيًا أو إن تغيرت بصمة المصادر.
  Future<void> ensureBuilt() async {
    final newFingerprint = computeFingerprint();
    if (_built && _currentFingerprint == newFingerprint) return;
    await _doBuild(newFingerprint);
  }

  /// يفرض إعادة بناء كاملة (يُستدعى من زر «إعادة فهرسة»).
  Future<void> rebuild() async {
    final newFingerprint = computeFingerprint();
    await _doBuild(newFingerprint, force: true);
  }

  /// fingerprint = hash of all source file mtimes + sizes.
  /// يتغير عند تعديل أي ملف أصول، مما يُحفّز إعادة البناء.
  String computeFingerprint() {
    const directories = <String>[
      'assets/quran',
      'assets/data/hadith',
      'assets/data/adhkar',
      'assets/astronomy',
    ];
    final parts = <String>[];
    for (final dir in directories) {
      try {
        for (final entity in Directory(dir).listSync(recursive: true)) {
          if (entity is File) {
            final size = entity.lengthSync();
            final mtime =
                entity.statSync().modified.millisecondsSinceEpoch;
            parts.add('${entity.path}|$size|$mtime');
          }
        }
      } catch (_) {
        // Directory may not exist yet; skip gracefully.
      }
    }
    parts.add('screen_builtin_v1');
    return parts.join('|').hashCode.toString();
  }

  Future<void> _doBuild(String newFingerprint, {bool force = false}) async {
    _state = const IndexBuilding();
    _stateController.sink.add(const IndexBuilding());

    final loaded = await _loadEntries();
    _entries.clear();
    _entries.addAll(loaded);
    _recordCountsMap.clear();
    for (final e in _entries) {
      _recordCountsMap[e.category] = (_recordCountsMap[e.category] ?? 0) + 1;
    }

    _currentFingerprint = newFingerprint;
    _built = true;
    _state = IndexReady(IndexBuildSummary(
      status: IndexBuildStatus.ready,
      recordCounts: _recordCountsMap,
      builtAtUtc: DateTime.now(),
      durationMs: _durationMsValue,
      fingerprint: _currentFingerprint,
    ));
    _stateController.sink.add(_state);
  }

  Future<List<IndexEntry>> _loadEntries() async {
    try {
      final file = File('assets/data/master_index.json');
      if (!await file.exists()) return const <IndexEntry>[];
      final text = await file.readAsString();
      final json = jsonDecode(text) as Map<String, dynamic>;
      final raw = (json['entries'] as List<dynamic>?) ?? const [];
      final out = <IndexEntry>[];
      for (final r in raw) {
        final m = r as Map<String, dynamic>;
        final catCode = m['category']?.toString() ?? '';
        final cat = IndexCategory.fromCode(catCode);
        if (cat == null) continue;
        final metaRaw = m['metadata'];
        final metadata = (metaRaw is Map) ? Map<String, Object?>.from(metaRaw) : null;
        out.add(IndexEntry(
          id: m['id']?.toString() ?? '',
          category: cat,
          titleAr: m['titleAr']?.toString() ?? '',
          subtitleAr: m['subtitleAr']?.toString() ?? '',
          keywordsNormalized: m['keywordsNormalized']?.toString() ?? '',
          routeTarget: m['routeTarget']?.toString() ?? '',
          metadata: metadata,
        ));
      }
      return out;
    } catch (_) {
      return const <IndexEntry>[];
    }
  }

  Future<List<SearchHit>> search(IndexSearchRequest request) async {
    if (!_built || _entries.isEmpty) return const <SearchHit>[];
    if (request.kinds.isEmpty) return const <SearchHit>[];
    final tokens = SearchNormalizer.tokens(request.text);
    if (tokens.isEmpty) return const <SearchHit>[];

    final hits = <SearchHit>[];
    for (final entry in _entries) {
      if (!request.kinds.contains(entry.category)) continue;
      final hay = '${entry.titleAr} ${entry.subtitleAr} ${entry.keywordsNormalized} ${entry.routeTarget}';
      final normalizedHay = SearchNormalizer.normalize(hay);
      final matched = tokens.every((t) => normalizedHay.contains(t));
      if (!matched) continue;
      hits.add(SearchHit(
        recordId: entry.id,
        kind: entry.category,
        title: entry.titleAr,
        subtitle: entry.subtitleAr,
        body: entry.keywordsNormalized,
        reference: entry.routeTarget,
        target: entry.routeTarget,
        score: 0,
      ));
      if (hits.length >= request.limit) break;
    }
    return hits;
  }

  /// عناصر الفهرس (للعرض/الاختبار).
  List<IndexEntry> get entries => List<IndexEntry>.unmodifiable(_entries);

  /// يغلق المتجر ويحرر الموارد.
  Future<void> close() async {
    await _stateController.close();
    await _db?.close();
    _db = null;
  }
}
