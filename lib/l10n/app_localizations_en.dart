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
  String get ask => 'Ask';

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
      'Android may pause background downloads to save battery. Allow background activity in settings.';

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
  String get hadithSourceBadge => 'Source: Sahih Al-Bukhari — Sunnah.com';

  @override
  String get hadithEnglishBadge =>
      'Certified English translation from Sunnah.com';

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
}
