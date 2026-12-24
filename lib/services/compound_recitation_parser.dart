/// تحليل الاستعلام المركّب «سورة … بصوت …» إلى مطابقة سورة + قارئ.
///
/// لا يخمّن: يعيد null إذا لم يجد اسم سورة معتمدًا وكلمات قارئ مطابقة.
library;

import '../core/arabic.dart';
import '../core/surah_names.dart';
import 'reciter_catalog_service.dart';

/// مطابقة استعلام مركّب واحدة.
class CompoundRecitationMatch {
  final int surahId;
  final String surahNameAr;
  final String reciterId;
  final String reciterNameAr;
  final String? riwaya;

  const CompoundRecitationMatch({
    required this.surahId,
    required this.surahNameAr,
    required this.reciterId,
    required this.reciterNameAr,
    this.riwaya,
  });
}

/// كلمات ربط تُحذف قبل مطابقة اسم السورة أو القارئ.
const _kFillerWords = <String>{
  'سوره',
  'سورة',
  'بصوت',
  'الشيخ',
  'القارئ',
  'للقارئ',
  'تلاوه',
  'تلاوة',
  'مرتل',
  'مجود',
};

/// يحلّل استعلامًا مركّبًا مثل «سورة الكهف بصوت الحصري».
///
/// [surahs] قائمة السور المعتمدة و[reciters] كتالوج القراء المحلي.
CompoundRecitationMatch? parseCompoundRecitationQuery({
  required String rawQuery,
  required List<SurahMeta> surahs,
  required List<ReciterCatalogEntry> reciters,
}) {
  final normalized = ArabicText.normalize(rawQuery.trim()).toLowerCase();
  if (normalized.isEmpty) return null;

  // 1. تنظيف الاستعلام من كلمات الربط مع الحفاظ على الكلمات الجوهرية.
  final rawTokens = normalized
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty && !_kFillerWords.contains(t))
      .toList();

  // الاستعلام المركب يتطلب كلمتين جوهريتين على الأقل (سورة + قارئ).
  if (rawTokens.length < 2) return null;

  final cleanedQuery = rawTokens.join(' ');

  // 2. البحث عن أطول تطابق لاسم سورة (لتجنب تداخل «آل عمران» مع «عمران»).
  SurahMeta? matchedSurah;
  String? matchedSurahPhrase;

  final sortedSurahs = [...surahs]
    ..sort((a, b) => b.name.length.compareTo(a.name.length));

  for (final surah in sortedSurahs) {
    final cleanSurahName = ArabicText.normalize(surah.name)
        .toLowerCase()
        .replaceFirst(RegExp(r'^(سوره|سورة)\s+'), '')
        .trim();

    if (cleanSurahName.isEmpty) continue;

    // اسم السورة ككلمة أو عبارة مستقلة داخل الاستعلام.
    final pattern = RegExp('(^|\\s)${RegExp.escape(cleanSurahName)}(\\s|\$)');
    if (pattern.hasMatch(cleanedQuery)) {
      matchedSurah = surah;
      matchedSurahPhrase = cleanSurahName;
      break;
    }
  }

  if (matchedSurah == null || matchedSurahPhrase == null) return null;

  // 3. طرح اسم السورة واستخراج كلمات القارئ المتبقية.
  final remainingText = cleanedQuery
      .replaceFirst(matchedSurahPhrase, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  if (remainingText.isEmpty) return null;

  final reciterTokens = remainingText
      .split(' ')
      .where((t) => t.length >= 2)
      .toList();

  if (reciterTokens.isEmpty) return null;

  // 4. مطابقة جميع الكلمات المتبقية مع اسم أحد القراء.
  for (final reciter in reciters) {
    final normAr = ArabicText.normalize(reciter.nameAr).toLowerCase();
    // الكتالوج الحالي لا يوفّر اسمًا إنجليزيًا؛ يبقى فارغًا.
    const normEn = '';

    final allTokensMatch = reciterTokens.every(
      (token) => normAr.contains(token) || normEn.contains(token),
    );

    if (allTokensMatch) {
      return CompoundRecitationMatch(
        surahId: matchedSurah.number,
        surahNameAr: matchedSurah.name,
        reciterId: reciter.id,
        reciterNameAr: reciter.nameAr,
        riwaya: reciter.styleAr.isEmpty ? null : reciter.styleAr,
      );
    }
  }

  return null;
}
