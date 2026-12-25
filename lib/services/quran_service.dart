import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/arabic.dart';
import '../core/db.dart';
import '../core/models.dart';
import '../core/prefs.dart';
import '../core/quranenc_models.dart';
import 'user_sync_service.dart';

class QuranAyahHit {
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final String text;
  final int page;
  final int juz;
  const QuranAyahHit({
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.text,
    required this.page,
    required this.juz,
  });
}

class SurahInfo {
  final int number;
  final String name;
  final String revelationPlaceAr;
  final String revelationType;
  final int ayahCount;
  final int pageStart;
  final int pageEnd;
  final int juzStart;
  final int juzEnd;
  final String summary;
  final String source;
  const SurahInfo({
    required this.number,
    required this.name,
    required this.revelationPlaceAr,
    required this.revelationType,
    required this.ayahCount,
    required this.pageStart,
    required this.pageEnd,
    required this.juzStart,
    required this.juzEnd,
    required this.summary,
    required this.source,
  });

  factory SurahInfo.fromJson(Map<String, dynamic> j) => SurahInfo(
    number: (j['number'] as num?)?.toInt() ?? 0,
    name: j['name'] as String? ?? '',
    revelationPlaceAr: j['revelationPlaceAr'] as String? ?? '',
    revelationType: j['revelationType'] as String? ?? '',
    ayahCount: (j['ayahCount'] as num?)?.toInt() ?? 0,
    pageStart: (j['pageStart'] as num?)?.toInt() ?? 0,
    pageEnd: (j['pageEnd'] as num?)?.toInt() ?? 0,
    juzStart: (j['juzStart'] as num?)?.toInt() ?? 0,
    juzEnd: (j['juzEnd'] as num?)?.toInt() ?? 0,
    summary: j['summary'] as String? ?? '',
    source: j['source'] as String? ?? '',
  );
}

/// قراءة المصحف العثماني من الأصول المحلية مباشرة بدون شبكة.
/// يخزن التحميل في الذاكرة لضمان سرعة أقل من 100ms بعد أول قراءة.
class QuranService {
  QuranService({this.database});

  static const String bundledAssetPath = 'assets/data/quran/quran_uthmani.json';
  static const String bundledEnAssetPath = 'assets/quran/quran-en-sahih.json';
  static const String tafsirAssetPath =
      'assets/data/quran/tafsir_muyassar.json';
  static const String surahInfoAssetPath =
      'assets/data/quran/surah_info_ar.json';
  static const String quranEncAssetPath =
      'assets/data/quran/quranenc_english_saheeh.json';
  static const String quranEncMetadataAssetPath =
      'assets/data/quran/quranenc_english_saheeh.meta.json';

  final AppDatabase? database;
  Map<String, dynamic>? _bundleCache;
  List<Surah>? _surahsCache;
  final Map<int, List<Ayah>> _ayahsCache = {};
  List<QuranAyahHit>? _searchIndex;
  Map<String, String>? _tafsirCache;
  Map<int, SurahInfo>? _surahInfoCache;
  QuranEncBundle? _quranEncCache;
  QuranEncTranslationInfo? _quranEncInfoCache;
  bool _quranEncPersisted = false;

