import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants.dart';
import '../../core/db.dart';
import '../../core/models.dart';
import '../../core/prefs.dart';
import '../../storage/services/recitation_storage_manager.dart';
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

/// خطة استعادة تم التحقق منها بالكامل قبل أي تعديل على التفضيلات أو SQLite.
final class _RestorePlan {
  const _RestorePlan({
    required this.payload,
    required this.fontSize,
    required this.location,
    required this.asrSchool,
    required this.prayerOffsets,
    required this.downloads,
  });

  final UserBackupPayload payload;
  final double? fontSize;
  final ({double lat, double lng})? location;
  final String? asrSchool;
  final Map<String, int>? prayerOffsets;
  final List<DownloadItem>? downloads;
}

/// لقطة كاملة لتفضيلات SharedPreferences للرجوع إليها عند أي فشل.
final class _PrefsSnapshot {
  const _PrefsSnapshot(this.values);

  final Map<String, Object?> values;

  factory _PrefsSnapshot.capture(SharedPreferences prefs) {
    return _PrefsSnapshot({
      for (final key in prefs.getKeys()) key: prefs.get(key),
    });
  }

  Future<void> restore(SharedPreferences prefs) async {
    await prefs.clear();
    for (final entry in values.entries) {
      final value = entry.value;
      if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is List) {
        await prefs.setStringList(
          entry.key,
          value.whereType<String>().toList(growable: false),
        );
      }
    }
  }
}

