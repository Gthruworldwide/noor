import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/models/hadith_chapter.dart';

// الكتاب الفرعي (مجموعة حديثية) في لغة واحدة.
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

  int get hadithCount {
    var total = 0;
    for (final chapter in chapters) {
      total += chapter.hadiths.length;
    }
    return total;
  }
}
