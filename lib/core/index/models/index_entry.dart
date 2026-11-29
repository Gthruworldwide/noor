/// نموذج موحد واحد لكل محتوى الفهرس الشامل.
///
/// يُستخدم هذا النموذج في كل أنواع المحتوى (آحاد، قرآن، أذكار، شاشات) ذات
/// الحقول المشتركة الثمانية، ويُخزَّن في SQLite للمنافذة 100% بدون إنترنت.
/// لا يُنشأ نص ديني jamás في هذا الملف: كل الحقول تُحمل من ملفات البيانات الموثَّقة.
/// تصنيف المحتوى في الفهرس.
enum IndexCategory {
  quran('quran', 'القرآن الكريم'),
  hadith('hadith', 'الحديث الشريف'),
  adhkar('adhkar', 'الأذكار'),
  event('event', 'أحداث السيرة'),
  astronomy('astronomy', 'الفلك'),
  screen('screen', 'شاشات التطبيق');

  const IndexCategory(this.code, this.arabicLabel);

  final String code;
  final String arabicLabel;

  static IndexCategory? fromCode(String code) {
    for (final cat in values) {
      if (cat.code == code) return cat;
    }
    return null;
  }
}

///-entry واحد موحد في الفهرس الشامل.
///
/// حقول متوافقة مع المعيار نفسه في كل أنواع السجلات الأخرى (QuranIndexRecord، HadithIndexRecord، وما إلى ذلك).
/// يُنشأ من ملفات `assets/` خلال بناء `MasterIndexRepository`، ويُخزَّن في SQLite.
final class IndexEntry {
  const IndexEntry({
    required this.id,
    required this.category,
    required this.titleAr,
    required this.subtitleAr,
    required this.keywordsNormalized,
    required this.routeTarget,
    this.metadata,
  });

  /// معرّف فريد ثابث لا يتغير بتغيير لغة الواجهة أو إعادة البناء.
  /// أمثلة: `quran:2:255`، `hadith:bukhari:1:1`، `screen:settings`.
  final String id;

  /// التصنيف العام.
  final IndexCategory category;

  /// العنوان العربي كما ورد في المصدر، مخصص للعرض في الواجهة.
  final String titleAr;

  /// subtitle العربي الاختياري، يظهر تحت العنوان مباشرة.
  final String subtitleAr;

  /// كلمات مفتاحية مطوَّرَة للبحث فقط (لا تُعرض كما هي).
  /// تُنشأ من النص العربي الأصلي بـ:
  /// 1. إزالة التكوين والتشكيل.
  /// 2. تطبيع الأحرف (أ/إ/آ/ٱ، ى/ي، التاء المربوطة).
  /// 3. تحويل إلى lowercase و trim.
  /// 4. إزالة المسافات المتعددة.
  /// لا تُستخدم هذه الكلمات لتغيير نص الآية/الحديث ever.
  final String keywordsNormalized;
  final Map<String, Object?>? metadata;

  /// هدف تنقل داخلي مستقر، يفتتح الصفحة المقابلة مباشرة عند النقر.
  /// تنسيق: `noor://<kind>:<payload>`، مثال:
  /// - `noor://quran:2:255` آية番号 255 من سورة 2
  /// - `noor://hadith:bukhari:1:1` حديث 1 من صحيح البخاري
  /// - `noor://settings` شاشة الإعدادات
  final String routeTarget;
}

