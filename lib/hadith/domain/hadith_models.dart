///-domain models for hadith feature
library;

import 'package:noor/hadith/models/hadith_entry.dart';

/// حديث واحد داخل سياقه الهرمي.
final class HadithEntry {
  const HadithEntry({
    required this.collectionId,
    required this.chapterNumber,
    required this.chapterTitle,
    required this.number,
    required this.text,
    required this.language,
    required this.sourceUrl,
    this.arabicNumber,
    this.narrator,
    this.grade,
  });

  final String collectionId;
  final int chapterNumber;
  final String chapterTitle;
  final int number;
  final String text;
  final HadithLanguage language;
  final String sourceUrl;
  final String? arabicNumber;
  final String? narrator;
  final HadithGrade? grade;

  String get id => '$collectionId:$chapterNumber:$number';

  bool get hasNarrator => narrator != null && narrator!.trim().isNotEmpty;
  bool get hasGrade => grade != null && grade!.label.isNotEmpty;
}

/// باب داخل كتاب فرعي.
final class HadithChapter {
  const HadithChapter({
    required this.number,
    required this.title,
    required this.hadiths,
  });

  final int number;
  final String title;
  final List<HadithEntry> hadiths;

  int get hadithCount => hadiths.length;
}

/// الكتاب الفرعي (مجموعة حديثية) في لغة واحدة.
final class HadithCollection {
  const HadithCollection({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.author,
    required this.sourceUrl,
    required this.chapters,
    required this.language,
    this.editionCode = '',
    this.note = '',
  });

  final String id;
  final String title;

  /// عنوان الكتاب بالعربية (معروض في الواجهة العربية).
  final String titleAr;

  /// المؤلف/جامع الكتاب كما ورد في بيانات المصدر.
  final String author;

  /// رابط الكتاب في المصدر الموثّق.
  final String sourceUrl;

  final List<HadithChapter> chapters;
  final HadithLanguage language;
  final String editionCode;

  /// ملاحظة المصدر/الطبعة كما وردت، بلا استنتاج.
  final String note;

  int get hadithCount =>
      chapters.fold(0, (sum, chapter) => sum + chapter.hadithCount);
}

/// خطأ بيانات حديثية: ملف ناقص أو مخالف للعقد. لا يُستبدل بنص مخترع.
final class HadithDataException implements Exception {
  const HadithDataException(this.message);

  final String message;

  @override
  String toString() => 'HadithDataException: $message';
}
