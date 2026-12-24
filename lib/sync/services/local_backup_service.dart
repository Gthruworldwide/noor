import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/db.dart';
import '../../core/models.dart';
import '../../core/prefs.dart';
import '../models/user_backup_payload.dart';

/// خطأ نسخة احتياطية تالفة/غير متوافقة. لا يطبّق أي شيء عند فشل التحقق.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => 'BackupFormatException: $message';
}

/// خطأ: لا توجد نسخة احتياطية محلية.
class BackupNotFoundException implements Exception {
  const BackupNotFoundException();
  @override
  String toString() => 'BackupNotFoundException';
}

/// نسخة احتياطية محلية حقيقية. لا Google Drive ولا سحابة.
class LocalBackupService {
  LocalBackupService({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  final AppDatabase _db;

  static const String backupFileName = 'noor_backup.json';
  static const int kBackupSchemaVersion = 1;

  Future<Directory> _getLocalBackupDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${appDocDir.path}/noor_backup');
    if (!backupDir.existsSync()) await backupDir.create(recursive: true);
    return backupDir;
  }

  Future<File> _backupFile() async {
    final dir = await _getLocalBackupDirectory();
    return File('${dir.path}/$backupFileName');
  }

  /// Export current app state to local backup file. Returns file path.
  Future<String> exportBackup() async {
    final prefs = await AppPrefs.instance;

    final isDarkMode = await AppPrefs.darkMode();
    final quranFontSize = await AppPrefs.quranFontSize();
    final lastLocation = await AppPrefs.lastLocation();
    final lastPosition = await AppPrefs.lastPosition();
    final appLocale = await AppPrefs.appLocale();
    final asrSchool = await AppPrefs.asrSchool();
    final prayerOffsets = await AppPrefs.prayerOffsets();

    // آخر موضع قراءة.
    final lastSurah = lastPosition?.surah ?? prefs.getInt('last_surah') ?? 1;
    final lastAyah = lastPosition?.ayah ?? prefs.getInt('last_ayah') ?? 1;

    // المفضلة.
    final quranFavorites = await _db.favorites('quran');
    final favoriteSurahNumbers = <int>[
      for (final ref in quranFavorites)
        int.tryParse(ref) ?? int.tryParse(ref.split(':').last) ?? 0,
    ].where((n) => n > 0).toList();

    // سجل التنزيل.
    final downloads = await _db.downloads();
    final downloadItems = downloads.map((d) => d.toMap()).toList();

    final payload = UserBackupPayload(
      schemaVersion: kBackupSchemaVersion,
      isDarkMode: isDarkMode,
      selectedFontSize: quranFontSize.toString(),
      selectedCity: lastLocation != null
          ? '${lastLocation.lat},${lastLocation.lng}'
          : '',
      selectedCalculationMethod: 'egyptian',
      appLocale: appLocale,
      reminderTimes: const [],
      remindersEnabled: true,
      lastSurahNumber: lastSurah,
      lastAyahNumber: lastAyah,
      lastReadAt: '',
      favoriteSurahNumbers: favoriteSurahNumbers,
      downloadedSurahs: {
        'items': downloadItems,
        'asrSchool': asrSchool,
        'prayerOffsets': prayerOffsets,
      },
    );

    final file = await _backupFile();
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload.toMap()),
      encoding: utf8,
    );
    return file.path;
  }

  /// Import/restore from local backup file.
  Future<UserBackupPayload> importBackup([String? sourcePath]) async {
    final file = sourcePath != null ? File(sourcePath) : await _backupFile();
    if (!await file.exists()) throw const BackupNotFoundException();
    final raw = await file.readAsString(encoding: utf8);
    final payload = _decodeAndValidate(raw);
    await _apply(payload);
    return payload;
  }

  Future<bool> hasBackup() async {
    final file = await _backupFile();
    return file.existsSync();
  }

  Future<void> deleteBackup() async {
    final file = await _backupFile();
    if (file.existsSync()) await file.delete();
  }

  UserBackupPayload _decodeAndValidate(String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on Object {
      throw const BackupFormatException('JSON غير صالح');
    }
    if (decoded is! Map) {
      throw const BackupFormatException('بنية النسخة الاحتياطية غير صالحة');
    }
    final map = Map<String, dynamic>.from(decoded);

    final schemaVersion =
        (map['schemaVersion'] as num?)?.toInt() ?? kBackupSchemaVersion;
    if (schemaVersion < 1 || schemaVersion > kBackupSchemaVersion) {
      throw BackupFormatException('إصدار النسخة غير متوافق: $schemaVersion');
    }

    if (map['isDarkMode'] != null && map['isDarkMode'] is! bool) {
      throw const BackupFormatException('isDarkMode غير صالح');
    }
    if (map['lastSurahNumber'] != null && map['lastSurahNumber'] is! num) {
      throw const BackupFormatException('lastSurahNumber غير صالح');
    }
    if (map['lastAyahNumber'] != null && map['lastAyahNumber'] is! num) {
      throw const BackupFormatException('lastAyahNumber غير صالح');
    }
    if (map['favoriteSurahNumbers'] != null &&
        map['favoriteSurahNumbers'] is! List) {
      throw const BackupFormatException('favoriteSurahNumbers غير صالح');
    }

    final lastSurah = (map['lastSurahNumber'] as num?)?.toInt() ?? 1;
    final lastAyah = (map['lastAyahNumber'] as num?)?.toInt() ?? 1;
    if (lastSurah < 1 || lastSurah > 114) {
      throw const BackupFormatException('lastSurahNumber خارج النطاق');
    }
    if (lastAyah < 1) {
      throw const BackupFormatException('lastAyahNumber خارج النطاق');
    }

    return UserBackupPayload.fromMap(map);
  }

  Future<void> _apply(UserBackupPayload p) async {
    final prefs = await AppPrefs.instance;

    await AppPrefs.setDarkMode(p.isDarkMode);
    final fontSize = double.tryParse(p.selectedFontSize);
    if (fontSize != null && fontSize > 0) {
      await AppPrefs.setQuranFontSize(fontSize);
    }
    await AppPrefs.setAppLocale(p.appLocale == 'en' ? 'en' : 'ar');
    await AppPrefs.setNotificationEnabled('prayer', p.remindersEnabled);

    if (p.selectedCity.isNotEmpty && p.selectedCity.contains(',')) {
      final parts = p.selectedCity.split(',');
      final lat = double.tryParse(parts[0].trim());
      final lng = double.tryParse(parts[1].trim());
      if (lat != null && lng != null) await AppPrefs.saveLocation(lat, lng);
    }

    final downloaded = p.downloadedSurahs;
    if (downloaded['asrSchool'] is String) {
      await AppPrefs.setAsrSchool(downloaded['asrSchool'] as String);
    }
    if (downloaded['prayerOffsets'] is Map) {
      await AppPrefs.setPrayerOffsets({
        for (final e
            in (downloaded['prayerOffset'] as Map? ??
                    (downloaded['prayerOffsets'] as Map))
                .entries)
          e.key.toString(): (e.value as num).toInt(),
      });
    }

    await AppPrefs.saveLastPosition(p.lastSurahNumber, p.lastAyahNumber);
    await prefs.setInt('last_surah', p.lastSurahNumber);
    await prefs.setInt('last_ayah', p.lastAyahNumber);

    await _db.clearFavorites('quran');
    for (final n in p.favoriteSurahNumbers.where((n) => n > 0)) {
      await _db.toggleFavorite('quran', n.toString());
    }

    await _restoreDownloads(downloaded);
  }

  Future<void> _restoreDownloads(Map<String, dynamic> downloaded) async {
    final items = downloaded['items'];
    if (items is! List) return;
    final list = <DownloadItem>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      try {
        list.add(DownloadItem.fromMap(Map<String, Object?>.from(raw)));
      } on Object {
        // تجاهل العناصر التالفة أثناء الاستعادة
      }
    }
    if (list.isNotEmpty) await _db.saveDownloads(list);
  }
}
