import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/arabic.dart';
import '../core/constants.dart';
import '../core/db.dart';
import '../core/models.dart';
import '../core/prefs.dart';

/// جلب المصحف العثماني مرة واحدة، وتخزينه محليًا للقراءة والبحث بدون إنترنت.
///
/// ترتيب التحميل: (1) المخزّن محليًا كاملًا، (2) الشبكة إن توفرت،
/// (3) نسخة خام مدمجة في `assets/quran/quran-uthmani.json` بدون شبكة.
/// لا يُحفظ رد غير مكتمل ولا يُستبدل مصحف سليم بنسخة ناقصة. النص القرآني
/// يُعرض حرفيًا كما جاء؛ `normalize` للبحث فقط لا للعرض.
class QuranService {
  QuranService({ApiClient? api, AppDatabase? db})
    : _api = api ?? ApiClient(),
      _db = db ?? AppDatabase.instance;

  static const String bundledAssetPath = 'assets/quran/quran-uthmani.json';

  /// الترجمة الإنجليزية الرسمية المعتمدة (Sahih International / en.sahih)
  /// من alquran.cloud، تُحفظ كما هي بدون تعديل على النص العربي.
  static const String bundledEnAssetPath = 'assets/quran/quran-en-sahih.json';

  final ApiClient _api;
  final AppDatabase _db;

  Future<void> ensureCached({
    void Function(double progress)? onProgress,
  }) async {
    // 1) مخزّن محلي كامل → فورًا بدون شبكة.
    if (await _db.isQuranCached() && (await _db.surahs()).length == 114) return;

    // 2) الشبكة إن توفرت ولم يكن هناك مخزّن كامل.
    if (await _api.hasInternet()) {
      try {
        final data = await _api.getJson(
          '${AppConstants.quranCloudBase}/quran/quran-uthmani',
        );
        await _cacheFrom(data, onProgress);
        return;
      } catch (_) {
        // فشل الشبكة/الرد → نسقط للنسخة المدمجة، لا نعرض نصًا ناقصًا.
      }
    }

    // 3) نسخة خام مدمجة محليًا في assets بدون أي شبكة (وضع الطيران).
    final raw = await rootBundle.loadString(bundledAssetPath);
    await _cacheFrom(jsonDecode(raw), onProgress);
  }

  Future<void> _cacheFrom(
    Object? data,
    void Function(double progress)? onProgress,
  ) async {
    if (data is! Map<String, dynamic>) {
      throw StateError('الاستجابة غير مفهومة');
    }
    // التحقق من code/status قبل التخزين.
    if ((data['code'] as num?)?.toInt() != 200 ||
        (data['status'] as String?)?.toUpperCase() != 'OK') {
      throw StateError('حالة المصدر غير سليمة');
    }
    final list = _extractSurahs(data);
    if (list.length != 114) {
      throw StateError('الاستجابة لا تحتوي على 114 سورة');
    }

    final surahs = <Surah>[];
    final ayahs = <Ayah>[];
    for (var i = 0; i < list.length; i++) {
      final s = list[i];
      surahs.add(Surah.fromJson(s));
      for (final a in (s['ayahs'] as List<dynamic>? ?? [])) {
        final am = a as Map<String, dynamic>;
        final text = am['text'] as String? ?? '';
        ayahs.add(Ayah.fromJson(am, normalized: ArabicText.normalize(text)));
      }
      onProgress?.call((i + 1) / 114);
    }
    // لا نستبدل مخزّنًا سليمًا بنسخة ناقصة: التحقق قبل saveQuran.
    await _db.saveQuran(surahs, ayahs);
  }

  /// `data` قد يكون قائمة سور مباشرة، أو `data.data` قائمة،
  /// أو `data.data.surahs` (شكل `/quran/quran-uthmani`).
  List<Map<String, dynamic>> _extractSurahs(Map<String, dynamic> data) {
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

  Future<List<Surah>> surahs() => _db.surahs();

  Future<List<Ayah>> ayahs(int surahNumber) => _db.ayahsOf(surahNumber);

  /// آيات الترجمة الإنجليزية الرسمية (en.sahih) لسورة محددة، تُقرأ من الأصل
  /// المحلي دون أي شبكة، وتُعاد كما وردت بدون تعديل.
  Future<List<Ayah>> enAyahs(int surahNumber) async {
    final raw = await rootBundle.loadString(bundledEnAssetPath);
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if ((data['code'] as num?)?.toInt() != 200 ||
        (data['status'] as String?)?.toUpperCase() != 'OK') {
      throw StateError('حالة الترجمة الإنجليزية غير سليمة');
    }
    final surahs = _extractSurahs(data);
    final surah = surahs.firstWhere(
      (s) => (s['number'] as num).toInt() == surahNumber,
      orElse: () => <String, dynamic>{},
    );
    if (surah.isEmpty) {
      throw StateError('السورة غير موجودة في الترجمة الإنجليزية');
    }
    final ayahs = <Ayah>[];
    for (final a in (surah['ayahs'] as List<dynamic>? ?? [])) {
      final am = a as Map<String, dynamic>;
      ayahs.add(Ayah.fromJson(am, normalized: ''));
    }
    return ayahs;
  }

  Future<void> saveLastPosition(int surah, int ayah) =>
      AppPrefs.saveLastPosition(surah, ayah);
}