  Future<Map<String, dynamic>> loadFromBundle() async {
    final cached = _bundleCache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(bundledAssetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _bundleCache = decoded;
    return decoded;
  }

  List<Map<String, dynamic>> _extractSurahsFromBundle(
    Map<String, dynamic> data,
  ) {
    final root = data['data'] ?? data;
    List<dynamic>? list;
    if (root is List<dynamic>) {
      list = root;
    } else if (root is Map<String, dynamic>) {
      final s = root['surahs'];
      if (s is List<dynamic>) list = s;
    }
    return (list ?? const []).whereType<Map<String, dynamic>>().toList(
      growable: false,
    );
  }

  Future<List<Surah>> surahsFromBundle() async {
    final cached = _surahsCache;
    if (cached != null) return cached;
    final data = await loadFromBundle();
    final list = _extractSurahsFromBundle(data);
    if (list.length != 114) {
      throw StateError('الاستجابة لا تحتوي على 114 سورة');
    }
    final surahs = <Surah>[for (final s in list) Surah.fromJson(s)];
    _surahsCache = surahs;
    return surahs;
  }

  List<Ayah> _ayahsFromSurahMap(
    Map<String, dynamic> surahData, {
    bool normalized = true,
  }) {
    final surahNumber = (surahData['number'] as num?)?.toInt() ?? 0;
    final ayahs = <Ayah>[];
    for (final a in (surahData['ayahs'] as List<dynamic>? ?? [])) {
      final am = a as Map<String, dynamic>;
      final text = am['text'] as String? ?? '';
      ayahs.add(
        Ayah.fromJson(
          am,
          surahNumber: surahNumber,
          normalized: normalized ? ArabicText.normalize(text) : text,
        ),
      );
    }
    return ayahs;
  }

  Future<List<Ayah>> ayahsFromBundle(
    int surahNumber, {
    bool normalized = true,
  }) async {
    if (normalized) {
      final cached = _ayahsCache[surahNumber];
      if (cached != null) return cached;
    }
    final data = await loadFromBundle();
    final list = _extractSurahsFromBundle(data);
    final surah = list.firstWhere(
      (s) => (s['number'] as num).toInt() == surahNumber,
      orElse: () => <String, dynamic>{},
    );
    if (surah.isEmpty) {
      throw StateError('السورة غير موجودة في المصحف');
    }
    final ayahs = _ayahsFromSurahMap(surah, normalized: normalized);
    if (normalized) _ayahsCache[surahNumber] = ayahs;
    return ayahs;
  }

  Future<List<Ayah>> enAyahsFromBundle(int surahNumber) async {
    final raw = await rootBundle.loadString(bundledEnAssetPath);
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final list = _extractSurahsFromBundle(data);
    final surah = list.firstWhere(
      (s) => (s['number'] as num).toInt() == surahNumber,
      orElse: () => <String, dynamic>{},
    );
    if (surah.isEmpty) {
      throw StateError('السورة غير موجودة في الترجمة الإنجليزية');
    }
    return _ayahsFromSurahMap(surah, normalized: false);
  }

  Future<List<Surah>> surahs() async => surahsFromBundle();
  Future<List<Ayah>> ayahs(int surahNumber) => ayahsFromBundle(surahNumber);
  Future<List<Ayah>> enAyahs(int surahNumber) async =>
      enAyahsFromBundle(surahNumber);
  Future<void> saveLastPosition(int surah, int ayah) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    await AppPrefs.saveLastPosition(surah, ayah, updatedAtMs: ts);
    unawaited(
      UserSyncService.instance.syncBookmark(
        surahNumber: surah,
        ayahNumber: ayah,
        updatedAtMs: ts,
      ),
    );
  }

