// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'نور';

  @override
  String get appTagline => 'رفيقك اليومي في الصلاة والقرآن والسنة';

  @override
  String get prayerTimes => 'المواقيت';

  @override
  String get quran => 'المصحف';

  @override
  String get audio => 'الاستماع';

  @override
  String get hadith => 'الأحاديث';

  @override
  String get ask => 'اسأل';

  @override
  String get search => 'البحث';

  @override
  String get settings => 'الإعدادات';

  @override
  String get language => 'اللغة';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'الإنجليزية';

  @override
  String get languageSubtitle =>
      'تحديد لغة واجهة التطبيق واتجاه العرض (RTL للعربية، LTR للإنجليزية)';

  @override
  String get darkMode => 'الوضع الليلي';

  @override
  String continueReading(Object ayah, Object surah) {
    return 'متابعة القراءة — $surah, الآية $ayah';
  }

  @override
  String loadingMushaf(Object percent) {
    return 'جارٍ تجهيز المصحف… $percent%';
  }

  @override
  String get loadingSurah => 'جارٍ فتح السورة…';

  @override
  String get mushafUpdateFailed =>
      'تعذّر تحديث نص المصحف. أسماء السور متاحة محليًا.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get decreaseFont => 'تصغير الخط';

  @override
  String get increaseFont => 'تكبير الخط';

  @override
  String get sourceNotResponding => 'المصدر لا يستجيب الآن';

  @override
  String get details => 'التفاصيل';

  @override
  String get about => 'عن التطبيق';

  @override
  String get sources => 'المصادر والتراخيص';

  @override
  String get astronomyHub =>
      'سماء اليوم، سماء الميلاد، تعليم، وإشعارات — معلومات تعليمية لا تنبؤ';

  @override
  String get identityCard => 'بطاقة هوية نور';

  @override
  String get dailyDiscovery => 'اكتشاف اليوم';

  @override
  String get sectionedDiscovery => 'اكتشاف اليوم — الأقسام الأربعة';

  @override
  String get asrSchool => 'مذهب العصر';

  @override
  String get asrShafi => 'الشافعي — العصر الأسبق';

  @override
  String get asrHanafi => 'الحنفي — العصر الآخر';

  @override
  String prayerOffset(Object name) {
    return 'تعديل $name بالدقائق';
  }

  @override
  String get prayerOffsetSuffix => 'دقيقة';

  @override
  String get savePrayerSettings => 'حفظ إعدادات المواقيت';

  @override
  String get wifiOnly => 'التحميل على الواي فاي فقط';

  @override
  String get downloads => 'التخزين والتحميلات';

  @override
  String downloadedSurahs(Object count) {
    return 'ملفات صوتية: $count سورة';
  }

  @override
  String usedSpace(Object size) {
    return 'الحجم المستخدم: $size ميجابايت';
  }

  @override
  String appVersion(Object version) {
    return 'نور $version — بياناتك كلها على جهازك';
  }

  @override
  String get downloadMushafTitle => 'تحميل المصحف كاملًا';

  @override
  String get downloadStart => 'ابدأ';

  @override
  String get downloadCancel => 'إلغاء';

  @override
  String get downloadRetry => 'أعد المحاولة';

  @override
  String get downloadBatterySettings => 'إعدادات التطبيق';

  @override
  String get surahRetry => 'أعد المحاولة';

  @override
  String downloadSequential(Object count) {
    return 'سيُحمَّل $count سورة تسلسليًا، ويمكن الاستماع إليها بدون إنترنت.';
  }

  @override
  String downloadEstimatedSize(Object size) {
    return 'الحجم المتوقع: $size';
  }

  @override
  String get downloadKeepOpenIos =>
      'أبقِ التطبيق مفتوحًا وثبّته على الشاشة الرئيسية';

  @override
  String get downloadAndroidBackground =>
      'قد يوقف النظام التحميل في الخلفية لتوفير البطارية. اسمح للتطبيق بالعمل في الخلفية من الإعدادات.';

  @override
  String get searchHint => 'ابحث بكلمة، جزء آية، أو حديث…';

  @override
  String get changeTheme => 'تغيير المظهر';

  @override
  String get openSettings => 'الإعدادات';

  @override
  String get openAstronomy => 'الفلك وأسرار السماء';

  @override
  String get sahihTitle => 'ترجمة Sahih International';

  @override
  String get sahihBadge => 'المصدر: ترجمة معتمدة من alquran.cloud (en.sahih)';

  @override
  String get hadithSourceBadge => 'المصدر: صحيح البخاري — Sunnah.com';

  @override
  String get hadithEnglishBadge => 'ترجمة إنجليزية معتمدة من Sunnah.com';

  @override
  String get gradeDocumented => 'درجة موثقة';

  @override
  String get narrator => 'الراوي';

  @override
  String get copy => 'نسخ';

  @override
  String get share => 'مشاركة';

  @override
  String get favorite => 'مفضلة';

  @override
  String get allSections => 'الكل';
}
