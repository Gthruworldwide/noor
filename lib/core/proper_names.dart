import 'constants.dart';
import 'latin_proper_names.dart';
import 'surah_names_latin.dart';

/// الأسماء العلم اللاتينية المرفقة بتعليمات الذكاء الاصطناعي.
/// كلها من مولّدات مصدرية؛ لا تُترجم ولا تُستبدل بأسماء من ذاكرة النموذج.
/// تُرسل كقائمة مرفقة فقط، ولا تُستخدم مصدرًا للنص الديني.
List<String> latinProperNames() {
  final names = <String>{
    ...kSurahLatinNames,
    ...kReciterLatinNames,
    ...kHadithLatinNames,
    ...kHadithBooks.map((b) => b.sourceName),
  };
  final cleaned =
      names
          .map((n) => n.trim())
          .where((n) => n.isNotEmpty && n.length <= 120)
          .toList()
        ..sort();
  return cleaned;
}

/// الاسم اللاتيني لكتاب حديث كما ورد في `editions.json`، دون ترجمة معنى.
String hadithLatinName(String sourceName) {
  if (kHadithLatinNames.contains(sourceName)) return sourceName;
  for (final name in kHadithLatinNames) {
    if (name.toLowerCase() == sourceName.trim().toLowerCase()) return name;
  }
  return sourceName;
}