  /// Builds a lightweight in-memory search index (all ayahs, normalized).
  Future<List<QuranAyahHit>> _ensureSearchIndex() async {
    final cached = _searchIndex;
    if (cached != null) return cached;
    final data = await loadFromBundle();
    final list = _extractSurahsFromBundle(data);
    final hits = <QuranAyahHit>[];
    for (final s in list) {
      final sn = (s['number'] as num?)?.toInt() ?? 0;
      final sname = s['name'] as String? ?? '';
      for (final a in (s['ayahs'] as List<dynamic>? ?? [])) {
        final am = a as Map<String, dynamic>;
        final text = am['text'] as String? ?? '';
        hits.add(
          QuranAyahHit(
            surahNumber: sn,
            surahName: sname,
            ayahNumber: (am['numberInSurah'] as num?)?.toInt() ?? 0,
            text: text,
            page: (am['page'] as num?)?.toInt() ?? 0,
            juz: (am['juz'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    }
    _searchIndex = hits;
    return hits;
  }

  /// Diacritic-insensitive Arabic search over all ayahs. Returns up to [limit] hits.
  Future<List<QuranAyahHit>> searchAyahs(String query, {int limit = 50}) async {
    final q = ArabicText.normalize(query);
    if (q.length < 2) return const [];
    final index = await _ensureSearchIndex();
    final out = <QuranAyahHit>[];
    for (final hit in index) {
      if (ArabicText.normalize(hit.text).contains(q)) {
        out.add(hit);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  /// Juz -> list of {surahNumber, ayahNumber, surahName} start markers (from bundled data).
  Future<Map<int, QuranAyahHit>> juzStarts() async {
    final index = await _ensureSearchIndex();
    final map = <int, QuranAyahHit>{};
    for (final hit in index) {
      map.putIfAbsent(hit.juz, () => hit);
    }
    return map;
  }

  /// Page -> first ayah hit on that page.
  Future<Map<int, QuranAyahHit>> pageStarts() async {
    final index = await _ensureSearchIndex();
    final map = <int, QuranAyahHit>{};
    for (final hit in index) {
      map.putIfAbsent(hit.page, () => hit);
    }
    return map;
  }

  Future<Map<String, String>> _loadTafsir() async {
    final cached = _tafsirCache;
    if (cached != null) return cached;
    try {
      final raw = await rootBundle.loadString(tafsirAssetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final ayahs = (decoded['ayahs'] as Map<String, dynamic>? ?? const {});
      final map = <String, String>{
        for (final e in ayahs.entries)
          if (e.value is String) e.key: e.value as String,
      };
      _tafsirCache = map;
      return map;
    } catch (_) {
      _tafsirCache = const {};
      return const {};
    }
  }

  Future<String?> tafsirFor(int surahNumber, int ayahNumber) async {
    final map = await _loadTafsir();
    return map['$surahNumber:$ayahNumber'];
  }

  /// يحمّل ترجمة QuranEnc.com المضمّنة ويتحقق من بنيتها قبل الاستخدام.
  ///
  /// عند توفّر قاعدة البيانات تُحفظ بيانات النسخة والآيات في SQLite، ومع
  /// تغيّر `version` في أصل جديد تُستبدل النسخة المحفوظة تلقائيًا.
  Future<QuranEncBundle> _loadQuranEnc() async {
    final cached = _quranEncCache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(quranEncAssetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final bundle = QuranEncBundle.fromArchiveJson(decoded);
    _quranEncCache = bundle;
    if (!_quranEncPersisted && database != null) {
      _quranEncPersisted = true;
      try {
        await database!.saveQuranEncTranslation(bundle.info, bundle.ayahs);
      } catch (_) {
        _quranEncPersisted = false;
      }
    }
    return bundle;
  }

  /// Loads the compact metadata sidecar; it must not parse all 6,236 ayahs
  /// merely to render the public source/attribution screen.
  Future<QuranEncTranslationInfo?> quranEncInfo({
    String key = QuranEncTranslationInfo.bundledEnglishKey,
  }) async {
    final cached = _quranEncInfoCache;
    if (cached != null) {
      return cached.translationKey == key ? cached : null;
    }
    try {
      final raw = await rootBundle.loadString(quranEncMetadataAssetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final info = QuranEncTranslationInfo.fromMetadataJson(decoded);
      _quranEncInfoCache = info;
      return info.translationKey == key ? info : null;
    } catch (_) {
      return null;
    }
  }

  Future<QuranEncAyah?> quranEncAyah(
    int surahNumber,
    int ayahNumber, {
    String key = QuranEncTranslationInfo.bundledEnglishKey,
  }) async {
    final passage = await quranEncPassage(surahNumber, ayahNumber, key: key);
    return passage?.ayah;
  }

  Future<QuranEncPassage?> quranEncPassage(
    int surahNumber,
    int ayahNumber, {
    String key = QuranEncTranslationInfo.bundledEnglishKey,
  }) async {
    try {
      final bundle = await _loadQuranEnc();
      if (bundle.info.translationKey != key) return null;
      for (final ayah in bundle.ayahs) {
        if (ayah.surahNumber == surahNumber &&
            ayah.numberInSurah == ayahNumber) {
          return QuranEncPassage(info: bundle.info, ayah: ayah);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<int, SurahInfo>> _loadSurahInfo() async {
    final cached = _surahInfoCache;
    if (cached != null) return cached;
    try {
      final raw = await rootBundle.loadString(surahInfoAssetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final surahs = (decoded['surahs'] as Map<String, dynamic>? ?? const {});
      final map = <int, SurahInfo>{};
      for (final e in surahs.entries) {
        final n = int.tryParse(e.key);
        if (n != null && e.value is Map<String, dynamic>) {
          map[n] = SurahInfo.fromJson(e.value as Map<String, dynamic>);
        }
      }
      _surahInfoCache = map;
      return map;
    } catch (_) {
      _surahInfoCache = const {};
      return const {};
    }
  }

  Future<SurahInfo?> surahInfo(int surahNumber) async {
    final map = await _loadSurahInfo();
    return map[surahNumber];
  }
}
