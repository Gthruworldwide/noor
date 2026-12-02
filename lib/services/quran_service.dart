import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/arabic.dart';
import '../core/models.dart';
import '../core/prefs.dart';

/// قراءة المصحف العثماني من الأصول المحلية مباشرة (assets/data/quran/quran_uthmani.json)
/// بدون أي اتصالات بالشبكة أو مربعات حوار معطلة. يتم القراءة من الذاكرة فورًا.
class QuranService {
  QuranService();

  static const String bundledAssetPath = 'assets/data/quran/quran_uthmani.json';
  static const String bundledEnAssetPath = 'assets/quran/quran-en-sahih.json';

  /// يحمل المصحف من الأصول المحلية مباشرة into memory (لا يتطلب SQLite ولا شبكة).
  /// يرجع Map<string, dynamic> ببيانات السور فورًا (<100ms).
  Future<Map<String, dynamic>> loadFromBundle() async {
    final raw = await rootBundle.loadString(bundledAssetPath);
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// يحل extracted surahs من البيانات المحملة من الباندل (بلا SQLite).
  List<Map<String, dynamic>> _extractSurahsFromBundle(Map<String, dynamic> data) {
    final root = data['data'] ?? data;
    List<dynamic>? list;
    if (root is List<dynamic>) {
      list = root;
    } else if (root is Map<String, dynamic>) {
      final s = root['surahs'];
      if (s is List<dynamic>) list = s;
    }
    return (list ?? const []).whereType<Map<String, dynamic>>().toList(growable: false);
  }

  /// يحول surahs من الباندل إلى List<Surah> في الذاكرة.
  Future<List<Surah>> surahsFromBundle() async {
    final data = await loadFromBundle();
    final list = _extractSurahsFromBundle(data);
    if (list.length != 114) {
      throw StateError('الاستجابة لا تحتوي على 114 سورة');
    }
    final surahs = <Surah>[];
    for (var i = 0; i < list.length; i++) {
      final s = list[i];
      surahs.add(Surah.fromJson(s));
    }
    return surahs;
  }

  /// يحولayahs من الباندل إلى List<Ayah> في الذاكرة (بدون SQLite).
  List<Ayah> _ayahsFromBundle(Map<String, dynamic> surahData, {bool normalized = true}) {
    final ayahs = <Ayah>[];
    for (final a in (surahData['ayahs'] as List<dynamic>? ?? [])) {
      final am = a as Map<String, dynamic>;
      final text = am['text'] as String? ?? '';
      ayahs.add(Ayah.fromJson(am, normalized: normalized ? ArabicText.normalize(text) : text));
    }
    return ayahs;
  }

  /// يحمل آيات سورة محددة من الباندل دون SQLite.
  Future<List<Ayah>> ayahsFromBundle(int surahNumber, {bool normalized = true}) async {
    final data = await loadFromBundle();
    final list = _extractSurahsFromBundle(data);
    final surah = list.firstWhere(
      (s) => (s['number'] as num).toInt() == surahNumber,
      orElse: () => <String, dynamic>{},
    );
    if (surah.isEmpty) {
      throw StateError('السورة غير موجودة في المصحف المصوَّر');
    }
    return _ayahsFromBundle(surah, normalized: normalized);
  }

  /// يحمل ترجمة Sahih International من الباندل دون SQLite.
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
    return _ayahsFromBundle(surah, normalized: false);
  }

  /// يرجع السور من الذاكرة (الباندل) فورًا إن وجدت، وإلا يسقط لاستخدام DB.
  Future<List<Surah>> surahs() async => surahsFromBundle();

  ///رجع آيات سورة من الذاكرة (الباندل) فورًا إن وجدت، وإلا يسقط لاستخدام DB.
  Future<List<Ayah>> ayahs(int surahNumber) => ayahsFromBundle(surahNumber);

  /// يرجع ترجمة Sahih International آيات سورة من الباندل دون شبكة.
  Future<List<Ayah>> enAyahs(int surahNumber) async => enAyahsFromBundle(surahNumber);

  Future<void> saveLastPosition(int surah, int ayah) => AppPrefs.saveLastPosition(surah, ayah);
}