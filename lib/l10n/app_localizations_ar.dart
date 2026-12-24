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
  String get athkar => 'الأذكار';

  @override
  String get astronomy => 'الفلك';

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
      'التنزيل يعمل أثناء فتح التطبيق فقط؛ قد يوقفه تعليق التطبيق أو إغلاقه قسريًا.';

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

  @override
  String get globalIndex => 'الفهرس الشامل';

  @override
  String get globalIndexSubtitle => 'بحث وتصفح كل المحتوى والتنقل noor://';

  @override
  String get astronomyAndSky => 'الفلك وأسرار السماء';

  @override
  String get identityCardTitle => 'بطاقة هوية نور';

  @override
  String get identityCardSubtitle =>
      'مسارات ومستوى تعلّم تختارها أنت — بلا درجة أو استنتاج شخصي';

  @override
  String get dailyDiscoverySubtitle =>
      'مواقيت، اهتماماتك، أحداث فلكية موثّقة، ومادة تعليمية';

  @override
  String get sectionedDiscoverySubtitle =>
      'ديني، فلكي، تاريخي، علمي — تنقّل وفلاتر وإشعارات مستقلة';

  @override
  String get aboutSubtitle => 'شعار نور، الهوية، والتراخيص';

  @override
  String get sourcesSubtitle => 'الخطوط وإسناد الميزات';

  @override
  String get prayerSettings => 'ضبط المواقيت';

  @override
  String get minutesAdjustNote =>
      'تعديل الدقائق (من -60 إلى +60). اتركها صفرًا للقيمة الافتراضية.';

  @override
  String get arabicDigits => 'الأرقام الهندية العربية في الفلك';

  @override
  String get arabicDigitsSubtitle => 'الافتراض ٠١٢٣ — يمكن عرض 1234 فورًا';

  @override
  String get storageTitle => 'التخزين والتحميلات';

  @override
  String get storageManagement => 'إدارة تخزين التلاوات';

  @override
  String get storageManagementSubtitle =>
      'مساحة القارئ، ملفات .mp3 الموحّدة، حذف السور';

  @override
  String get downloadNote =>
      'التنزيل يعمل أثناء فتح التطبيق فقط على Android وiPhone. لا يُستخدم WorkManager ولا تحميل خلفي بعد تعليق التطبيق أو إغلاقه قسريًا.';

  @override
  String get backupTitle => 'النسخة الاحتياطية المحلية';

  @override
  String get nextPrayer => 'الصلاة القادمة';

  @override
  String scheduledAt(Object time) {
    return 'موعدها $time';
  }

  @override
  String get todayTimes => 'مواقيت اليوم';

  @override
  String get notPrayer => 'ليست صلاة';

  @override
  String get adhanAlert => 'تنبيه الأذان';

  @override
  String get qiblaDirection => 'اتجاه القبلة';

  @override
  String get compassUnavailable =>
      'البوصلة غير متاحة على هذا الجهاز. يمكنك استخدام الزاوية التقريبية أدناه.';

  @override
  String angleFromNorth(Object angle) {
    return 'الزاوية من الشمال: $angle°';
  }

  @override
  String get loadingPrayer => 'جارٍ جلب المواقيت…';

  @override
  String get locationPermission => 'الموقع';

  @override
  String get locationFailed => 'تعذّر تحديد الموقع.';

  @override
  String get indexTitle => 'الفهرس الشامل';

  @override
  String get searchInIndex => 'البحث في الفهرس';

  @override
  String get notBuilt => 'لم يتم بناء الفهرس بعد';

  @override
  String get building => 'جارٍ البناء…';

  @override
  String indexFailed(Object message) {
    return 'فشل بناء الفهرس: $message';
  }

  @override
  String get indexedContent => 'محتوى التطبيق المفهرس';

  @override
  String get records => 'السجلات:';

  @override
  String itemCount(Object count) {
    return '$count عنصر';
  }

  @override
  String get noResults => 'لا نتائج';

  @override
  String get sectionedTitle => 'اكتشاف اليوم — أقسام مستقلة';

  @override
  String get sectionReligious => 'ديني';

  @override
  String get sectionAstronomy => 'فلكي';

  @override
  String get sectionHistorical => 'تاريخي';

  @override
  String get sectionScientific => 'علمي';

  @override
  String notifySection(Object name) {
    return 'تنبيه $name';
  }

  @override
  String get notifySectionSub => 'إعداد مستقل لهذا القسم وحده.';

  @override
  String get exceptionalNote =>
      'الأحداث الاستثنائية العالمية تظل ظاهرة في التغذية العامة بغض النظر عن الفلاتر.';

  @override
  String source(Object source) {
    return 'المصدر: $source';
  }

  @override
  String sourceFetchedAt(Object source, Object time) {
    return 'المصدر: $source — وقت الجلب: $time';
  }

  @override
  String get confirmTopic => 'اعتماد هذا الموضوع';

  @override
  String get confirmedTopic => 'اعتمد المستخدم هذا الموضوع دون أي تقييم';

  @override
  String get sectionUnavailable => 'القسم غير متاح.';

  @override
  String get loadFailed => 'تعذّر تحميل الاكتشاف على الجهاز.';

  @override
  String get close => 'إغلاق';

  @override
  String get reminder => 'ذكّرني';

  @override
  String get prayerSettingsSaved => 'تم حفظ إعدادات المواقيت';

  @override
  String get indexSearchHint => 'بحث في الفهرس...';

  @override
  String get skyLoadFailed => 'تعذّر حساب سماء اليوم.';

  @override
  String skyDuration(Object hours, Object minutes) {
    return '$hours ساعة و$minutes دقيقة';
  }

  @override
  String get skyNoEventToday => 'لا يحدث في هذا اليوم';

  @override
  String get skyNoEvent => 'لا يحدث';

  @override
  String get skyNoAltitude => 'الارتفاع غير محسوب لهذا الموقع';

  @override
  String get skyNotAboveHorizon => 'ليس فوق الأفق الآن';

  @override
  String get skyDarkNow => 'الآن — السماء مظلمة';

  @override
  String get skyLowMoonlight => 'فوق الأفق الآن — الإضاءة قليلة';

  @override
  String get skyAboveHorizonNow => 'الآن — فوق الأفق';

  @override
  String moonDiscSemantics(Object illumination, Object name) {
    return 'قرص القمر: $name، إضاءة $illumination بالمئة';
  }

  @override
  String get moonTodayPhase => 'القمر — طور اليوم';

  @override
  String moonLabel(Object name) {
    return 'القمر: $name';
  }

  @override
  String moonAge(Object age) {
    return 'العمر التقريبي: $age يوم';
  }

  @override
  String moonIllumination(Object value) {
    return 'الإضاءة: $value٪';
  }

  @override
  String get phaseAngle => 'زاوية الطور';

  @override
  String get elongation => 'الاستطالة';

  @override
  String get elongationNote => 'الاستطالة وصف هندسي فلكي فقط، وليس تنبؤًا.';

  @override
  String get timesEyebrow => 'أوقات اليوم';

  @override
  String get sunMoonPath => 'مسار الشمس والقمر';

  @override
  String get localTimesNote => 'كل الأوقات بالتوقيت المحلي لموقع الرصد';

  @override
  String get dayArcSemantics =>
      'قوس يومي يوضّح شروق الشمس وظهرها وغروبها، مع طلوع القمر وغروبه إن وُجدا';

  @override
  String get sunrise => 'شروق الشمس';

  @override
  String get solarNoon => 'الظهر الفلكي';

  @override
  String get sunset => 'غروب الشمس';

  @override
  String get moonrise => 'طلوع القمر';

  @override
  String get moonset => 'غروب القمر';

  @override
  String dayLength(Object duration) {
    return 'طول النهار: $duration';
  }

  @override
  String get polarDay => 'نهار قطبي: لا شروق ولا غروب اليوم.';

  @override
  String get polarNight => 'ليل قطبي: لا شروق ولا غروب اليوم.';

  @override
  String get magnitudeUnavailable => 'القدر غير متاح من البيانات المحلية';

  @override
  String moonProximity(Object degrees) {
    return 'قرب القمر · $degrees°';
  }

  @override
  String bestViewing(Object time) {
    return 'أفضل وقت للرصد: $time';
  }

  @override
  String altitudeAzimuth(Object altitude, Object azimuth) {
    return 'الارتفاع: $altitude° — السمت: $azimuth°';
  }

  @override
  String get magnitudeNote =>
      'القدر: غير متاح في البيانات المحلية؛ النقطة تمييز بصري فقط.';

  @override
  String get loadingSky => 'جارٍ حساب سماء اليوم…';

  @override
  String get skyToday => 'سماء اليوم';

  @override
  String get localObservation => 'رصد محلي';

  @override
  String observingSite(Object site) {
    return 'موقع الرصد: $site';
  }

  @override
  String get defaultLocationNote =>
      'موقع تقريبي؛ اضبط موقعك من شاشة المواقيت للحصول على أوقات أدق.';

  @override
  String timeZoneDate(Object date, Object zone) {
    return 'المنطقة الزمنية: $zone — التاريخ: $date';
  }

  @override
  String calculatedLocal(Object time) {
    return 'وقت الحساب (المحلي): $time';
  }

  @override
  String sunriseLabel(Object time) {
    return 'شروق الشمس: $time';
  }

  @override
  String sunsetLabel(Object time) {
    return 'غروب الشمس: $time';
  }

  @override
  String get skyNow => 'السماء الآن';

  @override
  String get visibleBodiesTitle => 'الأجرام الظاهرة';

  @override
  String visibleBodies(Object total, Object visible) {
    return '$visible من $total فوق الأفق';
  }

  @override
  String get nightObservation => 'الرصد الليلي';

  @override
  String get worthWatching => 'أجرام تستحق النظر';

  @override
  String get observationGeometry => 'هندسة لحظة الرصد';

  @override
  String get angularConjunctions => 'تقاربات زاوية وقت الرصد';

  @override
  String get noConjunctions => 'لا تقاربات ضمن ٥ درجات في لحظة الرصد هذه.';

  @override
  String get apparentConjunctionNote =>
      'التقارب الزاوي حساب ظاهري، وليس تنبؤًا.';

  @override
  String get verifiedSources => 'مصادر موثّقة';

  @override
  String upcomingEvents(Object days) {
    return 'الأحداث القادمة ($days يومًا)';
  }

  @override
  String get refresh => 'تحديث';

  @override
  String get noVerifiedEvents =>
      'لا توجد أحداث موثّقة في هذه الفترة ضمن البيانات المتاحة.';

  @override
  String alertPrefix(Object message) {
    return 'تنبيه: $message';
  }

  @override
  String get astronomyDisclaimerFull =>
      'هذه معلومات فلكية تعليمية عامة، ولا تُستخدم للاستدلال على الشخصية أو الصحة أو الحظ أو المستقبل.';

  @override
  String get localCalculationSourceFull =>
      'حسابات فلكية محلية موثقة (خوارزميات Meeus وبيانات NASA)';

  @override
  String get monthJanuary => 'يناير';

  @override
  String get monthFebruary => 'فبراير';

  @override
  String get monthMarch => 'مارس';

  @override
  String get monthApril => 'أبريل';

  @override
  String get monthMay => 'مايو';

  @override
  String get monthJune => 'يونيو';

  @override
  String get monthJuly => 'يوليو';

  @override
  String get monthAugust => 'أغسطس';

  @override
  String get monthSeptember => 'سبتمبر';

  @override
  String get monthOctober => 'أكتوبر';

  @override
  String get monthNovember => 'نوفمبر';

  @override
  String get monthDecember => 'ديسمبر';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterMoonPhases => 'أطوار القمر';

  @override
  String get filterSeasons => 'الفصول';

  @override
  String get filterPlanetary => 'الظواهر الكوكبية';

  @override
  String get filterRiseSet => 'الشروق والغروب';

  @override
  String get filterMeteorsEclipses => 'الشهب والكسوف';

  @override
  String yearDayHeader(Object day, Object month) {
    return '$month $day';
  }

  @override
  String get noUpcomingThisMonth => 'لا حدث قادم في هذا الشهر';

  @override
  String inDays(Object days) {
    return 'بعد $days يوم';
  }

  @override
  String inDaysHours(Object days, Object hours) {
    return 'بعد $days يوم و$hours ساعة';
  }

  @override
  String inHours(Object hours) {
    return 'بعد $hours ساعة';
  }

  @override
  String get nowShort => 'الآن';

  @override
  String get pastReminder => 'هذا الحدث ماضٍ؛ لا يمكن جدولة تذكير له.';

  @override
  String reminderScheduled(Object title) {
    return 'تم جدولة تذكير محلي: $title';
  }

  @override
  String get reminderFailed => 'تعذّرت جدولة التذكير على هذا الجهاز.';

  @override
  String get eventDetails => 'تفاصيل الحدث';

  @override
  String eventIllustration(Object category) {
    return 'رسم توضيحي لنوع $category';
  }

  @override
  String get yearEvents => 'أحداث السنة';

  @override
  String get defaultSiteSuffix => ' (افتراضي مُعلَن)';

  @override
  String get previousYear => 'السنة السابقة';

  @override
  String yearLabel(Object year) {
    return 'سنة $year';
  }

  @override
  String get nextYear => 'السنة التالية';

  @override
  String get nextEvent => 'الحدث القادم';

  @override
  String get yearDisclaimer =>
      'الفصول والظواهر وأطوار القمر وشروق/غروب الشمس والقمر محسوبة محليًا؛ الكسوف والشهب من لقطة ناسا المراجعة. التذكيرات محلية ولا تُرسل بياناتك.';

  @override
  String get loadingMonthEvents => 'جارٍ حساب أحداث الشهر…';

  @override
  String get noMonthEvents =>
      'لا توجد أحداث موثّقة في هذا الشهر ضمن البيانات المتاحة.';

  @override
  String eventTimeLocal(Object date, Object time) {
    return '$date — $time (توقيت محلي)';
  }

  @override
  String eventNightSingle(Object date) {
    return 'ليلة $date — لا يوجد وقت محدد في المصدر';
  }

  @override
  String eventNightRange(Object end, Object start) {
    return 'ليلة $start – $end — لا يوجد وقت محدد في المصدر';
  }

  @override
  String eventDateOnly(Object date) {
    return '$date — التاريخ في المصدر، بدون وقت محدد';
  }

  @override
  String get categoryMoonPhase => 'طور القمر';

  @override
  String get categoryMeteorShower => 'زخة شهب';

  @override
  String get categoryEclipse => 'كسوف';

  @override
  String get categoryConjunction => 'تقارب';

  @override
  String get categoryObservation => 'فرصة رصد';

  @override
  String get categorySeason => 'فصل فلكي';

  @override
  String get categoryPlanetPhenomenon => 'ظاهرة كوكبية';

  @override
  String get categoryRiseSet => 'شروق وغروب';

  @override
  String get sourceNasaCatalog => 'كتالوج NASA';

  @override
  String get sourceJplHorizons => 'NASA/JPL Horizons';

  @override
  String get sourceLocalCalculation => 'حساب محلي موثّق';

  @override
  String observationConditions(Object value) {
    return 'شروط الرصد: $value';
  }

  @override
  String geographicVisibility(Object value) {
    return 'الرؤية الجغرافية: $value';
  }

  @override
  String eventSource(Object kind, Object name) {
    return 'المصدر ($kind): $name';
  }

  @override
  String get locationPermissionRequired =>
      'يلزم السماح بالوصول إلى الموقع من إعدادات الجهاز.';

  @override
  String get fallbackLocation => 'يتم استخدام تقدير موقع القاهرة';

  @override
  String get indexCategoryQuran => 'القرآن';

  @override
  String get indexCategoryHadith => 'الحديث';

  @override
  String get indexCategoryAdhkar => 'الأذكار';

  @override
  String get indexCategoryEvent => 'الأحداث';

  @override
  String get indexCategoryAstronomy => 'الفلك';

  @override
  String get indexCategoryScreen => 'الشاشات';

  @override
  String get appUpdatesTitle => 'تحديثات التطبيق';

  @override
  String appUpdatesCurrentVersion(Object version) {
    return 'الإصدار الحالي: $version';
  }

  @override
  String appUpdatesLastCheck(Object time) {
    return 'آخر فحص: $time';
  }

  @override
  String get appUpdatesNeverChecked => 'لم يُجرَ فحص بعد';

  @override
  String get appUpdatesAutoNote =>
      'يُفحص التحديث تلقائيًا عند تعطيل توفير البيانات (مرة كل 12 ساعة).';

  @override
  String get appUpdatesCheckNow => 'التحقق من وجود تحديثات';

  @override
  String get appUpdatesChecking => 'جارٍ التحقق من التحديثات…';

  @override
  String appUpdatesUpToDate(Object version) {
    return 'أنت تستخدم أحدث إصدار ($version).';
  }

  @override
  String get appUpdatesCheckFailed =>
      'تعذّر التحقق من التحديثات. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get appUpdatesAvailableTitle => 'تحديث جديد متاح';

  @override
  String appUpdatesVersionLine(Object version) {
    return 'الإصدار $version';
  }

  @override
  String appUpdatesSizeLabel(Object size) {
    return 'حجم الملف: $size';
  }

  @override
  String get appUpdatesSizeUnknown => 'غير معروف';

  @override
  String get appUpdatesNotesTitle => 'ملخص التحديثات';

  @override
  String get appUpdatesNow => 'تحديث الآن';

  @override
  String get appUpdatesLater => 'لاحقًا';

  @override
  String get appUpdatesRetry => 'إعادة المحاولة';

  @override
  String appUpdatesDownloading(Object percent) {
    return 'جارٍ تحميل التحديث… $percent%';
  }

  @override
  String get appUpdatesDownloadingUnknown => 'جارٍ تحميل التحديث…';

  @override
  String get appUpdatesPreparing => 'جارٍ فك الضغط وتجهيز التحديث…';

  @override
  String get appUpdatesRestarting =>
      'سيُغلق التطبيق لتطبيق التحديث ثم يُعاد تشغيله تلقائيًا.';

  @override
  String get appUpdatesOpenBrowser => 'سيُفتح رابط التحميل المباشر في المتصفح.';

  @override
  String get appUpdatesDownloadFailed =>
      'تعذّر تحميل التحديث أو تجهيزه. حاول مرة أخرى.';

  @override
  String get appUpdatesAndroidInstallNote =>
      'سيُنزَّل ملف التحديث داخل التطبيق ثم يُفتح مثبّت أندرويد. قد يلزم السماح لنور بتثبيت التطبيقات.';

  @override
  String get appUpdatesInstalling => 'جارٍ فتح مثبّت أندرويد…';

  @override
  String get appUpdatesInstallPermissionRequired =>
      'اسمح لنور بتثبيت التطبيقات من إعدادات الجهاز، ثم اضغط «إعادة المحاولة».';
}
