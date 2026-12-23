import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:noor/core/db.dart';
import 'package:noor/core/quranenc_models.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);

  final Directory root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root.path;
}

QuranEncBundle _bundleFromAsset() {
  final raw = File('assets/data/quran/quranenc_english_saheeh.json')
      .readAsStringSync(encoding: utf8);
  return QuranEncBundle.fromArchiveJson(
    jsonDecode(raw) as Map<String, dynamic>,
  );
}

QuranEncTranslationInfo _testInfo(String version) => QuranEncTranslationInfo(
  translationKey: 'test_key',
  title: 'Test Translation',
  version: version,
  description: 'Test publisher',
  translatorName: 'Test Publisher',
  languageCode: 'en',
  direction: 'ltr',
  lastUpdate: 123,
  audioPath: null,
  fetchedAt: '2026-12-23T00:00:00Z',
  ayahCount: 2,
  sourceName: 'QuranEnc.com',
  sourceUrl: 'https://quranenc.com',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late AppDatabase db;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('noor_quranenc_db_test');
    PathProviderPlatform.instance = _FakePathProvider(temp);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = AppDatabase.instance;
    await db.close();
    await db.db;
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

  test(
    'persists QuranEnc metadata, version and verbatim ayahs in SQLite',
    () async {
      final bundle = _bundleFromAsset();
      await db.saveQuranEncTranslation(bundle.info, bundle.ayahs);

      expect(await db.savedQuranEncVersion('english_saheeh'), '1.1.2');
      final info = await db.quranEncTranslation('english_saheeh');
      expect(info, isNotNull);
      expect(info!.translationKey, 'english_saheeh');
      expect(info.title, 'English Translation - Noor International Center');
      expect(info.version, '1.1.2');
      expect(info.description, 'Issued by Noor International Center.');
      expect(info.translatorName, 'Issued by Noor International Center.');
      expect(info.languageCode, 'en');
      expect(info.direction, 'ltr');
      expect(info.lastUpdate, 1750772247);
      expect(info.audioPath, isNull);
      expect(info.ayahCount, 6236);
      expect(info.sourceName, 'QuranEnc.com');
      expect(info.sourceUrl, 'https://quranenc.com');

      expect(await db.quranEncAyahCount('english_saheeh'), 6236);

      final stored = await db.quranEncAyah('english_saheeh', 2, 255);
      expect(stored, isNotNull);
      final expected = bundle.ayahs.firstWhere((a) => a.reference == '2:255');
      // Stored text is the original verbatim translation, not searchText.
      expect(stored!.text, expected.text);
      expect(stored.footnotes, expected.footnotes);
      expect(stored.arabicText, expected.arabicText);
      expect(stored.searchText, expected.searchText);
      expect(stored.text, isNot(stored.searchText));

      final surahOne = await db.quranEncAyahs('english_saheeh', surahNumber: 1);
      expect(surahOne, hasLength(7));
      expect(surahOne.first.reference, '1:1');
      expect(surahOne.first.text, bundle.ayahs.first.text);
    },
  );

  test(
    'a newer version replaces the previous stored version atomically',
    () async {
      final v1 = QuranEncAyah(
        translationKey: 'test_key',
        surahNumber: 1,
        numberInSurah: 1,
        text: 'Old translation text',
        searchText: 'old translation text',
      );
      final v2Old = QuranEncAyah(
        translationKey: 'test_key',
        surahNumber: 1,
        numberInSurah: 2,
        text: 'Second old ayah',
        searchText: 'second old ayah',
      );
      await db.saveQuranEncTranslation(_testInfo('1.0.0'), [v1, v2Old]);
      expect(await db.savedQuranEncVersion('test_key'), '1.0.0');
      expect(await db.quranEncAyahCount('test_key'), 2);
      expect((await db.quranEncTranslation('test_key'))!.version, '1.0.0');

      final v2 = QuranEncAyah(
        translationKey: 'test_key',
        surahNumber: 1,
        numberInSurah: 1,
        text: 'New translation text',
        searchText: 'new translation text',
      );
      await db.saveQuranEncTranslation(_testInfo('2.0.0'), [v2]);

      expect(await db.savedQuranEncVersion('test_key'), '2.0.0');
      expect((await db.quranEncTranslation('test_key'))!.version, '2.0.0');
      expect(await db.quranEncAyahCount('test_key'), 1);
      expect(
        (await db.quranEncAyah('test_key', 1, 1))!.text,
        'New translation text',
      );
      expect(await db.quranEncAyah('test_key', 1, 2), isNull);
    },
  );

  test('rejects incomplete metadata or mismatched translation keys', () async {
    final incomplete = QuranEncTranslationInfo(
      translationKey: 'bad',
      title: 'No version',
      version: '',
      description: '',
      translatorName: '',
      languageCode: 'en',
      direction: 'ltr',
      lastUpdate: null,
      audioPath: null,
      fetchedAt: '',
      ayahCount: 0,
      sourceName: 'QuranEnc.com',
      sourceUrl: 'https://quranenc.com',
    );
    expect(
      () => db.saveQuranEncTranslation(incomplete, const []),
      throwsArgumentError,
    );

    final ayah = QuranEncAyah(
      translationKey: 'other_key',
      surahNumber: 1,
      numberInSurah: 1,
      text: 'Text',
      searchText: 'text',
    );
    expect(
      () => db.saveQuranEncTranslation(_testInfo('1.0.0'), [ayah]),
      throwsArgumentError,
    );
  });
}
