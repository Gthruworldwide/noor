// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Noor';

  @override
  String get appTagline => 'Your daily companion for prayer, Quran, and Sunnah';

  @override
  String get prayerTimes => 'Prayer Times';

  @override
  String get quran => 'Quran';

  @override
  String get audio => 'Audio';

  @override
  String get hadith => 'Hadith';

  @override
  String get athkar => 'Athkar';

  @override
  String get astronomy => 'Astronomy';

  @override
  String get search => 'Search';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageArabic => 'Arabic';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSubtitle =>
      'Set the app language and text direction (RTL for Arabic, LTR for English)';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String continueReading(Object ayah, Object surah) {
    return 'Continue reading — $surah, verse $ayah';
  }

  @override
  String loadingMushaf(Object percent) {
    return 'Preparing the Mushaf… $percent%';
  }

  @override
  String get loadingSurah => 'Opening the surah…';

  @override
  String get mushafUpdateFailed =>
      'Failed to update the Mushaf text. Surah names are available locally.';

  @override
  String get retry => 'Retry';

  @override
  String get decreaseFont => 'Decrease font';

  @override
  String get increaseFont => 'Increase font';

  @override
  String get sourceNotResponding => 'The source is not responding right now';

  @override
  String get details => 'Details';

  @override
  String get about => 'About';

  @override
  String get sources => 'Sources and licenses';

  @override
  String get astronomyHub =>
      'Sky of the day, birth sky, learning, and notifications — educational information, not prophecy';

  @override
  String get identityCard => 'Noor Identity Card';

  @override
  String get dailyDiscovery => 'Daily Discovery';

  @override
  String get sectionedDiscovery => 'Daily Discovery — four sections';

  @override
  String get asrSchool => 'Asr school';

  @override
  String get asrShafi => 'Shafi — earlier Asr';

  @override
  String get asrHanafi => 'Hanafi — later Asr';

  @override
  String prayerOffset(Object name) {
    return 'Adjust $name by minutes';
  }

  @override
  String get prayerOffsetSuffix => 'minute';

  @override
  String get savePrayerSettings => 'Save prayer settings';

  @override
  String get wifiOnly => 'Wi-Fi only downloads';

  @override
  String get downloads => 'Storage and downloads';

  @override
  String downloadedSurahs(Object count) {
    return 'Audio files: $count surahs';
  }

  @override
  String usedSpace(Object size) {
    return 'Space used: $size MB';
  }

  @override
  String appVersion(Object version) {
    return 'Noor $version — all your data is on your device';
  }

  @override
  String get downloadMushafTitle => 'Download the full Mushaf';

  @override
  String get downloadStart => 'Start';

  @override
  String get downloadCancel => 'Cancel';

  @override
  String get downloadRetry => 'Try again';

  @override
  String get downloadBatterySettings => 'App settings';

  @override
  String get surahRetry => 'Try again';

  @override
  String downloadSequential(Object count) {
    return '$count surahs will be downloaded one by one for offline listening.';
  }

  @override
  String downloadEstimatedSize(Object size) {
    return 'Estimated size: $size';
  }

  @override
  String get downloadKeepOpenIos =>
      'Keep the app open and pin it to the Home Screen';

  @override
  String get downloadAndroidBackground =>
      'Downloading only runs while the app is open; suspending or force-closing the app may stop it.';

  @override
  String get searchHint => 'Search by word, part of a verse, or a hadith…';

  @override
  String get changeTheme => 'Change theme';

  @override
  String get openSettings => 'Settings';

  @override
  String get openAstronomy => 'Astronomy and sky secrets';

  @override
  String get sahihTitle => 'Sahih International Translation';

  @override
  String get sahihBadge =>
      'Source: Certified translation from alquran.cloud (en.sahih)';

  @override
  String get gradeDocumented => 'Documented grade';

  @override
  String get narrator => 'Narrator';

  @override
  String get copy => 'Copy';

  @override
  String get share => 'Share';

  @override
  String get favorite => 'Favorite';

  @override
  String get allSections => 'All';

  @override
  String get globalIndex => 'Global index';

  @override
  String get globalIndexSubtitle =>
      'Search and browse all content and navigation noor://';

  @override
  String get astronomyAndSky => 'Astronomy and sky secrets';

  @override
  String get identityCardTitle => 'Noor Identity Card';

  @override
  String get identityCardSubtitle =>
      'Paths and learning level you choose — no score or personal inference';

  @override
  String get dailyDiscoverySubtitle =>
      'Prayer times, your interests, verified astronomy events, and learning material';

  @override
  String get sectionedDiscoverySubtitle =>
      'Religious, astronomy, historical, scientific — navigation, filters, independent notifications';

  @override
  String get aboutSubtitle => 'Noor logo, identity, and licenses';

  @override
  String get sourcesSubtitle => 'Fonts and feature attribution';

  @override
  String get prayerSettings => 'Prayer time adjustments';

  @override
  String get minutesAdjustNote =>
      'Minutes adjustment (-60 to +60). Leave zero for the default.';

  @override
  String get arabicDigits => 'Arabic-Indic digits in astronomy';

  @override
  String get arabicDigitsSubtitle => 'Default ٠١٢٣ — can show 1234 immediately';

  @override
  String get storageTitle => 'Storage and downloads';

  @override
  String get storageManagement => 'Recitation storage';

  @override
  String get storageManagementSubtitle =>
      'Reader space, unified .mp3 files, delete surahs';

  @override
  String get downloadNote =>
      'Downloading only runs while the app is open on Android and iPhone. No WorkManager or background transfer is used after suspension or force-close.';

  @override
  String get backupTitle => 'Local backup';

  @override
  String get nextPrayer => 'Next prayer';

  @override
  String scheduledAt(Object time) {
    return 'at $time';
  }

  @override
  String get todayTimes => 'Today\'s times';

  @override
  String get notPrayer => 'Not a prayer';

  @override
  String get adhanAlert => 'Adhan alert';

  @override
  String get qiblaDirection => 'Qibla direction';

  @override
  String get compassUnavailable =>
      'Compass is unavailable on this device. You can use the approximate angle below.';

  @override
  String angleFromNorth(Object angle) {
    return 'Angle from north: $angle°';
  }

  @override
  String get loadingPrayer => 'Loading prayer times…';

  @override
  String get locationPermission => 'Location';

  @override
  String get locationFailed => 'Could not determine location.';

  @override
  String get indexTitle => 'Global index';

  @override
  String get searchInIndex => 'Search the index';

  @override
  String get notBuilt => 'The index has not been built yet';

  @override
  String get building => 'Building…';

  @override
  String indexFailed(Object message) {
    return 'Index build failed: $message';
  }

  @override
  String get indexedContent => 'Indexed app content';

  @override
  String get records => 'Records:';

  @override
  String itemCount(Object count) {
    return '$count items';
  }

  @override
  String get noResults => 'No results';

  @override
  String get sectionedTitle => 'Daily Discovery — independent sections';

  @override
  String get sectionReligious => 'Religious';

  @override
  String get sectionAstronomy => 'Astronomy';

  @override
  String get sectionHistorical => 'Historical';

  @override
  String get sectionScientific => 'Scientific';

  @override
  String notifySection(Object name) {
    return 'Notify $name';
  }

  @override
  String get notifySectionSub => 'Independent setting for this section only.';

  @override
  String get exceptionalNote =>
      'Exceptional global events remain visible in the general feed regardless of filters.';

  @override
  String source(Object source) {
    return 'Source: $source';
  }

  @override
  String sourceFetchedAt(Object source, Object time) {
    return 'Source: $source — fetched at: $time';
  }

  @override
  String get confirmTopic => 'Confirm this topic';

  @override
  String get confirmedTopic => 'User confirmed this topic without any rating';

  @override
  String get sectionUnavailable => 'Section unavailable.';

  @override
  String get loadFailed => 'Couldn\'t load discovery on this device.';

  @override
  String get close => 'Close';

  @override
  String get reminder => 'Remind me';

  @override
  String get prayerSettingsSaved => 'Prayer settings saved';

  @override
  String get indexSearchHint => 'Search the index...';

  @override
  String get skyLoadFailed => 'Could not calculate today\'s sky.';

  @override
  String skyDuration(Object hours, Object minutes) {
    return '$hours hours and $minutes minutes';
  }

  @override
  String get skyNoEventToday => 'Does not occur today';

  @override
  String get skyNoEvent => 'Does not occur';

  @override
  String get skyNoAltitude => 'Altitude is not calculated for this location';

  @override
  String get skyNotAboveHorizon => 'Not above the horizon now';

  @override
  String get skyDarkNow => 'Now — the sky is dark';

  @override
  String get skyLowMoonlight => 'Above the horizon now — low illumination';

  @override
  String get skyAboveHorizonNow => 'Now — above the horizon';

  @override
  String moonDiscSemantics(Object illumination, Object name) {
    return 'Moon disc: $name, $illumination% illumination';
  }

  @override
  String get moonTodayPhase => 'Moon — today\'s phase';

  @override
  String moonLabel(Object name) {
    return 'Moon: $name';
  }

  @override
  String moonAge(Object age) {
    return 'Approximate age: $age days';
  }

  @override
  String moonIllumination(Object value) {
    return 'Illumination: $value%';
  }

  @override
  String get phaseAngle => 'Phase angle';

  @override
  String get elongation => 'Elongation';

  @override
  String get elongationNote =>
      'Elongation is an astronomical geometry description only, not a prediction.';

  @override
  String get timesEyebrow => 'Times of the day';

  @override
  String get sunMoonPath => 'Sun and Moon path';

  @override
  String get localTimesNote => 'All times are local to the observing site';

  @override
  String get dayArcSemantics =>
      'A daily arc showing sunrise, solar noon, and sunset, with moonrise and moonset when present';

  @override
  String get sunrise => 'Sunrise';

  @override
  String get solarNoon => 'Solar noon';

  @override
  String get sunset => 'Sunset';

  @override
  String get moonrise => 'Moonrise';

  @override
  String get moonset => 'Moonset';

  @override
  String dayLength(Object duration) {
    return 'Day length: $duration';
  }

  @override
  String get polarDay => 'Polar day: no sunrise or sunset today.';

  @override
  String get polarNight => 'Polar night: no sunrise or sunset today.';

  @override
  String get magnitudeUnavailable =>
      'Magnitude is not available from local data';

  @override
  String moonProximity(Object degrees) {
    return 'Near Moon · $degrees°';
  }

  @override
  String bestViewing(Object time) {
    return 'Best viewing time: $time';
  }

  @override
  String altitudeAzimuth(Object altitude, Object azimuth) {
    return 'Altitude: $altitude° — azimuth: $azimuth°';
  }

  @override
  String get magnitudeNote =>
      'Magnitude: unavailable in local data; the marker is a visual guide only.';

  @override
  String get loadingSky => 'Calculating today\'s sky…';

  @override
  String get skyToday => 'Today\'s sky';

  @override
  String get localObservation => 'Local observation';

  @override
  String observingSite(Object site) {
    return 'Observing site: $site';
  }

  @override
  String get defaultLocationNote =>
      'Approximate location; set your location in Prayer Times for more accurate times.';

  @override
  String timeZoneDate(Object date, Object zone) {
    return 'Time zone: $zone — date: $date';
  }

  @override
  String calculatedLocal(Object time) {
    return 'Calculated at (local): $time';
  }

  @override
  String sunriseLabel(Object time) {
    return 'Sunrise: $time';
  }

  @override
  String sunsetLabel(Object time) {
    return 'Sunset: $time';
  }

  @override
  String get skyNow => 'Sky now';

  @override
  String get visibleBodiesTitle => 'Visible bodies';

  @override
  String visibleBodies(Object total, Object visible) {
    return '$visible of $total above the horizon';
  }

  @override
  String get nightObservation => 'Night observation';

  @override
  String get worthWatching => 'Bodies worth watching';

  @override
  String get observationGeometry => 'Observation geometry';

  @override
  String get angularConjunctions => 'Angular conjunctions at observing time';

  @override
  String get noConjunctions =>
      'No conjunctions within 5 degrees at this observing time.';

  @override
  String get apparentConjunctionNote =>
      'Angular conjunctions are apparent geometry, not predictions.';

  @override
  String get verifiedSources => 'Verified sources';

  @override
  String upcomingEvents(Object days) {
    return 'Upcoming events ($days days)';
  }

  @override
  String get refresh => 'Refresh';

  @override
  String get noVerifiedEvents =>
      'No verified events are available in this period in the local data.';

  @override
  String alertPrefix(Object message) {
    return 'Note: $message';
  }

  @override
  String get astronomyDisclaimerFull =>
      'This is general educational astronomy information; it must not be used to infer personality, health, luck, or the future.';

  @override
  String get localCalculationSourceFull =>
      'Verified local astronomy calculations (Meeus algorithms and NASA data)';

  @override
  String get monthJanuary => 'January';

  @override
  String get monthFebruary => 'February';

  @override
  String get monthMarch => 'March';

  @override
  String get monthApril => 'April';

  @override
  String get monthMay => 'May';

  @override
  String get monthJune => 'June';

  @override
  String get monthJuly => 'July';

  @override
  String get monthAugust => 'August';

  @override
  String get monthSeptember => 'September';

  @override
  String get monthOctober => 'October';

  @override
  String get monthNovember => 'November';

  @override
  String get monthDecember => 'December';

  @override
  String get filterAll => 'All';

  @override
  String get filterMoonPhases => 'Moon phases';

  @override
  String get filterSeasons => 'Seasons';

  @override
  String get filterPlanetary => 'Planetary phenomena';

  @override
  String get filterRiseSet => 'Rise and set';

  @override
  String get filterMeteorsEclipses => 'Meteors and eclipses';

  @override
  String yearDayHeader(Object day, Object month) {
    return '$month $day';
  }

  @override
  String get noUpcomingThisMonth => 'No upcoming event this month';

  @override
  String inDays(Object days) {
    return 'in $days days';
  }

  @override
  String inDaysHours(Object days, Object hours) {
    return 'in $days days and $hours hours';
  }

  @override
  String inHours(Object hours) {
    return 'in $hours hours';
  }

  @override
  String get nowShort => 'Now';

  @override
  String get pastReminder =>
      'This event has passed; a reminder cannot be scheduled.';

  @override
  String reminderScheduled(Object title) {
    return 'Local reminder scheduled: $title';
  }

  @override
  String get reminderFailed => 'Could not schedule a reminder on this device.';

  @override
  String get eventDetails => 'Event details';

  @override
  String eventIllustration(Object category) {
    return 'Illustration of $category';
  }

  @override
  String get yearEvents => 'Year events';

  @override
  String get defaultSiteSuffix => ' (declared default)';

  @override
  String get previousYear => 'Previous year';

  @override
  String yearLabel(Object year) {
    return 'Year $year';
  }

  @override
  String get nextYear => 'Next year';

  @override
  String get nextEvent => 'Next event';

  @override
  String get yearDisclaimer =>
      'Seasons, planetary phenomena, moon phases, and sun/moon rise and set are calculated locally; eclipses and meteor showers come from the reviewed NASA snapshot. Reminders stay on your device and send no data.';

  @override
  String get loadingMonthEvents => 'Calculating monthly events…';

  @override
  String get noMonthEvents =>
      'No verified events are available in this month in the local data.';

  @override
  String eventTimeLocal(Object date, Object time) {
    return '$date — $time (local time)';
  }

  @override
  String eventNightSingle(Object date) {
    return 'Night of $date — no exact time in the source';
  }

  @override
  String eventNightRange(Object end, Object start) {
    return 'Night of $start – $end — no exact time in the source';
  }

  @override
  String eventDateOnly(Object date) {
    return '$date — source gives a date only, no exact time';
  }

  @override
  String get categoryMoonPhase => 'Moon phase';

  @override
  String get categoryMeteorShower => 'Meteor shower';

  @override
  String get categoryEclipse => 'Eclipse';

  @override
  String get categoryConjunction => 'Conjunction';

  @override
  String get categoryObservation => 'Observation opportunity';

  @override
  String get categorySeason => 'Astronomical season';

  @override
  String get categoryPlanetPhenomenon => 'Planetary phenomenon';

  @override
  String get categoryRiseSet => 'Rise and set';

  @override
  String get sourceNasaCatalog => 'NASA catalog';

  @override
  String get sourceJplHorizons => 'NASA/JPL Horizons';

  @override
  String get sourceLocalCalculation => 'Verified local calculation';

  @override
  String observationConditions(Object value) {
    return 'Observation conditions: $value';
  }

  @override
  String geographicVisibility(Object value) {
    return 'Geographic visibility: $value';
  }

  @override
  String eventSource(Object kind, Object name) {
    return 'Source ($kind): $name';
  }

  @override
  String get locationPermissionRequired =>
      'Location access must be enabled in device settings.';

  @override
  String get fallbackLocation => 'Using Cairo estimate';

  @override
  String get indexCategoryQuran => 'Quran';

  @override
  String get indexCategoryHadith => 'Hadith';

  @override
  String get indexCategoryAdhkar => 'Adhkar';

  @override
  String get indexCategoryEvent => 'Events';

  @override
  String get indexCategoryAstronomy => 'Astronomy';

  @override
  String get indexCategoryScreen => 'Screens';

  @override
  String get appUpdatesTitle => 'App updates';

  @override
  String appUpdatesCurrentVersion(Object version) {
    return 'Current version: $version';
  }

  @override
  String appUpdatesLastCheck(Object time) {
    return 'Last checked: $time';
  }

  @override
  String get appUpdatesNeverChecked => 'Not checked yet';

  @override
  String get appUpdatesAutoNote =>
      'Updates are checked automatically when Data Saver is off (once every 12 hours).';

  @override
  String get appUpdatesCheckNow => 'Check for updates';

  @override
  String get appUpdatesChecking => 'Checking for updates…';

  @override
  String appUpdatesUpToDate(Object version) {
    return 'You are on the latest version ($version).';
  }

  @override
  String get appUpdatesCheckFailed =>
      'Could not check for updates. Check your connection and try again.';

  @override
  String get appUpdatesAvailableTitle => 'Update available';

  @override
  String appUpdatesVersionLine(Object version) {
    return 'Version $version';
  }

  @override
  String appUpdatesSizeLabel(Object size) {
    return 'File size: $size';
  }

  @override
  String get appUpdatesSizeUnknown => 'Unknown';

  @override
  String get appUpdatesNotesTitle => 'Release notes';

  @override
  String get appUpdatesNow => 'Update now';

  @override
  String get appUpdatesLater => 'Later';

  @override
  String get appUpdatesRetry => 'Retry';

  @override
  String appUpdatesDownloading(Object percent) {
    return 'Downloading update… $percent%';
  }

  @override
  String get appUpdatesDownloadingUnknown => 'Downloading update…';

  @override
  String get appUpdatesPreparing => 'Extracting and preparing the update…';

  @override
  String get appUpdatesRestarting =>
      'The app will close to apply the update and restart automatically.';

  @override
  String get appUpdatesOpenBrowser =>
      'The direct download link will open in your browser.';

  @override
  String get appUpdatesDownloadFailed =>
      'Could not download or prepare the update. Try again.';

  @override
  String get appUpdatesAndroidInstallNote =>
      'The update will be downloaded in the app and then the Android installer will open. You may need to allow Noor to install apps.';

  @override
  String get appUpdatesInstalling => 'Opening the Android installer…';

  @override
  String get appUpdatesInstallPermissionRequired =>
      'Allow Noor to install apps in device settings, then tap Retry.';
}
