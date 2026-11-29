import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:noor/core/db.dart';
import 'package:noor/core/prefs.dart';
import 'package:noor/discovery/models/daily_digest_settings.dart';
import 'package:noor/identity/models/identity_models.dart';
import 'package:noor/identity/repositories/identity_repository.dart';
import 'package:noor/sync/models/user_backup_payload.dart';
import 'package:noor/sync/services/local_backup_service.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);
  final Directory root;
  @override
  Future<String?> getApplicationDocumentsPath() async => root.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late AppDatabase db;
  late IdentityRepository identityRepo;
  late LocalBackupService service;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('noor_backup_test');
    PathProviderPlatform.instance = _FakePathProvider(temp);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = AppDatabase.instance;
    await db.db;
    identityRepo = IdentityRepository();
    service = LocalBackupService(identityRepository: identityRepo, db: db);
  });

  tearDown(() async {
    await db.close();
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('schemaVersion included and validated', () async {
    final path = await service.exportBackup();
    final raw = await File(path).readAsString();
    expect(raw, contains('"schemaVersion"'));
    // إصدار مستقبلي يُرفض.
    final bad = raw.replaceFirst('"schemaVersion": 1', '"schemaVersion": 999');
    final badFile = File('${temp.path}/bad.json')..writeAsStringSync(bad);
    expect(
      () => service.importBackup(badFile.path),
      throwsA(isA<BackupFormatException>()),
    );
    // JSON تالف يُرفض قبل تطبيق أي شيء.
    final corrupt = File('${temp.path}/corrupt.json')
      ..writeAsStringSync('{not json');
    expect(
      () => service.importBackup(corrupt.path),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('complete backup export + restore round-trip', () async {
    // إعداد حالة فعلية.
    await AppPrefs.setDarkMode(true);
    await AppPrefs.setQuranFontSize(30);
    await AppPrefs.setAppLocale('en');
    await AppPrefs.saveLastPosition(2, 5);
    await AppPrefs.setAsrSchool('hanafi');
    await AppPrefs.setPrayerOffsets({'fajr': 3});
    await identityRepo.save(
      const NoorIdentity(
        notification: NotificationSettings(prayer: true),
        digest: DailyDigestSettings(
          religious: false,
          hour: 7,
          minute: 0,
          deliveryMode: DailyDigestDeliveryMode.combined,
        ),
      ),
    );
    await db.toggleFavorite('quran', '1');

    final path = await service.exportBackup();
    expect(File(path).existsSync(), true);
    final exported = await File(path).readAsString();
    expect(exported, contains('"schemaVersion": 1'));
    expect(exported, contains('"appLocale": "en"'));
    expect(exported, contains('"digest"'));

    // تغيير الحالة.
    await AppPrefs.setDarkMode(false);
    await AppPrefs.setQuranFontSize(26);
    await AppPrefs.setAppLocale('ar');
    await AppPrefs.saveLastPosition(1, 1);
    await AppPrefs.setAsrSchool('shafi');
    await AppPrefs.setPrayerOffsets({});
    await identityRepo.save(const NoorIdentity());
    await db.clearFavorites('quran');

    // استعادة.
    final restored = await service.importBackup(path);
    expect(restored.schemaVersion, kBackupSchemaVersion);
    expect(restored.isDarkMode, true);
    expect(restored.lastSurahNumber, 2);
    expect(restored.lastAyahNumber, 5);
    expect(restored.appLocale, 'en');
    expect(restored.favoriteSurahNumbers, contains(1));

    expect(await AppPrefs.darkMode(), true);
    expect(await AppPrefs.quranFontSize(), 30);
    expect(await AppPrefs.appLocale(), 'en');
    final pos = await AppPrefs.lastPosition();
    expect(pos?.surah, 2);
    expect(pos?.ayah, 5);
    expect(await AppPrefs.asrSchool(), 'hanafi');
    expect(await AppPrefs.prayerOffsets(), {'fajr': 3});

    final identity = await identityRepo.load();
    expect(identity.notification.prayer, true);
    expect(identity.digest.religious, false);
    expect(identity.digest.deliveryMode, DailyDigestDeliveryMode.combined);
    expect(identity.digest.hour, 7);
    expect(identity.digest.minute, 0);
    expect(await db.favorites('quran'), contains('1'));
  });
}
