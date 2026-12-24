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

  /// No description provided for @athkar.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get athkar;

  /// No description provided for @astronomy.
  ///
  /// In ar, this message translates to:
  /// **'الفلك'**
  String get astronomy;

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
  /// **'التنزيل يعمل أثناء فتح التطبيق فقط؛ قد يوقفه تعليق التطبيق أو إغلاقه قسريًا.'**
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

  /// No description provided for @globalIndex.
  ///
  /// In ar, this message translates to:
  /// **'الفهرس الشامل'**
  String get globalIndex;

  /// No description provided for @globalIndexSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بحث وتصفح كل المحتوى والتنقل noor://'**
  String get globalIndexSubtitle;

  /// No description provided for @astronomyAndSky.
  ///
  /// In ar, this message translates to:
  /// **'الفلك وأسرار السماء'**
  String get astronomyAndSky;

  /// No description provided for @identityCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة هوية نور'**
  String get identityCardTitle;

  /// No description provided for @identityCardSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مسارات ومستوى تعلّم تختارها أنت — بلا درجة أو استنتاج شخصي'**
  String get identityCardSubtitle;

  /// No description provided for @dailyDiscoverySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت، اهتماماتك، أحداث فلكية موثّقة، ومادة تعليمية'**
  String get dailyDiscoverySubtitle;

  /// No description provided for @sectionedDiscoverySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ديني، فلكي، تاريخي، علمي — تنقّل وفلاتر وإشعارات مستقلة'**
  String get sectionedDiscoverySubtitle;

  /// No description provided for @aboutSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'شعار نور، الهوية، والتراخيص'**
  String get aboutSubtitle;

  /// No description provided for @sourcesSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الخطوط وإسناد الميزات'**
  String get sourcesSubtitle;

  /// No description provided for @prayerSettings.
  ///
  /// In ar, this message translates to:
  /// **'ضبط المواقيت'**
  String get prayerSettings;

  /// No description provided for @minutesAdjustNote.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الدقائق (من -60 إلى +60). اتركها صفرًا للقيمة الافتراضية.'**
  String get minutesAdjustNote;

  /// No description provided for @arabicDigits.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام الهندية العربية في الفلك'**
  String get arabicDigits;

  /// No description provided for @arabicDigitsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الافتراض ٠١٢٣ — يمكن عرض 1234 فورًا'**
  String get arabicDigitsSubtitle;

  /// No description provided for @storageTitle.
  ///
  /// In ar, this message translates to:
  /// **'التخزين والتحميلات'**
  String get storageTitle;

  /// No description provided for @storageManagement.
  ///
  /// In ar, this message translates to:
  /// **'إدارة تخزين التلاوات'**
  String get storageManagement;

  /// No description provided for @storageManagementSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مساحة القارئ، ملفات .mp3 الموحّدة، حذف السور'**
  String get storageManagementSubtitle;

  /// No description provided for @downloadNote.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل يعمل أثناء فتح التطبيق فقط على Android وiPhone. لا يُستخدم WorkManager ولا تحميل خلفي بعد تعليق التطبيق أو إغلاقه قسريًا.'**
  String get downloadNote;

  /// No description provided for @backupTitle.
  ///
  /// In ar, this message translates to:
  /// **'النسخة الاحتياطية المحلية'**
  String get backupTitle;

  /// No description provided for @nextPrayer.
  ///
  /// In ar, this message translates to:
  /// **'الصلاة القادمة'**
  String get nextPrayer;

  /// No description provided for @scheduledAt.
  ///
  /// In ar, this message translates to:
  /// **'موعدها {time}'**
  String scheduledAt(Object time);

  /// No description provided for @todayTimes.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت اليوم'**
  String get todayTimes;

  /// No description provided for @notPrayer.
  ///
  /// In ar, this message translates to:
  /// **'ليست صلاة'**
  String get notPrayer;

  /// No description provided for @adhanAlert.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه الأذان'**
  String get adhanAlert;

  /// No description provided for @qiblaDirection.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه القبلة'**
  String get qiblaDirection;

  /// No description provided for @compassUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'البوصلة غير متاحة على هذا الجهاز. يمكنك استخدام الزاوية التقريبية أدناه.'**
  String get compassUnavailable;

  /// No description provided for @angleFromNorth.
  ///
  /// In ar, this message translates to:
  /// **'الزاوية من الشمال: {angle}°'**
  String angleFromNorth(Object angle);

  /// No description provided for @loadingPrayer.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ جلب المواقيت…'**
  String get loadingPrayer;

  /// No description provided for @locationPermission.
  ///
  /// In ar, this message translates to:
  /// **'الموقع'**
  String get locationPermission;

  /// No description provided for @locationFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحديد الموقع.'**
  String get locationFailed;

  /// No description provided for @indexTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفهرس الشامل'**
  String get indexTitle;

  /// No description provided for @searchInIndex.
  ///
  /// In ar, this message translates to:
  /// **'البحث في الفهرس'**
  String get searchInIndex;

  /// No description provided for @notBuilt.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم بناء الفهرس بعد'**
  String get notBuilt;

  /// No description provided for @building.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ البناء…'**
  String get building;

  /// No description provided for @indexFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل بناء الفهرس: {message}'**
  String indexFailed(Object message);

  /// No description provided for @indexedContent.
  ///
  /// In ar, this message translates to:
  /// **'محتوى التطبيق المفهرس'**
  String get indexedContent;

  /// No description provided for @records.
  ///
  /// In ar, this message translates to:
  /// **'السجلات:'**
  String get records;

  /// No description provided for @itemCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} عنصر'**
  String itemCount(Object count);

  /// No description provided for @noResults.
  ///
  /// In ar, this message translates to:
  /// **'لا نتائج'**
  String get noResults;

  /// No description provided for @sectionedTitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتشاف اليوم — أقسام مستقلة'**
  String get sectionedTitle;

  /// No description provided for @sectionReligious.
  ///
  /// In ar, this message translates to:
  /// **'ديني'**
  String get sectionReligious;

  /// No description provided for @sectionAstronomy.
  ///
  /// In ar, this message translates to:
  /// **'فلكي'**
  String get sectionAstronomy;

  /// No description provided for @sectionHistorical.
  ///
  /// In ar, this message translates to:
  /// **'تاريخي'**
  String get sectionHistorical;

  /// No description provided for @sectionScientific.
  ///
  /// In ar, this message translates to:
  /// **'علمي'**
  String get sectionScientific;

  /// No description provided for @notifySection.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه {name}'**
  String notifySection(Object name);

  /// No description provided for @notifySectionSub.
  ///
  /// In ar, this message translates to:
  /// **'إعداد مستقل لهذا القسم وحده.'**
  String get notifySectionSub;

  /// No description provided for @exceptionalNote.
  ///
  /// In ar, this message translates to:
  /// **'الأحداث الاستثنائية العالمية تظل ظاهرة في التغذية العامة بغض النظر عن الفلاتر.'**
  String get exceptionalNote;

  /// No description provided for @source.
  ///
  /// In ar, this message translates to:
  /// **'المصدر: {source}'**
  String source(Object source);

  /// No description provided for @sourceFetchedAt.
  ///
  /// In ar, this message translates to:
  /// **'المصدر: {source} — وقت الجلب: {time}'**
  String sourceFetchedAt(Object source, Object time);

  /// No description provided for @confirmTopic.
  ///
  /// In ar, this message translates to:
  /// **'اعتماد هذا الموضوع'**
  String get confirmTopic;

  /// No description provided for @confirmedTopic.
  ///
  /// In ar, this message translates to:
  /// **'اعتمد المستخدم هذا الموضوع دون أي تقييم'**
  String get confirmedTopic;

  /// No description provided for @sectionUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'القسم غير متاح.'**
  String get sectionUnavailable;

  /// No description provided for @loadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل الاكتشاف على الجهاز.'**
  String get loadFailed;

  /// No description provided for @close.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get close;

  /// No description provided for @reminder.
  ///
  /// In ar, this message translates to:
  /// **'ذكّرني'**
  String get reminder;

  /// No description provided for @prayerSettingsSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ إعدادات المواقيت'**
  String get prayerSettingsSaved;

  /// No description provided for @indexSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'بحث في الفهرس...'**
  String get indexSearchHint;

  /// No description provided for @skyLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حساب سماء اليوم.'**
  String get skyLoadFailed;

  /// No description provided for @skyDuration.
  ///
  /// In ar, this message translates to:
  /// **'{hours} ساعة و{minutes} دقيقة'**
  String skyDuration(Object hours, Object minutes);

  /// No description provided for @skyNoEventToday.
  ///
  /// In ar, this message translates to:
  /// **'لا يحدث في هذا اليوم'**
  String get skyNoEventToday;

  /// No description provided for @skyNoEvent.
  ///
  /// In ar, this message translates to:
  /// **'لا يحدث'**
  String get skyNoEvent;

  /// No description provided for @skyNoAltitude.
  ///
  /// In ar, this message translates to:
  /// **'الارتفاع غير محسوب لهذا الموقع'**
  String get skyNoAltitude;

  /// No description provided for @skyNotAboveHorizon.
  ///
  /// In ar, this message translates to:
  /// **'ليس فوق الأفق الآن'**
  String get skyNotAboveHorizon;

  /// No description provided for @skyDarkNow.
  ///
  /// In ar, this message translates to:
  /// **'الآن — السماء مظلمة'**
  String get skyDarkNow;

  /// No description provided for @skyLowMoonlight.
  ///
  /// In ar, this message translates to:
  /// **'فوق الأفق الآن — الإضاءة قليلة'**
  String get skyLowMoonlight;

  /// No description provided for @skyAboveHorizonNow.
  ///
  /// In ar, this message translates to:
  /// **'الآن — فوق الأفق'**
  String get skyAboveHorizonNow;

  /// No description provided for @moonDiscSemantics.
  ///
  /// In ar, this message translates to:
  /// **'قرص القمر: {name}، إضاءة {illumination} بالمئة'**
  String moonDiscSemantics(Object illumination, Object name);

  /// No description provided for @moonTodayPhase.
  ///
  /// In ar, this message translates to:
  /// **'القمر — طور اليوم'**
  String get moonTodayPhase;

  /// No description provided for @moonLabel.
  ///
  /// In ar, this message translates to:
  /// **'القمر: {name}'**
  String moonLabel(Object name);

  /// No description provided for @moonAge.
  ///
  /// In ar, this message translates to:
  /// **'العمر التقريبي: {age} يوم'**
  String moonAge(Object age);

  /// No description provided for @moonIllumination.
  ///
  /// In ar, this message translates to:
  /// **'الإضاءة: {value}٪'**
  String moonIllumination(Object value);

  /// No description provided for @phaseAngle.
  ///
  /// In ar, this message translates to:
  /// **'زاوية الطور'**
  String get phaseAngle;

  /// No description provided for @elongation.
  ///
  /// In ar, this message translates to:
  /// **'الاستطالة'**
  String get elongation;

  /// No description provided for @elongationNote.
  ///
  /// In ar, this message translates to:
  /// **'الاستطالة وصف هندسي فلكي فقط، وليس تنبؤًا.'**
  String get elongationNote;

  /// No description provided for @timesEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'أوقات اليوم'**
  String get timesEyebrow;

  /// No description provided for @sunMoonPath.
  ///
  /// In ar, this message translates to:
  /// **'مسار الشمس والقمر'**
  String get sunMoonPath;

  /// No description provided for @localTimesNote.
  ///
  /// In ar, this message translates to:
  /// **'كل الأوقات بالتوقيت المحلي لموقع الرصد'**
  String get localTimesNote;

  /// No description provided for @dayArcSemantics.
  ///
  /// In ar, this message translates to:
  /// **'قوس يومي يوضّح شروق الشمس وظهرها وغروبها، مع طلوع القمر وغروبه إن وُجدا'**
  String get dayArcSemantics;

  /// No description provided for @sunrise.
  ///
  /// In ar, this message translates to:
  /// **'شروق الشمس'**
  String get sunrise;

  /// No description provided for @solarNoon.
  ///
  /// In ar, this message translates to:
  /// **'الظهر الفلكي'**
  String get solarNoon;

  /// No description provided for @sunset.
  ///
  /// In ar, this message translates to:
  /// **'غروب الشمس'**
  String get sunset;

  /// No description provided for @moonrise.
  ///
  /// In ar, this message translates to:
  /// **'طلوع القمر'**
  String get moonrise;

  /// No description provided for @moonset.
  ///
  /// In ar, this message translates to:
  /// **'غروب القمر'**
  String get moonset;

  /// No description provided for @dayLength.
  ///
  /// In ar, this message translates to:
  /// **'طول النهار: {duration}'**
  String dayLength(Object duration);

  /// No description provided for @polarDay.
  ///
  /// In ar, this message translates to:
  /// **'نهار قطبي: لا شروق ولا غروب اليوم.'**
  String get polarDay;

  /// No description provided for @polarNight.
  ///
  /// In ar, this message translates to:
  /// **'ليل قطبي: لا شروق ولا غروب اليوم.'**
  String get polarNight;

  /// No description provided for @magnitudeUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'القدر غير متاح من البيانات المحلية'**
  String get magnitudeUnavailable;

  /// No description provided for @moonProximity.
  ///
  /// In ar, this message translates to:
  /// **'قرب القمر · {degrees}°'**
  String moonProximity(Object degrees);

  /// No description provided for @bestViewing.
  ///
  /// In ar, this message translates to:
  /// **'أفضل وقت للرصد: {time}'**
  String bestViewing(Object time);

  /// No description provided for @altitudeAzimuth.
  ///
  /// In ar, this message translates to:
  /// **'الارتفاع: {altitude}° — السمت: {azimuth}°'**
  String altitudeAzimuth(Object altitude, Object azimuth);

  /// No description provided for @magnitudeNote.
  ///
  /// In ar, this message translates to:
  /// **'القدر: غير متاح في البيانات المحلية؛ النقطة تمييز بصري فقط.'**
  String get magnitudeNote;

  /// No description provided for @loadingSky.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ حساب سماء اليوم…'**
  String get loadingSky;

  /// No description provided for @skyToday.
  ///
  /// In ar, this message translates to:
  /// **'سماء اليوم'**
  String get skyToday;

  /// No description provided for @localObservation.
  ///
  /// In ar, this message translates to:
  /// **'رصد محلي'**
  String get localObservation;

  /// No description provided for @observingSite.
  ///
  /// In ar, this message translates to:
  /// **'موقع الرصد: {site}'**
  String observingSite(Object site);

  /// No description provided for @defaultLocationNote.
  ///
  /// In ar, this message translates to:
  /// **'موقع تقريبي؛ اضبط موقعك من شاشة المواقيت للحصول على أوقات أدق.'**
  String get defaultLocationNote;

  /// No description provided for @timeZoneDate.
  ///
  /// In ar, this message translates to:
  /// **'المنطقة الزمنية: {zone} — التاريخ: {date}'**
  String timeZoneDate(Object date, Object zone);

  /// No description provided for @calculatedLocal.
  ///
  /// In ar, this message translates to:
  /// **'وقت الحساب (المحلي): {time}'**
  String calculatedLocal(Object time);

  /// No description provided for @sunriseLabel.
  ///
  /// In ar, this message translates to:
  /// **'شروق الشمس: {time}'**
  String sunriseLabel(Object time);

  /// No description provided for @sunsetLabel.
  ///
  /// In ar, this message translates to:
  /// **'غروب الشمس: {time}'**
  String sunsetLabel(Object time);

  /// No description provided for @skyNow.
  ///
  /// In ar, this message translates to:
  /// **'السماء الآن'**
  String get skyNow;

  /// No description provided for @visibleBodiesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأجرام الظاهرة'**
  String get visibleBodiesTitle;

  /// No description provided for @visibleBodies.
  ///
  /// In ar, this message translates to:
  /// **'{visible} من {total} فوق الأفق'**
  String visibleBodies(Object total, Object visible);

  /// No description provided for @nightObservation.
  ///
  /// In ar, this message translates to:
  /// **'الرصد الليلي'**
  String get nightObservation;

  /// No description provided for @worthWatching.
  ///
  /// In ar, this message translates to:
  /// **'أجرام تستحق النظر'**
  String get worthWatching;

  /// No description provided for @observationGeometry.
  ///
  /// In ar, this message translates to:
  /// **'هندسة لحظة الرصد'**
  String get observationGeometry;

  /// No description provided for @angularConjunctions.
  ///
  /// In ar, this message translates to:
  /// **'تقاربات زاوية وقت الرصد'**
  String get angularConjunctions;

  /// No description provided for @noConjunctions.
  ///
  /// In ar, this message translates to:
  /// **'لا تقاربات ضمن ٥ درجات في لحظة الرصد هذه.'**
  String get noConjunctions;

  /// No description provided for @apparentConjunctionNote.
  ///
  /// In ar, this message translates to:
  /// **'التقارب الزاوي حساب ظاهري، وليس تنبؤًا.'**
  String get apparentConjunctionNote;

  /// No description provided for @verifiedSources.
  ///
  /// In ar, this message translates to:
  /// **'مصادر موثّقة'**
  String get verifiedSources;

  /// No description provided for @upcomingEvents.
  ///
  /// In ar, this message translates to:
  /// **'الأحداث القادمة ({days} يومًا)'**
  String upcomingEvents(Object days);

  /// No description provided for @refresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get refresh;

  /// No description provided for @noVerifiedEvents.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أحداث موثّقة في هذه الفترة ضمن البيانات المتاحة.'**
  String get noVerifiedEvents;

  /// No description provided for @alertPrefix.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه: {message}'**
  String alertPrefix(Object message);

  /// No description provided for @astronomyDisclaimerFull.
  ///
  /// In ar, this message translates to:
  /// **'هذه معلومات فلكية تعليمية عامة، ولا تُستخدم للاستدلال على الشخصية أو الصحة أو الحظ أو المستقبل.'**
  String get astronomyDisclaimerFull;

  /// No description provided for @localCalculationSourceFull.
  ///
  /// In ar, this message translates to:
  /// **'حسابات فلكية محلية موثقة (خوارزميات Meeus وبيانات NASA)'**
  String get localCalculationSourceFull;

  /// No description provided for @monthJanuary.
  ///
  /// In ar, this message translates to:
  /// **'يناير'**
  String get monthJanuary;

  /// No description provided for @monthFebruary.
  ///
  /// In ar, this message translates to:
  /// **'فبراير'**
  String get monthFebruary;

  /// No description provided for @monthMarch.
  ///
  /// In ar, this message translates to:
  /// **'مارس'**
  String get monthMarch;

  /// No description provided for @monthApril.
  ///
  /// In ar, this message translates to:
  /// **'أبريل'**
  String get monthApril;

  /// No description provided for @monthMay.
  ///
  /// In ar, this message translates to:
  /// **'مايو'**
  String get monthMay;

  /// No description provided for @monthJune.
  ///
  /// In ar, this message translates to:
  /// **'يونيو'**
  String get monthJune;

  /// No description provided for @monthJuly.
  ///
  /// In ar, this message translates to:
  /// **'يوليو'**
  String get monthJuly;

  /// No description provided for @monthAugust.
  ///
  /// In ar, this message translates to:
  /// **'أغسطس'**
  String get monthAugust;

  /// No description provided for @monthSeptember.
  ///
  /// In ar, this message translates to:
  /// **'سبتمبر'**
  String get monthSeptember;

  /// No description provided for @monthOctober.
  ///
  /// In ar, this message translates to:
  /// **'أكتوبر'**
  String get monthOctober;

  /// No description provided for @monthNovember.
  ///
  /// In ar, this message translates to:
  /// **'نوفمبر'**
  String get monthNovember;

  /// No description provided for @monthDecember.
  ///
  /// In ar, this message translates to:
  /// **'ديسمبر'**
  String get monthDecember;

  /// No description provided for @filterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get filterAll;

  /// No description provided for @filterMoonPhases.
  ///
  /// In ar, this message translates to:
  /// **'أطوار القمر'**
  String get filterMoonPhases;

  /// No description provided for @filterSeasons.
  ///
  /// In ar, this message translates to:
  /// **'الفصول'**
  String get filterSeasons;

  /// No description provided for @filterPlanetary.
  ///
  /// In ar, this message translates to:
  /// **'الظواهر الكوكبية'**
  String get filterPlanetary;

  /// No description provided for @filterRiseSet.
  ///
  /// In ar, this message translates to:
  /// **'الشروق والغروب'**
  String get filterRiseSet;

  /// No description provided for @filterMeteorsEclipses.
  ///
  /// In ar, this message translates to:
  /// **'الشهب والكسوف'**
  String get filterMeteorsEclipses;

  /// No description provided for @yearDayHeader.
  ///
  /// In ar, this message translates to:
  /// **'{month} {day}'**
  String yearDayHeader(Object day, Object month);

  /// No description provided for @noUpcomingThisMonth.
  ///
  /// In ar, this message translates to:
  /// **'لا حدث قادم في هذا الشهر'**
  String get noUpcomingThisMonth;

  /// No description provided for @inDays.
  ///
  /// In ar, this message translates to:
  /// **'بعد {days} يوم'**
  String inDays(Object days);

  /// No description provided for @inDaysHours.
  ///
  /// In ar, this message translates to:
  /// **'بعد {days} يوم و{hours} ساعة'**
  String inDaysHours(Object days, Object hours);

  /// No description provided for @inHours.
  ///
  /// In ar, this message translates to:
  /// **'بعد {hours} ساعة'**
  String inHours(Object hours);

  /// No description provided for @nowShort.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get nowShort;

  /// No description provided for @pastReminder.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحدث ماضٍ؛ لا يمكن جدولة تذكير له.'**
  String get pastReminder;

  /// No description provided for @reminderScheduled.
  ///
  /// In ar, this message translates to:
  /// **'تم جدولة تذكير محلي: {title}'**
  String reminderScheduled(Object title);

  /// No description provided for @reminderFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت جدولة التذكير على هذا الجهاز.'**
  String get reminderFailed;

  /// No description provided for @eventDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الحدث'**
  String get eventDetails;

  /// No description provided for @eventIllustration.
  ///
  /// In ar, this message translates to:
  /// **'رسم توضيحي لنوع {category}'**
  String eventIllustration(Object category);

  /// No description provided for @yearEvents.
  ///
  /// In ar, this message translates to:
  /// **'أحداث السنة'**
  String get yearEvents;

  /// No description provided for @defaultSiteSuffix.
  ///
  /// In ar, this message translates to:
  /// **' (افتراضي مُعلَن)'**
  String get defaultSiteSuffix;

  /// No description provided for @previousYear.
  ///
  /// In ar, this message translates to:
  /// **'السنة السابقة'**
  String get previousYear;

  /// No description provided for @yearLabel.
  ///
  /// In ar, this message translates to:
  /// **'سنة {year}'**
  String yearLabel(Object year);

  /// No description provided for @nextYear.
  ///
  /// In ar, this message translates to:
  /// **'السنة التالية'**
  String get nextYear;

  /// No description provided for @nextEvent.
  ///
  /// In ar, this message translates to:
  /// **'الحدث القادم'**
  String get nextEvent;

  /// No description provided for @yearDisclaimer.
  ///
  /// In ar, this message translates to:
  /// **'الفصول والظواهر وأطوار القمر وشروق/غروب الشمس والقمر محسوبة محليًا؛ الكسوف والشهب من لقطة ناسا المراجعة. التذكيرات محلية ولا تُرسل بياناتك.'**
  String get yearDisclaimer;

  /// No description provided for @loadingMonthEvents.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ حساب أحداث الشهر…'**
  String get loadingMonthEvents;

  /// No description provided for @noMonthEvents.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أحداث موثّقة في هذا الشهر ضمن البيانات المتاحة.'**
  String get noMonthEvents;

  /// No description provided for @eventTimeLocal.
  ///
  /// In ar, this message translates to:
  /// **'{date} — {time} (توقيت محلي)'**
  String eventTimeLocal(Object date, Object time);

  /// No description provided for @eventNightSingle.
  ///
  /// In ar, this message translates to:
  /// **'ليلة {date} — لا يوجد وقت محدد في المصدر'**
  String eventNightSingle(Object date);

  /// No description provided for @eventNightRange.
  ///
  /// In ar, this message translates to:
  /// **'ليلة {start} – {end} — لا يوجد وقت محدد في المصدر'**
  String eventNightRange(Object end, Object start);

  /// No description provided for @eventDateOnly.
  ///
  /// In ar, this message translates to:
  /// **'{date} — التاريخ في المصدر، بدون وقت محدد'**
  String eventDateOnly(Object date);

  /// No description provided for @categoryMoonPhase.
  ///
  /// In ar, this message translates to:
  /// **'طور القمر'**
  String get categoryMoonPhase;

  /// No description provided for @categoryMeteorShower.
  ///
  /// In ar, this message translates to:
  /// **'زخة شهب'**
  String get categoryMeteorShower;

  /// No description provided for @categoryEclipse.
  ///
  /// In ar, this message translates to:
  /// **'كسوف'**
  String get categoryEclipse;

  /// No description provided for @categoryConjunction.
  ///
  /// In ar, this message translates to:
  /// **'تقارب'**
  String get categoryConjunction;

  /// No description provided for @categoryObservation.
  ///
  /// In ar, this message translates to:
  /// **'فرصة رصد'**
  String get categoryObservation;

  /// No description provided for @categorySeason.
  ///
  /// In ar, this message translates to:
  /// **'فصل فلكي'**
  String get categorySeason;

  /// No description provided for @categoryPlanetPhenomenon.
  ///
  /// In ar, this message translates to:
  /// **'ظاهرة كوكبية'**
  String get categoryPlanetPhenomenon;

  /// No description provided for @categoryRiseSet.
  ///
  /// In ar, this message translates to:
  /// **'شروق وغروب'**
  String get categoryRiseSet;

  /// No description provided for @sourceNasaCatalog.
  ///
  /// In ar, this message translates to:
  /// **'كتالوج NASA'**
  String get sourceNasaCatalog;

  /// No description provided for @sourceJplHorizons.
  ///
  /// In ar, this message translates to:
  /// **'NASA/JPL Horizons'**
  String get sourceJplHorizons;

  /// No description provided for @sourceLocalCalculation.
  ///
  /// In ar, this message translates to:
  /// **'حساب محلي موثّق'**
  String get sourceLocalCalculation;

  /// No description provided for @observationConditions.
  ///
  /// In ar, this message translates to:
  /// **'شروط الرصد: {value}'**
  String observationConditions(Object value);

  /// No description provided for @geographicVisibility.
  ///
  /// In ar, this message translates to:
  /// **'الرؤية الجغرافية: {value}'**
  String geographicVisibility(Object value);

  /// No description provided for @eventSource.
  ///
  /// In ar, this message translates to:
  /// **'المصدر ({kind}): {name}'**
  String eventSource(Object kind, Object name);

  /// No description provided for @locationPermissionRequired.
  ///
  /// In ar, this message translates to:
  /// **'يلزم السماح بالوصول إلى الموقع من إعدادات الجهاز.'**
  String get locationPermissionRequired;

  /// No description provided for @fallbackLocation.
  ///
  /// In ar, this message translates to:
  /// **'يتم استخدام تقدير موقع القاهرة'**
  String get fallbackLocation;

  /// No description provided for @indexCategoryQuran.
  ///
  /// In ar, this message translates to:
  /// **'القرآن'**
  String get indexCategoryQuran;

  /// No description provided for @indexCategoryHadith.
  ///
  /// In ar, this message translates to:
  /// **'الحديث'**
  String get indexCategoryHadith;

  /// No description provided for @indexCategoryAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get indexCategoryAdhkar;

  /// No description provided for @indexCategoryEvent.
  ///
  /// In ar, this message translates to:
  /// **'الأحداث'**
  String get indexCategoryEvent;

  /// No description provided for @indexCategoryAstronomy.
  ///
  /// In ar, this message translates to:
  /// **'الفلك'**
  String get indexCategoryAstronomy;

  /// No description provided for @indexCategoryScreen.
  ///
  /// In ar, this message translates to:
  /// **'الشاشات'**
  String get indexCategoryScreen;

  /// No description provided for @appUpdatesTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديثات التطبيق'**
  String get appUpdatesTitle;

  /// No description provided for @appUpdatesCurrentVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار الحالي: {version}'**
  String appUpdatesCurrentVersion(Object version);

  /// No description provided for @appUpdatesLastCheck.
  ///
  /// In ar, this message translates to:
  /// **'آخر فحص: {time}'**
  String appUpdatesLastCheck(Object time);

  /// No description provided for @appUpdatesNeverChecked.
  ///
  /// In ar, this message translates to:
  /// **'لم يُجرَ فحص بعد'**
  String get appUpdatesNeverChecked;

  /// No description provided for @appUpdatesAutoNote.
  ///
  /// In ar, this message translates to:
  /// **'يُفحص التحديث تلقائيًا عند تعطيل توفير البيانات (مرة كل 12 ساعة).'**
  String get appUpdatesAutoNote;

  /// No description provided for @appUpdatesCheckNow.
  ///
  /// In ar, this message translates to:
  /// **'التحقق من وجود تحديثات'**
  String get appUpdatesCheckNow;

  /// No description provided for @appUpdatesChecking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من التحديثات…'**
  String get appUpdatesChecking;

  /// No description provided for @appUpdatesUpToDate.
  ///
  /// In ar, this message translates to:
  /// **'أنت تستخدم أحدث إصدار ({version}).'**
  String appUpdatesUpToDate(Object version);

  /// No description provided for @appUpdatesCheckFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من التحديثات. تحقق من الاتصال وحاول مرة أخرى.'**
  String get appUpdatesCheckFailed;

  /// No description provided for @appUpdatesAvailableTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديث جديد متاح'**
  String get appUpdatesAvailableTitle;

  /// No description provided for @appUpdatesVersionLine.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version}'**
  String appUpdatesVersionLine(Object version);

  /// No description provided for @appUpdatesSizeLabel.
  ///
  /// In ar, this message translates to:
  /// **'حجم الملف: {size}'**
  String appUpdatesSizeLabel(Object size);

  /// No description provided for @appUpdatesSizeUnknown.
  ///
  /// In ar, this message translates to:
  /// **'غير معروف'**
  String get appUpdatesSizeUnknown;

  /// No description provided for @appUpdatesNotesTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملخص التحديثات'**
  String get appUpdatesNotesTitle;

  /// No description provided for @appUpdatesNow.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الآن'**
  String get appUpdatesNow;

  /// No description provided for @appUpdatesLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقًا'**
  String get appUpdatesLater;

  /// No description provided for @appUpdatesRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get appUpdatesRetry;

  /// No description provided for @appUpdatesDownloading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل التحديث… {percent}%'**
  String appUpdatesDownloading(Object percent);

  /// No description provided for @appUpdatesDownloadingUnknown.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل التحديث…'**
  String get appUpdatesDownloadingUnknown;

  /// No description provided for @appUpdatesPreparing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ فك الضغط وتجهيز التحديث…'**
  String get appUpdatesPreparing;

  /// No description provided for @appUpdatesRestarting.
  ///
  /// In ar, this message translates to:
  /// **'سيُغلق التطبيق لتطبيق التحديث ثم يُعاد تشغيله تلقائيًا.'**
  String get appUpdatesRestarting;

  /// No description provided for @appUpdatesOpenBrowser.
  ///
  /// In ar, this message translates to:
  /// **'سيُفتح رابط التحميل المباشر في المتصفح.'**
  String get appUpdatesOpenBrowser;

  /// No description provided for @appUpdatesDownloadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل التحديث أو تجهيزه. حاول مرة أخرى.'**
  String get appUpdatesDownloadFailed;

  /// No description provided for @appUpdatesAndroidInstallNote.
  ///
  /// In ar, this message translates to:
  /// **'سيُنزَّل ملف التحديث داخل التطبيق ثم يُفتح مثبّت أندرويد. قد يلزم السماح لنور بتثبيت التطبيقات.'**
  String get appUpdatesAndroidInstallNote;

  /// No description provided for @appUpdatesInstalling.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ فتح مثبّت أندرويد…'**
  String get appUpdatesInstalling;

  /// No description provided for @appUpdatesInstallPermissionRequired.
  ///
  /// In ar, this message translates to:
  /// **'اسمح لنور بتثبيت التطبيقات من إعدادات الجهاز، ثم اضغط «إعادة المحاولة».'**
  String get appUpdatesInstallPermissionRequired;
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
