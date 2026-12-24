import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:noor/core/db.dart';
import 'package:noor/core/models.dart';
import 'package:noor/core/prefs.dart';
import 'package:noor/sync/models/user_backup_payload.dart';
import 'package:noor/sync/services/local_backup_service.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);

  final Directory root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root.path;
}

Map<String, dynamic> _validBackupMap() => UserBackupPayload(
  isDarkMode: true,
  selectedFontSize: '28.0',
  selectedCity: '30.0444,31.2357',
  appLocale: 'en',
  lastSurahNumber: 2,
  lastAyahNumber: 255,
  favoriteSurahNumbers: const [2, 18],
  downloadedSurahs: {
    'items': <Map<String, dynamic>>[],
    'asrSchool': 'hanafi',
    'prayerOffsets': {'fajr': 5, 'maghrib': -3},
  },
).toMap();

Map<String, dynamic> _mutatedBackup(
  void Function(Map<String, dynamic> map) mutate,
) {
  final map = jsonDecode(jsonEncode(_validBackupMap())) as Map<String, dynamic>;
  mutate(map);
  return map;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late AppDatabase db;
  late LocalBackupService service;

  setUpAll(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('noor_backup_test_');
    PathProviderPlatform.instance = _FakePathProvider(temp);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = AppDatabase.instance;
    await db.db;
    final prefs = await AppPrefs.instance;
    await prefs.clear();
    service = LocalBackupService(db: db);
  });

  tearDown(() async {
    await db.close();
    for (var attempt = 0; attempt < 20 && temp.existsSync(); attempt++) {
      try {
        temp.deleteSync(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    }
  });

  Future<String> writeBackup(String name, Object content) async {
    final file = File('${temp.path}${Platform.pathSeparator}$name');
    await file.writeAsString(
      content is String ? content : jsonEncode(content),
      encoding: utf8,
    );
    return file.path;
  }

  group('LocalBackupService', () {
    test(
      'round-trips settings, favorites, reading position and prayerOffsets',
      () async {
        await AppPrefs.setDarkMode(true);
        await AppPrefs.setQuranFontSize(32.5);
        await AppPrefs.saveLocation(30.0444, 31.2357);
        await AppPrefs.setAppLocale('en');
        await AppPrefs.setAsrSchool('hanafi');
        await AppPrefs.setPrayerOffsets({'fajr': 5, 'dhuhr': -3, 'isha': 10});
        await AppPrefs.saveLastPosition(2, 255);
        await db.toggleFavorite('quran', '2');
        await db.toggleFavorite('quran', '18');

        final path = await service.exportBackup();
        final exported = jsonDecode(
          File(path).readAsStringSync(encoding: utf8),
        ) as Map<String, dynamic>;
        expect(exported['audioFilesIncluded'], isFalse);
        final exportedDownloads =
            exported['downloadedSurahs'] as Map<String, dynamic>;
        expect(exportedDownloads['audioFilesIncluded'], isFalse);
        expect(exportedDownloads['prayerOffsets'], {
          'fajr': 5,
          'dhuhr': -3,
          'isha': 10,
        });
        expect(exportedDownloads.containsKey('prayerOffset'), isFalse);

        // غيّر الحالة الحالية بالكامل ثم استعد النسخة.
        await AppPrefs.setDarkMode(false);
        await AppPrefs.setQuranFontSize(20);
        await AppPrefs.saveLocation(10.0, 20.0);
        await AppPrefs.setAppLocale('ar');
        await AppPrefs.setAsrSchool('shafi');
        await AppPrefs.setPrayerOffsets({'maghrib': 2});
        await AppPrefs.saveLastPosition(1, 1);
        await db.clearFavorites('quran');
        await db.toggleFavorite('quran', '1');

        final restored = await service.importBackup(path);

        expect(await AppPrefs.darkMode(), isTrue);
        expect(await AppPrefs.quranFontSize(), 32.5);
        expect(await AppPrefs.appLocale(), 'en');
        expect(await AppPrefs.asrSchool(), 'hanafi');
        expect(await AppPrefs.prayerOffsets(), {
          'fajr': 5,
          'dhuhr': -3,
          'isha': 10,
        });
        final position = await AppPrefs.lastPosition();
        expect(position?.surah, 2);
        expect(position?.ayah, 255);
        final location = await AppPrefs.lastLocation();
        expect(location?.lat, closeTo(30.0444, 1e-9));
        expect(location?.lng, closeTo(31.2357, 1e-9));
        expect(await db.favorites('quran'), unorderedEquals(['2', '18']));
        expect(restored.favoriteSurahNumbers, unorderedEquals([2, 18]));
        expect(
          (restored.downloadedSurahs['prayerOffsets'] as Map).keys,
          containsAll(['fajr', 'dhuhr', 'isha']),
        );
      },
    );

    test(
      'restores legacy backups that use the singular prayerOffset key',
      () async {
        await AppPrefs.setDarkMode(false);
        await AppPrefs.setPrayerOffsets({'isha': 20});
        await AppPrefs.setAsrSchool('shafi');

        final legacy = UserBackupPayload(
          isDarkMode: true,
          selectedFontSize: '28.0',
          selectedCity: '30.0,31.0',
          appLocale: 'ar',
          lastSurahNumber: 18,
          lastAyahNumber: 10,
          favoriteSurahNumbers: const [18],
          downloadedSurahs: {
            'items': <Map<String, dynamic>>[],
            'asrSchool': 'hanafi',
            'prayerOffset': {'fajr': 7, 'dhuhr': -4, 'isha': 2},
          },
        ).toMap();
        final path = await writeBackup('legacy.json', legacy);

        final restored = await service.importBackup(path);

        expect(await AppPrefs.darkMode(), isTrue);
        expect(await AppPrefs.asrSchool(), 'hanafi');
        expect(await AppPrefs.prayerOffsets(), {
          'fajr': 7,
          'dhuhr': -4,
          'isha': 2,
        });
        final position = await AppPrefs.lastPosition();
        expect(position?.surah, 18);
        expect(position?.ayah, 10);
        expect(await db.favorites('quran'), ['18']);
        final restoredDownloads = restored.downloadedSurahs;
        expect(restoredDownloads['prayerOffsets'], {
          'fajr': 7,
          'dhuhr': -4,
          'isha': 2,
        });
        expect(restoredDownloads.containsKey('prayerOffset'), isFalse);
      },
    );

    test('rejects corrupted, malformed and incomplete backups without touching data', () async {
      await AppPrefs.setDarkMode(true);
      await AppPrefs.setQuranFontSize(30);
      await AppPrefs.saveLocation(30.0, 31.0);
      await AppPrefs.setAppLocale('en');
      await AppPrefs.setAsrSchool('hanafi');
      await AppPrefs.setPrayerOffsets({'fajr': 4});
      await AppPrefs.saveLastPosition(3, 10);
      await db.toggleFavorite('quran', '2');
      await db.saveDownload(
        DownloadItem(
          id: 'existing_reciter_1_5',
          reciterKey: 'reciter',
          moshafId: 1,
          reciterName: 'قارئ',
          surahNumber: 5,
          url: 'https://example.com/005.mp3',
          localPath: '${temp.path}/existing.mp3',
          status: DownloadStatus.done,
          progress: 1,
        ),
      );

      Future<void> expectStateUntouched() async {
        expect(await AppPrefs.darkMode(), isTrue);
        expect(await AppPrefs.quranFontSize(), 30);
        expect(await AppPrefs.appLocale(), 'en');
        expect(await AppPrefs.asrSchool(), 'hanafi');
        expect(await AppPrefs.prayerOffsets(), {'fajr': 4});
        final position = await AppPrefs.lastPosition();
        expect(position?.surah, 3);
        expect(position?.ayah, 10);
        final location = await AppPrefs.lastLocation();
        expect(location?.lat, 30.0);
        expect(location?.lng, 31.0);
        expect(await db.favorites('quran'), ['2']);
        final downloads = await db.downloads();
        expect(downloads, hasLength(1));
        expect(downloads.single.id, 'existing_reciter_1_5');
        expect(downloads.single.status, DownloadStatus.done);
      }

      final cases = <(String, Object)>[
        ('truncated JSON', '{"schemaVersion": 1, "isDarkMode": true'),
        ('non-object JSON', '[]'),
        ('empty object', '{}'),
        ('newer schema', _mutatedBackup((m) => m['schemaVersion'] = 2)),
        (
          'missing downloadedSurahs',
          _mutatedBackup((m) => m.remove('downloadedSurahs')),
        ),
        (
          'missing favoriteSurahNumbers',
          _mutatedBackup((m) => m.remove('favoriteSurahNumbers')),
        ),
        (
          'surah out of range',
          _mutatedBackup((m) => m['lastSurahNumber'] = 115),
        ),
        ('ayah out of range', _mutatedBackup((m) => m['lastAyahNumber'] = 0)),
        (
          'invalid favorite type',
          _mutatedBackup((m) => m['favoriteSurahNumbers'] = ['2']),
        ),
        (
          'invalid downloadedSurahs type',
          _mutatedBackup((m) => m['downloadedSurahs'] = 'bad'),
        ),
        ('invalid locale', _mutatedBackup((m) => m['appLocale'] = 'fr')),
        (
          'invalid city coordinates',
          _mutatedBackup((m) => m['selectedCity'] = '999,999'),
        ),
        (
          'invalid prayerOffsets type',
          _mutatedBackup(
            (m) =>
                (m['downloadedSurahs']
                    as Map<String, dynamic>)['prayerOffsets'] = {
                  'fajr': '5',
                },
          ),
        ),
        (
          'prayerOffsets out of bounds',
          _mutatedBackup(
            (m) =>
                (m['downloadedSurahs']
                    as Map<String, dynamic>)['prayerOffsets'] = {
                  'fajr': 61,
                },
          ),
        ),
        (
          'legacy prayerOffset out of bounds',
          _mutatedBackup((m) {
            final d = m['downloadedSurahs'] as Map<String, dynamic>;
            d.remove('prayerOffsets');
            d['prayerOffset'] = {'fajr': -61};
          }),
        ),
        (
          'invalid download row',
          _mutatedBackup((m) {
            (m['downloadedSurahs'] as Map<String, dynamic>)['items'] = [
              {
                'id': 'x',
                'reciter_key': 'r',
                'moshaf_id': 1,
                'surah_number': '1',
              },
            ];
          }),
        ),
        (
          'invalid audio flag type',
          _mutatedBackup((m) => m['audioFilesIncluded'] = 'false'),
        ),
      ];

      for (var i = 0; i < cases.length; i++) {
        final (label, content) = cases[i];
        final path = await writeBackup('bad_$i.json', content);
        await expectLater(
          service.importBackup(path),
          throwsA(isA<BackupFormatException>()),
          reason: label,
        );
        await expectStateUntouched();
      }
    });

    test('does not mark restored surahs as downloaded when local audio is missing', () async {
      // سجل قديم موجود مسبقًا على الجهاز يجب ألا يبقى إن لم يوجد ملفه/استُبدل.
      await db.saveDownload(
        DownloadItem(
          id: 'reciterA_1_1',
          reciterKey: 'reciterA',
          moshafId: 1,
          reciterName: 'قارئ أ',
          surahNumber: 1,
          url: 'https://example.com/001.mp3',
          localPath: '${temp.path}/stale/001.mp3',
          status: DownloadStatus.done,
          progress: 1,
        ),
      );

      // ملف صوتي فعلي موجود على الجهاز للسورة 3 فقط.
      final reciterDir = Directory(
        '${temp.path}${Platform.pathSeparator}recitations'
        '${Platform.pathSeparator}reciterA',
      );
      await reciterDir.create(recursive: true);
      final existingFile = File(
        '${reciterDir.path}${Platform.pathSeparator}003.mp3',
      );
      await existingFile.writeAsBytes(List<int>.filled(1024, 7));

      final backup = UserBackupPayload(
        isDarkMode: false,
        lastSurahNumber: 1,
        lastAyahNumber: 1,
        downloadedSurahs: {
          'asrSchool': 'shafi',
          'prayerOffsets': {'fajr': 0},
          'items': [
            DownloadItem(
              id: 'reciterA_1_1',
              reciterKey: 'reciterA',
              moshafId: 1,
              reciterName: 'قارئ أ',
              surahNumber: 1,
              url: 'https://example.com/001.mp3',
              localPath: '${temp.path}/missing/001.mp3',
              bytes: 12345,
              progress: 1,
              status: DownloadStatus.done,
            ).toMap(),
            DownloadItem(
              id: 'reciterB_1_2',
              reciterKey: 'reciterB',
              moshafId: 1,
              reciterName: 'قارئ ب',
              surahNumber: 2,
              url: 'https://example.com/002.mp3',
              bytes: 54321,
              progress: 1,
              status: DownloadStatus.done,
            ).toMap(),
            DownloadItem(
              id: 'reciterA_1_3',
              reciterKey: 'reciterA',
              moshafId: 1,
              reciterName: 'قارئ أ',
              surahNumber: 3,
              url: 'https://example.com/003.mp3',
              progress: 1,
              status: DownloadStatus.done,
            ).toMap(),
          ],
        },
      ).toMap();
      final path = await writeBackup('missing_audio.json', backup);

      await service.importBackup(path);

      final downloads = await db.downloads();
      expect(downloads, hasLength(1));
      final restored = downloads.single;
      expect(restored.surahNumber, 3);
      expect(restored.status, DownloadStatus.done);
      expect(restored.localPath, existingFile.path);
      expect(restored.bytes, 1024);
      expect(
        downloads.any((item) => item.surahNumber == 1 || item.surahNumber == 2),
        isFalse,
        reason: 'surahs without actual audio files must not be offline',
      );
    });

    test('rolls preferences back when the SQLite restore fails', () async {
      await AppPrefs.setDarkMode(false);
      await AppPrefs.setQuranFontSize(22);
      await AppPrefs.setAppLocale('ar');
      await AppPrefs.setAsrSchool('shafi');
      await AppPrefs.setPrayerOffsets({'isha': 3});
      await AppPrefs.saveLastPosition(1, 1);
      await db.toggleFavorite('quran', '1');

      final path = await writeBackup('valid.json', _validBackupMap());

      // تعطيل جدول التنزيلات عمدًا ليفشل داخل معاملة SQLite.
      final rawDb = await db.db;
      await rawDb.execute('DROP TABLE downloads');

      await expectLater(service.importBackup(path), throwsA(isA<Object>()));

      expect(await AppPrefs.darkMode(), isFalse);
      expect(await AppPrefs.quranFontSize(), 22);
      expect(await AppPrefs.appLocale(), 'ar');
      expect(await AppPrefs.asrSchool(), 'shafi');
      expect(await AppPrefs.prayerOffsets(), {'isha': 3});
      final position = await AppPrefs.lastPosition();
      expect(position?.surah, 1);
      expect(position?.ayah, 1);
      expect(await db.favorites('quran'), ['1']);
    });
  });
}
