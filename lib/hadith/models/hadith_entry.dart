
/// لغة الحديث (ar/en).
enum HadithLanguage {
  arabic('ar'),
  english('en');

  const HadithLanguage(this.code);

  final String code;

  static HadithLanguage? fromCode(String code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}

/// درجة الصحة **كما وردت صراحة** في مصدر موثّق.
final class HadithGrade {
  const HadithGrade({
    required this.label,
    required this.gradedBy,
    required this.sourceName,
    required this.sourceUrl,
    required this.sourceLabel,
  });

  /// التسمية العربية المعروضة، مثال: «صحيح».
  final String label;

  /// اسم العالم الذي حكم بالدرجة كما ورد في المصدر.
  final String gradedBy;

  /// اسم مصدر الدرجة (طبعة/موقع/مستودع).
  final String sourceName;

  /// رابط المصدر، HTTPS فقط، للتوثيق.
  final String sourceUrl;

  /// نص الدرجة كما ورد حرفياً في المصدر قبل التعريب (توثيق فقط، لا يُعرض
  /// في الملف العربي إلا بحقل source_label الموسوم).
  final String sourceLabel;

  bool get isDocumented =>
      label.isNotEmpty &&
      gradedBy.isNotEmpty &&
      sourceName.isNotEmpty &&
      sourceUrl.startsWith('https://') &&
      sourceLabel.isNotEmpty;
}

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

  /// رقمالحديث كما في المصدر.
  final int number;

  /// النص كما ورد في المصدر؛ لا يُعدّل ولا يُقص.
  final String text;

  final HadithLanguage language;

  /// رابطالحديث في المصدر (Sunnah.com) للتوثيق.
  final String sourceUrl;

  final String? arabicNumber;

  ///الصحابي الراوي كما ورد صراحة في المصدر، وnull إن لم يرد مستقلًا.
  final String? narrator;

  /// الدرجة الموثقة، وnull إن لم ترد صراحة في المصدر.
  final HadithGrade? grade;

  String get id => '$collectionId:$chapterNumber:$number';

  bool get hasNarrator => narrator != null && narrator!.trim().isNotEmpty;
  bool get hasGrade => grade != null && grade!.isDocumented;
}