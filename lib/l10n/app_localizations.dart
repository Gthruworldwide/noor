import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In ar, this message translates to:
  /// **'نور'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In ar, this message translates to:
  /// **'رفيقك اليومي في الصلاة والقرآن والسنة'**
  String get appTagline;

  /// No description provided for @prayerTimes.
  ///
  /// In ar, this message translates to:
  /// **'المواقيت'**
  String get prayerTimes;

  /// No description provided for @quran.
  ///
  /// In ar, this message translates to:
  /// **'المصحف'**
  String get quran;

  /// No description provided for @audio.
  ///
  /// In ar, this message translates to:
  /// **'الاستماع'**
  String get audio;

  /// No description provided for @hadith.
  ///
  /// In ar, this message translates to:
  /// **'الأحاديث'**
  String get hadith;

  /// No description provided for @ask.
  ///
  /// In ar, this message translates to:
  /// **'اسأل'**
  String get ask;

  /// No description provided for @search.
  ///
  /// In ar, this message translates to:
  /// **'البحث'**
  String get search;

  /// No description provided for @settings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get language;

  /// No description provided for @languageArabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @languageEnglish.
  ///
  /// In ar, this message translates to:
  /// **'الإنجليزية'**
  String get languageEnglish;

  /// No description provided for @languageSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديد لغة واجهة التطبيق واتجاه العرض (RTL للعربية، LTR للإنجليزية)'**
  String get languageSubtitle;

  /// No description provided for @darkMode.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الليلي'**
  String get darkMode;

  /// No description provided for @continueReading.
  ///
  /// In ar, this message translates to:
  /// **'متابعة القراءة — {surah}, الآية {ayah}'**
  String continueReading(Object ayah, Object surah);

  /// No description provided for @loadingMushaf.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تجهيز المصحف… {percent}%'**
  String loadingMushaf(Object percent);

  /// No description provided for @loadingSurah.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ فتح السورة…'**
  String get loadingSurah;

  /// No description provided for @mushafUpdateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديث نص المصحف. أسماء السور متاحة محليًا.'**
  String get mushafUpdateFailed;

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry;

  /// No description provided for @decreaseFont.
  ///
  /// In ar, this message translates to:
  /// **'تصغير الخط'**
  String get decreaseFont;

  /// No description provided for @increaseFont.
  ///
  /// In ar, this message translates to:
  /// **'تكبير الخط'**
  String get increaseFont;

  /// No description provided for @sourceNotResponding.
  ///
  /// In ar, this message translates to:
  /// **'المصدر لا يستجيب الآن'**
  String get sourceNotResponding;

  /// No description provided for @details.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get details;

  /// No description provided for @about.
  ///
  /// In ar, this message translates to:
  /// **'عن التطبيق'**
  String get about;

  /// No description provided for @sources.
  ///
  /// In ar, this message translates to:
  /// **'المصادر والتراخيص'**
  String get sources;

  /// No description provided for @astronomyHub.
  ///
  /// In ar, this message translates to:
  /// **'سماء اليوم، سماء الميلاد، تعليم، وإشعارات — معلومات تعليمية لا تنبؤ'**
  String get astronomyHub;

  /// No description provided for @identityCard.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة هوية نور'**
  String get identityCard;

  /// No description provided for @dailyDiscovery.
  ///
  /// In ar, this message translates to:
  /// **'اكتشاف اليوم'**
  String get dailyDiscovery;

  /// No description provided for @sectionedDiscovery.
  ///
  /// In ar, this message translates to:
  /// **'اكتشاف اليوم — الأقسام الأربعة'**
  String get sectionedDiscovery;

  /// No description provided for @asrSchool.
  ///
  /// In ar, this message translates to:
  /// **'مذهب العصر'**
  String get asrSchool;

  /// No description provided for @asrShafi.
  ///
  /// In ar, this message translates to:
  /// **'الشافعي — العصر الأسبق'**
  String get asrShafi;

  /// No description provided for @asrHanafi.
  ///
  /// In ar, this message translates to:
  /// **'الحنفي — العصر الآخر'**
  String get asrHanafi;

  /// No description provided for @prayerOffset.
  ///
  /// In ar, this message translates to:
  /// **'تعديل {name} بالدقائق'**
  String prayerOffset(Object name);

  /// No description provided for @prayerOffsetSuffix.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة'**
  String get prayerOffsetSuffix;

  /// No description provided for @savePrayerSettings.
  ///
  /// In ar, this message translates to:
  /// **'حفظ إعدادات المواقيت'**
  String get savePrayerSettings;

  /// No description provided for @wifiOnly.
  ///
  /// In ar, this message translates to:
  /// **'التحميل على الواي فاي فقط'**
  String get wifiOnly;

  /// No description provided for @downloads.
  ///
  /// In ar, this message translates to:
  /// **'التخزين والتحميلات'**
  String get downloads;

  /// No description provided for @downloadedSurahs.
  ///
  /// In ar, this message translates to:
  /// **'ملفات صوتية: {count} سورة'**
  String downloadedSurahs(Object count);

  /// No description provided for @usedSpace.
  ///
  /// In ar, this message translates to:
  /// **'الحجم المستخدم: {size} ميجابايت'**
  String usedSpace(Object size);

  /// No description provided for @appVersion.
  ///
  /// In ar, this message translates to:
  /// **'نور {version} — بياناتك كلها على جهازك'**
  String appVersion(Object version);

  /// No description provided for @downloadMushafTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحميل المصحف كاملًا'**
  String get downloadMushafTitle;

  /// No description provided for @downloadStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ'**
  String get downloadStart;

  /// No description provided for @downloadCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get downloadCancel;

  /// No description provided for @downloadRetry.
  ///
  /// In ar, this message translates to:
  /// **'أعد المحاولة'**
  String get downloadRetry;

  /// No description provided for @downloadBatterySettings.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات التطبيق'**
  String get downloadBatterySettings;

  /// No description provided for @surahRetry.
  ///
  /// In ar, this message translates to:
  /// **'أعد المحاولة'**
  String get surahRetry;

  /// No description provided for @downloadSequential.
  ///
  /// In ar, this message translates to:
  /// **'سيُحمَّل {count} سورة تسلسليًا، ويمكن الاستماع إليها بدون إنترنت.'**
  String downloadSequential(Object count);

  /// No description provided for @downloadEstimatedSize.
  ///
  /// In ar, this message translates to:
  /// **'الحجم المتوقع: {size}'**
  String downloadEstimatedSize(Object size);

  /// No description provided for @downloadKeepOpenIos.
  ///
  /// In ar, this message translates to:
  /// **'أبقِ التطبيق مفتوحًا وثبّته على الشاشة الرئيسية'**
  String get downloadKeepOpenIos;

  /// No description provided for @downloadAndroidBackground.
  ///
  /// In ar, this message translates to:
  /// **'قد يوقف النظام التحميل في الخلفية لتوفير البطارية. اسمح للتطبيق بالعمل في الخلفية من الإعدادات.'**
  String get downloadAndroidBackground;

  /// No description provided for @searchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بكلمة، جزء آية، أو حديث…'**
  String get searchHint;

  /// No description provided for @changeTheme.
  ///
  /// In ar, this message translates to:
  /// **'تغيير المظهر'**
  String get changeTheme;

  /// No description provided for @openSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get openSettings;

  /// No description provided for @openAstronomy.
  ///
  /// In ar, this message translates to:
  /// **'الفلك وأسرار السماء'**
  String get openAstronomy;

  /// No description provided for @sahihTitle.
  ///
  /// In ar, this message translates to:
  /// **'ترجمة Sahih International'**
  String get sahihTitle;

  /// No description provided for @sahihBadge.
  ///
  /// In ar, this message translates to:
  /// **'المصدر: ترجمة معتمدة من alquran.cloud (en.sahih)'**
  String get sahihBadge;

  /// No description provided for @hadithSourceBadge.
  ///
  /// In ar, this message translates to:
  /// **'المصدر: صحيح البخاري — Sunnah.com'**
  String get hadithSourceBadge;

  /// No description provided for @hadithEnglishBadge.
  ///
  /// In ar, this message translates to:
  /// **'ترجمة إنجليزية معتمدة من Sunnah.com'**
  String get hadithEnglishBadge;

  /// No description provided for @gradeDocumented.
  ///
  /// In ar, this message translates to:
  /// **'درجة موثقة'**
  String get gradeDocumented;

  /// No description provided for @narrator.
  ///
  /// In ar, this message translates to:
  /// **'الراوي'**
  String get narrator;

  /// No description provided for @copy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get copy;

  /// No description provided for @share.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get share;

  /// No description provided for @favorite.
  ///
  /// In ar, this message translates to:
  /// **'مفضلة'**
  String get favorite;

  /// No description provided for @allSections.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get allSections;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