/// نسخة احتياطية محلية حقيقية. لا Google Drive ولا سحابة.
///
/// النسخة تحفظ التفضيلات وآخر موضع قراءة والمفضلة وسجل التنزيلات فقط؛
/// **ملفات الصوت MP3 نفسها لا تُضمَّن داخل JSON**. عند الاستعادة لا يُدرج
/// سجل تنزيل مكتمل إلا إذا وُجد الملف الصوتي الفعلي على القرص.
class LocalBackupService {
  LocalBackupService({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  final AppDatabase _db;

  static const String backupFileName = 'noor_backup.json';
  static const int kBackupSchemaVersion = 1;

  static const List<String> _requiredTopLevelKeys = <String>[
    'schemaVersion',
    'isDarkMode',
    'selectedFontSize',
    'selectedCity',
    'selectedCalculationMethod',
    'appLocale',
    'reminderTimes',
    'remindersEnabled',
    'lastSurahNumber',
    'lastAyahNumber',
    'lastReadAt',
    'favoriteSurahNumbers',
    'downloadedSurahs',
  ];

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

    // سجل التنزيل. الملفات الصوتية نفسها لا تُضمَّن في JSON.
    final downloads = await _db.downloads();
    final downloadItems = downloads.map((d) => d.toMap()).toList();

    final payload = UserBackupPayload(
      schemaVersion: kBackupSchemaVersion,
      audioFilesIncluded: false,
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
        'audioFilesIncluded': false,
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
    final plan = _decodeAndValidate(raw);
    await _apply(plan);
    return plan.payload;
  }

  Future<bool> hasBackup() async {
    final file = await _backupFile();
    return file.existsSync();
  }

  Future<void> deleteBackup() async {
    final file = await _backupFile();
    if (file.existsSync()) await file.delete();
  }

  _RestorePlan _decodeAndValidate(String raw) {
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

    for (final key in _requiredTopLevelKeys) {
      if (!map.containsKey(key)) {
        throw BackupFormatException(
          'النسخة الاحتياطية ناقصة: الحقل $key مفقود',
        );
      }
    }

    final schemaVersion = _requireInt(
      map,
      'schemaVersion',
      min: 1,
      max: kBackupSchemaVersion,
    );
    final isDarkMode = _requireBool(map, 'isDarkMode');
    final remindersEnabled = _requireBool(map, 'remindersEnabled');
    final appLocale = _requireString(map, 'appLocale', allowEmpty: false);
    if (appLocale != 'ar' && appLocale != 'en') {
      throw const BackupFormatException('appLocale غير صالح');
    }

    final selectedFontSize = _requireString(
      map,
      'selectedFontSize',
      allowEmpty: false,
    );
    final parsedFontSize = double.tryParse(selectedFontSize.trim());
    double? fontSize;
    if (parsedFontSize != null) {
      if (!parsedFontSize.isFinite ||
          parsedFontSize <= 0 ||
          parsedFontSize > 200) {
        throw const BackupFormatException('selectedFontSize خارج النطاق');
      }
      fontSize = parsedFontSize;
    } else if (!const {
      'small',
      'medium',
      'large',
    }.contains(selectedFontSize.trim())) {
      throw const BackupFormatException('selectedFontSize غير صالح');
    }

    final selectedCity = _requireString(map, 'selectedCity');
    ({double lat, double lng})? location;
    if (selectedCity.trim().isNotEmpty) {
      final parts = selectedCity.split(',');
      if (parts.length != 2) {
        throw const BackupFormatException('selectedCity غير صالح');
      }
      final lat = double.tryParse(parts[0].trim());
      final lng = double.tryParse(parts[1].trim());
      if (lat == null ||
          lng == null ||
          !lat.isFinite ||
          !lng.isFinite ||
          lat < -90 ||
          lat > 90 ||
          lng < -180 ||
          lng > 180) {
        throw const BackupFormatException('إحداثيات الموقع خارج النطاق');
      }
      location = (lat: lat, lng: lng);
    }

    final selectedCalculationMethod = _requireString(
      map,
      'selectedCalculationMethod',
      allowEmpty: false,
    );

    final rawReminderTimes = map['reminderTimes'];
    if (rawReminderTimes is! List) {
      throw const BackupFormatException('reminderTimes غير صالح');
    }
    final reminderTimes = <String>[];
    for (final raw in rawReminderTimes) {
      if (raw is! String) {
        throw const BackupFormatException('reminderTimes غير صالح');
      }
      reminderTimes.add(raw);
    }

    final lastSurahNumber = _requireInt(
      map,
      'lastSurahNumber',
      min: 1,
      max: 114,
    );
    final lastAyahNumber = _requireInt(map, 'lastAyahNumber', min: 1, max: 286);
    final lastReadAt = _requireString(map, 'lastReadAt');

    final rawFavorites = map['favoriteSurahNumbers'];
    if (rawFavorites is! List) {
      throw const BackupFormatException('favoriteSurahNumbers غير صالح');
    }
    final favoriteSurahNumbers = <int>[];
    final seenFavorites = <int>{};
    for (final raw in rawFavorites) {
      final number = _parseIntegerValue(
        raw,
        'favoriteSurahNumbers',
        min: 1,
        max: 114,
      );
      if (seenFavorites.add(number)) favoriteSurahNumbers.add(number);
    }

    final rawDownloaded = map['downloadedSurahs'];
    if (rawDownloaded is! Map) {
      throw const BackupFormatException('downloadedSurahs غير صالح');
    }
    final downloaded = Map<String, dynamic>.from(rawDownloaded);

    String? asrSchool;
    if (downloaded.containsKey('asrSchool')) {
      final raw = downloaded['asrSchool'];
      if (raw is! String || (raw != 'shafi' && raw != 'hanafi')) {
        throw const BackupFormatException('asrSchool غير صالح');
      }
      asrSchool = raw;
    }

    Map<String, int>? prayerOffsets;
    if (downloaded.containsKey('prayerOffsets')) {
      prayerOffsets = _parsePrayerOffsets(
        downloaded['prayerOffsets'],
        'prayerOffsets',
      );
    } else if (downloaded.containsKey('prayerOffset')) {
      // توافق خلفي مع النسخ القديمة التي استخدمت المفتاح المفرد.
      prayerOffsets = _parsePrayerOffsets(
        downloaded['prayerOffset'],
        'prayerOffset',
      );
    }

    List<DownloadItem>? downloads;
    if (downloaded.containsKey('items')) {
      final rawItems = downloaded['items'];
      if (rawItems is! List) {
        throw const BackupFormatException('downloadedSurahs.items غير صالح');
      }
      final parsed = <DownloadItem>[];
      final ids = <String>{};
      final uniqueRows = <String>{};
      for (var i = 0; i < rawItems.length; i++) {
        final raw = rawItems[i];
        if (raw is! Map) {
          throw BackupFormatException('عنصر تنزيل رقم $i غير صالح');
        }
        final item = _parseDownloadItem(Map<String, dynamic>.from(raw), i);
        if (!ids.add(item.id)) {
          throw BackupFormatException('معرّف تنزيل مكرر: ${item.id}');
        }
        final uniqueRow =
            '${item.reciterKey}\u0000${item.moshafId}\u0000${item.surahNumber}';
        if (!uniqueRows.add(uniqueRow)) {
          throw const BackupFormatException('سجل تنزيل مكرر');
        }
        parsed.add(item);
      }
      downloads = parsed;
    }

    var audioFilesIncluded = false;
    if (map.containsKey('audioFilesIncluded')) {
      final raw = map['audioFilesIncluded'];
      if (raw is! bool) {
        throw const BackupFormatException('audioFilesIncluded غير صالح');
      }
      audioFilesIncluded = raw;
    }

    final normalizedDownloaded = <String, dynamic>{'audioFilesIncluded': false};
    if (downloads != null) {
      normalizedDownloaded['items'] = [
        for (final item in downloads) item.toMap(),
      ];
    }
    if (asrSchool != null) normalizedDownloaded['asrSchool'] = asrSchool;
    if (prayerOffsets != null) {
      normalizedDownloaded['prayerOffsets'] = prayerOffsets;
    }

    final payload = UserBackupPayload(
      schemaVersion: schemaVersion,
      audioFilesIncluded: audioFilesIncluded,
      isDarkMode: isDarkMode,
      selectedFontSize: selectedFontSize,
      selectedCity: selectedCity,
      selectedCalculationMethod: selectedCalculationMethod,
      appLocale: appLocale,
      reminderTimes: reminderTimes,
      remindersEnabled: remindersEnabled,
      lastSurahNumber: lastSurahNumber,
      lastAyahNumber: lastAyahNumber,
      lastReadAt: lastReadAt,
      favoriteSurahNumbers: favoriteSurahNumbers,
      downloadedSurahs: normalizedDownloaded,
    );

    return _RestorePlan(
      payload: payload,
      fontSize: fontSize,
      location: location,
      asrSchool: asrSchool,
      prayerOffsets: prayerOffsets,
      downloads: downloads,
    );
  }

  int _requireInt(Map<String, dynamic> map, String key, {int? min, int? max}) =>
      _parseIntegerValue(map[key], key, min: min, max: max);

  int _parseIntegerValue(Object? value, String field, {int? min, int? max}) {
    if (value is! num || !value.isFinite) {
      throw BackupFormatException('$field غير صالح');
    }
    if (value is double && value != value.truncateToDouble()) {
      throw BackupFormatException('$field يجب أن يكون عددًا صحيحًا');
    }
    final result = value.toInt();
    if (min != null && result < min) {
      throw BackupFormatException('$field خارج النطاق');
    }
    if (max != null && result > max) {
      throw BackupFormatException('$field خارج النطاق');
    }
    return result;
  }

  bool _requireBool(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! bool) throw BackupFormatException('$key غير صالح');
    return value;
  }

  String _requireString(
    Map<String, dynamic> map,
    String key, {
    bool allowEmpty = true,
  }) {
    final value = map[key];
    if (value is! String) throw BackupFormatException('$key غير صالح');
    if (!allowEmpty && value.trim().isEmpty) {
      throw BackupFormatException('$key غير صالح');
    }
    return value;
  }

  String? _optionalString(Map<String, dynamic> map, String key) {
    if (!map.containsKey(key) || map[key] == null) return null;
    final value = map[key];
    if (value is! String) throw BackupFormatException('$key غير صالح');
    return value;
  }

  Map<String, int> _parsePrayerOffsets(Object? raw, String field) {
    if (raw is! Map) throw BackupFormatException('$field غير صالح');
    final offsets = <String, int>{};
    for (final entry in raw.entries) {
      final key = entry.key;
      if (key is! String || !kPrayerOrder.contains(key)) {
        throw BackupFormatException('$field يحتوي مفتاح صلاة غير معروف');
      }
      final minutes = _parseIntegerValue(
        entry.value,
        '$field.$key',
        min: -60,
        max: 60,
      );
      offsets[key] = minutes;
    }
    return offsets;
  }

  DownloadItem _parseDownloadItem(Map<String, dynamic> raw, int index) {
    final id = raw['id'];
    if (id is! String || id.trim().isEmpty) {
      throw BackupFormatException('معرّف تنزيل رقم $index غير صالح');
    }
    final reciterKey = raw['reciter_key'];
    if (reciterKey is! String || reciterKey.trim().isEmpty) {
      throw BackupFormatException('reciter_key غير صالح في العنصر $index');
    }
    final moshafId = _requireInt(raw, 'moshaf_id', min: 0);
    final surahNumber = _requireInt(raw, 'surah_number', min: 1, max: 114);
    final reciterName = _optionalString(raw, 'reciter_name') ?? '';
    final url = _optionalString(raw, 'url') ?? '';
    final localPath = _optionalString(raw, 'local_path') ?? '';
    final bytes = raw.containsKey('bytes')
        ? _requireInt(raw, 'bytes', min: 0)
        : 0;
    var progress = 0.0;
    if (raw.containsKey('progress')) {
      final value = raw['progress'];
      if (value is! num || !value.isFinite || value < 0 || value > 1) {
        throw BackupFormatException('progress غير صالح في العنصر $index');
      }
      progress = value.toDouble();
    }
    var status = DownloadStatus.queued;
    if (raw.containsKey('status')) {
      final value = raw['status'];
      if (value is! String) {
        throw BackupFormatException('status غير صالح في العنصر $index');
      }
      final matches = DownloadStatus.values.where((s) => s.name == value);
      if (matches.isEmpty) {
        throw BackupFormatException('status غير صالح في العنصر $index');
      }
      status = matches.first;
    }
    String? error;
    if (raw.containsKey('error') && raw['error'] != null) {
      final value = raw['error'];
      if (value is! String) {
        throw BackupFormatException('error غير صالح في العنصر $index');
      }
      error = value;
    }
    return DownloadItem(
      id: id,
      reciterKey: reciterKey,
      moshafId: moshafId,
      reciterName: reciterName,
      surahNumber: surahNumber,
      url: url,
      localPath: localPath,
      bytes: bytes,
      progress: progress,
      status: status,
      error: error,
    );
  }

  Future<void> _apply(_RestorePlan plan) async {
    final prefs = await AppPrefs.instance;
    final snapshot = _PrefsSnapshot.capture(prefs);
    try {
      final validDownloads = plan.downloads == null
          ? null
          : await _filterExistingDownloads(plan.downloads!);

      await AppPrefs.setDarkMode(plan.payload.isDarkMode);
      if (plan.fontSize != null) {
        await AppPrefs.setQuranFontSize(plan.fontSize!);
      }
      await AppPrefs.setAppLocale(plan.payload.appLocale);
      await AppPrefs.setNotificationEnabled(
        'prayer',
        plan.payload.remindersEnabled,
      );
      final location = plan.location;
      if (location != null) {
        await AppPrefs.saveLocation(location.lat, location.lng);
      }
      if (plan.asrSchool != null) {
        await AppPrefs.setAsrSchool(plan.asrSchool!);
      }
      if (plan.prayerOffsets != null) {
        await AppPrefs.setPrayerOffsets(plan.prayerOffsets!);
      }
      await AppPrefs.saveLastPosition(
        plan.payload.lastSurahNumber,
        plan.payload.lastAyahNumber,
      );

      await _db.restoreUserData(
        favoriteSurahs: [
          for (final n in plan.payload.favoriteSurahNumbers) '$n',
        ],
        downloads: validDownloads,
      );
    } on Object {
      try {
        await snapshot.restore(prefs);
      } catch (_) {}
      rethrow;
    }
  }

  Future<List<DownloadItem>> _filterExistingDownloads(
    List<DownloadItem> items,
  ) async {
    final restored = <DownloadItem>[];
    for (final item in items) {
      final file = await _resolveExistingAudioFile(item);
      if (file == null) continue;
      var length = 0;
      try {
        length = await file.length();
      } catch (_) {}
      restored.add(
        item
          ..localPath = file.path
          ..bytes = length > 0 ? length : item.bytes
          ..progress = 1
          ..status = DownloadStatus.done
          ..error = null,
      );
    }
    return restored;
  }

  Future<File?> _resolveExistingAudioFile(DownloadItem item) async {
    final saved = item.localPath.trim();
    if (saved.isNotEmpty) {
      final file = File(saved);
      try {
        if (await file.exists()) return file;
      } catch (_) {}
    }
    try {
      final dir = await RecitationStorageManager.reciterDirectory(
        item.reciterKey,
      );
      final canonical = File(
        '${dir.path}${Platform.pathSeparator}'
        '${RecitationStorageManager.surahFileName(item.surahNumber)}',
      );
      if (await canonical.exists()) return canonical;
    } catch (_) {}
    return null;
  }
}
