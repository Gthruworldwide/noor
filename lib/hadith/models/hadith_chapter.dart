import 'package:noor/hadith/models/hadith_entry.dart';

/// باب أو فصل ضمن كتاب حديث، يحتوي مجموعة من الأحاديث.
final class HadithChapter {
  const HadithChapter({
    required this.number,
    required this.title,
    required this.hadiths,
  });

  final int number;
  final String title;
  final List<HadithEntry> hadiths;

  /// عدد الأحاديث في هذا الباب.
  int get hadithCount => hadiths.length;
}
