/// اختبارات انحدار NOOR-01 لسلامة محتوى القرآن والحديث وربط الأصول بالإصدارات.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:noor/core/assets/asset_text_reader.dart';
import 'package:noor/core/index/master_index_repository.dart';
import 'package:noor/core/surah_names.dart';
import 'package:noor/services/quran_service.dart';

/// عدد آيات السور الـ114 بالترتيب المعياري للمصحف الكوفي (حفص).
const List<int> _canonicalAyahCounts = <int>[
  7,
  286,
  200,
  176,
  120,
  165,
  206,
  75,
  129,
  109,
  123,
  111,
  43,
  52,
  99,
  128,
  111,
  110,
  98,
  135,
  112,
  78,
  118,
  64,
  77,
  227,
  93,
  88,
  69,
  60,
  34,
  30,
  73,
  54,
  45,
  83,
  182,
  88,
  75,
  85,
  54,
  53,
  89,
  59,
  37,
  35,
  38,
  29,
  18,
  45,
  60,
  49,
  62,
  55,
  78,
  96,
  29,
  22,
  24,
  13,
  14,
  11,
  11,
  18,
  12,
  12,
  30,
  52,
  52,
  44,
  28,
  28,
  20,
  56,
  40,
  31,
  50,
  40,
  46,
  42,
  29,
  19,
  36,
  25,
  22,
  17,
  19,
  26,
  30,
  20,
  15,
  21,
  11,
  8,
  8,
  19,
  5,
  8,
  8,
  11,
  11,
  8,
  3,
  9,
  5,
  4,
  7,
  3,
  6,
  3,
  5,
  4,
  5,
  6,
];

final RegExp _placeholderTokens = RegExp(
  r'inner deed|placeholder|lorem|ipsum|sample data|dummy|test hadith|'
  r'hadith test|_inner',
  caseSensitive: false,
);

bool _hasPlaceholder(String value) => _placeholderTokens.hasMatch(value);

Map<String, dynamic> _readJson(String path) =>
    jsonDecode(File(path).readAsStringSync(encoding: utf8))
        as Map<String, dynamic>;

class _StringReader implements AssetTextReader {
  const _StringReader(this.text);

  final String text;

  @override
  Future<String> readString(String assetKey) async => text;
}

void _expectArabicQuranFile(String path) {
  final root = _readJson(path);
  expect(root['code'], 200, reason: path);
  expect(root['status'], 'OK', reason: path);
  final data = root['data'] as Map<String, dynamic>;
  final surahs = (data['surahs'] as List<dynamic>).cast<Map<String, dynamic>>();
  expect(surahs, hasLength(114), reason: path);

  var totalAyahs = 0;
  for (var i = 0; i < 114; i++) {
    final surah = surahs[i];
    final number = surah['number'];
    expect(number, i + 1, reason: '$path surah index $i');
    expect((surah['name'] as String? ?? '').trim(), isNotEmpty);
    final ayahs = (surah['ayahs'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(
      ayahs,
      hasLength(_canonicalAyahCounts[i]),
      reason: '$path surah ${i + 1} ayah count',
    );
    for (var j = 0; j < ayahs.length; j++) {
      final ayah = ayahs[j];
      final text = ayah['text'] as String? ?? '';
      expect(
        ayah['numberInSurah'],
        j + 1,
        reason: '$path ${i + 1}:${j + 1} numberInSurah',
      );
      expect(
        ayah['number'],
        totalAyahs + j + 1,
        reason: '$path ${i + 1}:${j + 1} global number',
      );
      expect(
        text.trim(),
        isNotEmpty,
        reason: '$path ${i + 1}:${j + 1} empty text',
      );
      expect(
        RegExp(r'[\u0600-\u06FF]').hasMatch(text),
        isTrue,
        reason: '$path ${i + 1}:${j + 1} no Arabic letters',
      );
      expect(
        _hasPlaceholder(text),
        isFalse,
        reason: '$path ${i + 1}:${j + 1} placeholder-like text',
      );
    }
    totalAyahs += ayahs.length;
  }
  expect(totalAyahs, 6236, reason: path);
}

void _expectEnglishQuranFile(String path) {
  final root = _readJson(path);
  expect(root['code'], 200, reason: path);
  expect(root['status'], 'OK', reason: path);
  final data = root['data'] as Map<String, dynamic>;
  final surahs = (data['surahs'] as List<dynamic>).cast<Map<String, dynamic>>();
  expect(surahs, hasLength(114), reason: path);

  var totalAyahs = 0;
  for (var i = 0; i < 114; i++) {
    final surah = surahs[i];
    expect(surah['number'], i + 1, reason: '$path surah index $i');
    expect((surah['name'] as String? ?? '').trim(), isNotEmpty);
    final ayahs = (surah['ayahs'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(
      ayahs,
      hasLength(_canonicalAyahCounts[i]),
      reason: '$path surah ${i + 1} ayah count',
    );
    for (var j = 0; j < ayahs.length; j++) {
      final ayah = ayahs[j];
      final text = ayah['text'] as String? ?? '';
      expect(
        ayah['numberInSurah'],
        j + 1,
        reason: '$path ${i + 1}:${j + 1} numberInSurah',
      );
      expect(text.trim(), isNotEmpty, reason: '$path ${i + 1}:${j + 1}');
      expect(
        _hasPlaceholder(text),
        isFalse,
        reason: '$path ${i + 1}:${j + 1} placeholder-like text',
      );
    }
    totalAyahs += ayahs.length;
  }
  expect(totalAyahs, 6236, reason: path);
}

void main() {
  group('NOOR-01 Quran integrity', () {
    test('all bundled Arabic Quran copies have 114 surahs in exact order', () {
      const first = 'assets/data/quran/quran_uthmani.json';
      const second = 'assets/quran/quran-uthmani.json';
      expect(File(first).existsSync(), isTrue);
      expect(File(second).existsSync(), isTrue);
      _expectArabicQuranFile(first);
      _expectArabicQuranFile(second);
      expect(
        File(first).readAsStringSync(encoding: utf8) ==
            File(second).readAsStringSync(encoding: utf8),
        isTrue,
        reason: 'the two bundled Arabic Quran copies must stay identical',
      );
    });

    test('bundled English Quran has 114 surahs with matching verse counts', () {
      const path = 'assets/quran/quran-en-sahih.json';
      expect(File(path).existsSync(), isTrue);
      _expectEnglishQuranFile(path);
    });

    test('catalog, Dart names and surah metadata agree on all 114 surahs', () {
      final arabic = _readJson('assets/data/quran/quran_uthmani.json');
      final arabicSurahs =
          ((arabic['data'] as Map<String, dynamic>)['surahs'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
      final catalog = _readJson('assets/quran/surah_catalog.json');
      expect(catalog['count'], 114);
      expect(catalog['totalAyahs'], 6236);
      final catalogSurahs = (catalog['surahs'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(catalogSurahs, hasLength(114));
      expect(kSurahCatalog, hasLength(114));

      final info = _readJson('assets/data/quran/surah_info_ar.json');
      expect((info['source'] as String? ?? '').trim(), isNotEmpty);
      final infoSurahs = info['surahs'] as Map<String, dynamic>;
      expect(infoSurahs, hasLength(114));

      var total = 0;
      for (var i = 0; i < 114; i++) {
        final n = i + 1;
        final expectedCount = _canonicalAyahCounts[i];
        total += expectedCount;

        final catalogEntry = catalogSurahs[i];
        expect(catalogEntry['number'], n);
        expect(catalogEntry['ayahCount'], expectedCount);
        expect(
          catalogEntry['name'],
          arabicSurahs[i]['name'],
          reason: 'catalog name differs for surah $n',
        );
        expect(
          (catalogEntry['revelationType'] as String? ?? '').trim(),
          isNotEmpty,
        );

        final dartEntry = kSurahCatalog[i];
        expect(dartEntry.number, n);
        expect(dartEntry.ayahCount, expectedCount);
        expect(surahNameAr(n), dartEntry.name);
        expect(surahAyahCount(n), expectedCount);

        final infoEntry = infoSurahs['$n'] as Map<String, dynamic>?;
        expect(infoEntry, isNotNull, reason: 'missing surah_info entry $n');
        expect(infoEntry!['number'], n);
        expect(infoEntry['ayahCount'], expectedCount);
        expect((infoEntry['name'] as String? ?? '').trim(), isNotEmpty);
        expect((infoEntry['englishName'] as String? ?? '').trim(), isNotEmpty);
        expect(
          (infoEntry['revelationPlaceAr'] as String? ?? '').trim(),
          isNotEmpty,
        );
        final pageStart = infoEntry['pageStart'] as int;
        final pageEnd = infoEntry['pageEnd'] as int;
        final juzStart = infoEntry['juzStart'] as int;
        final juzEnd = infoEntry['juzEnd'] as int;
        expect(pageStart, inInclusiveRange(1, 604));
        expect(pageEnd, inInclusiveRange(pageStart, 604));
        expect(juzStart, inInclusiveRange(1, 30));
        expect(juzEnd, inInclusiveRange(juzStart, 30));
      }
      expect(total, 6236);
    });

    test('tafsir has only valid, non-empty, non-placeholder ayat entries', () {
      final tafsir = _readJson('assets/data/quran/tafsir_muyassar.json');
      expect((tafsir['source'] as String? ?? '').trim(), isNotEmpty);
      expect(tafsir['language'], 'ar');
      final ayahs = tafsir['ayahs'] as Map<String, dynamic>;
      expect(ayahs.length, greaterThan(5000));
      for (final entry in ayahs.entries) {
        final match = RegExp(r'^(\d+):(\d+)$').firstMatch(entry.key);
        expect(match, isNotNull, reason: 'malformed key ${entry.key}');
        final surah = int.parse(match!.group(1)!);
        final ayah = int.parse(match.group(2)!);
        expect(surah, inInclusiveRange(1, 114));
        expect(ayah, inInclusiveRange(1, _canonicalAyahCounts[surah - 1]));
        final value = entry.value;
        expect(value, isA<String>(), reason: 'tafsir ${entry.key}');
        final text = (value as String).trim();
        expect(text, isNotEmpty, reason: 'empty tafsir ${entry.key}');
        expect(
          _hasPlaceholder(text),
          isFalse,
          reason: 'placeholder tafsir ${entry.key}',
        );
      }
    });

    test(
      'QuranEnc archive preserves 114 surahs in order and 6236 ayat',
      () {
        final file = File('assets/data/quran/quranenc_english_saheeh.json');
        if (!file.existsSync()) return;
        final root = jsonDecode(
          file.readAsStringSync(encoding: utf8),
        ) as Map<String, dynamic>;
        expect(root['schema_version'], 1);
        expect(root['source'], 'QuranEnc.com');
        expect(root['translation_key'], 'english_saheeh');
        expect(root['ayah_count'], 6236);
        final surahs = (root['surahs'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(surahs, hasLength(114));
        var total = 0;
        for (var i = 0; i < 114; i++) {
          final surah = surahs[i];
          expect(surah['number'], i + 1);
          final ayahs = (surah['ayahs'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
          expect(
            ayahs,
            hasLength(_canonicalAyahCounts[i]),
            reason: 'QuranEnc surah ${i + 1} ayah count',
          );
          for (var j = 0; j < ayahs.length; j++) {
            final ayah = ayahs[j];
            expect(ayah['numberInSurah'], j + 1);
            final text = ayah['text'] as String? ?? '';
            expect(text.trim(), isNotEmpty);
            expect(_hasPlaceholder(text), isFalse);
            final arabic = ayah['arabic_text'] as String? ?? '';
            expect(arabic.trim(), isNotEmpty);
          }
          total += ayahs.length;
        }
        expect(total, 6236);
      },
      skip: !File('assets/data/quran/quranenc_english_saheeh.json').existsSync()
          ? 'external QuranEnc dataset is not present in this checkout'
          : null,
    );
  });

  group('NOOR-01 Hadith integrity', () {
    test(
      'quarantined collections are marked and expose no bundled records',
      () {
        final manifest = _readJson('assets/data/hadith/collections.json');
        final sourceById = <String, Map<String, dynamic>>{
          for (final raw in manifest['sources'] as List<dynamic>)
            (raw as Map<String, dynamic>)['id'] as String: raw,
        };
        final collections = (manifest['collections'] as List<dynamic>)
            .cast<Map<String, dynamic>>();

        final bukhari = collections.singleWhere((c) => c['id'] == 'bukhari');
        expect(bukhari['verified'], isFalse);
        expect(bukhari['quarantined'], isTrue);
        expect(bukhari['hadithCount'], 0);
        expect(bukhari['chapterCount'], 0);
        final bukhariSource = sourceById['bukhari']!;
        expect(bukhariSource['verified'], isFalse);
        expect(bukhariSource['quarantined'], isTrue);

        for (final collection in collections) {
          final verified = collection['verified'] == true;
          final quarantined = collection['quarantined'] == true;
          if (!verified || quarantined) {
            expect(collection['hadithCount'], 0);
            expect(collection['chapterCount'], 0);
            for (final key in ['arAsset', 'enAsset']) {
              final path = collection[key] as String? ?? '';
              expect(path, isNotEmpty);
              expect(
                File(path).existsSync(),
                isFalse,
                reason: 'quarantined ${collection['id']} asset must not exist',
              );
            }
          }
        }

        final bundledJson = Directory('assets/data/hadith')
            .listSync(recursive: true)
            .whereType<File>()
            .map((file) => file.path.replaceAll(r'\', '/'))
            .where((path) => path.endsWith('.json'))
            .toList();
        expect(
          bundledJson.where((path) => path.toLowerCase().contains('bukhari')),
          isEmpty,
          reason: 'corrupted Bukhari placeholder files must not be bundled',
        );
        expect(
          bundledJson.where((path) => path.endsWith('/ar/bukhari.json')),
          isEmpty,
        );
        expect(
          bundledJson.where((path) => path.endsWith('/en/bukhari.json')),
          isEmpty,
        );
      },
    );

    test(
      'active Hadith datasets contain zero placeholder or malformed rows',
      () {
        final manifest = _readJson('assets/data/hadith/collections.json');
        final sourceById = <String, Map<String, dynamic>>{
          for (final raw in manifest['sources'] as List<dynamic>)
            (raw as Map<String, dynamic>)['id'] as String: raw,
        };
        final collections = (manifest['collections'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        final active = collections
            .where((c) => c['verified'] == true && c['quarantined'] != true)
            .toList();
        expect(active.map((c) => c['id']), contains('hadeethenc'));

        for (final collection in active) {
          final sourceId =
              (collection['sourceId'] ?? collection['id']) as String;
          final source = sourceById[sourceId];
          expect(source, isNotNull, reason: 'missing source $sourceId');
          expect(source!['verified'], isTrue);
          expect(source['quarantined'], isNot(isTrue));

          final languages = (collection['languages'] as List<dynamic>)
              .map((e) => e.toString())
              .toSet();
          final assetSpecs = <(String, String, int)>[
            if (languages.contains('ar'))
              (
                'ar',
                collection['arAsset'] as String,
                collection['hadithCount'] as int,
              ),
            if (languages.contains('en'))
              (
                'en',
                collection['enAsset'] as String,
                (collection['enHadithCount'] ?? collection['hadithCount'])
                    as int,
              ),
          ];
          for (final (language, path, expectedCount) in assetSpecs) {
            expect(File(path).existsSync(), isTrue, reason: path);
            final archive = _readJson(path);
            expect(archive['schemaVersion'], 1, reason: path);
            expect(archive['verified'], isTrue, reason: path);
            expect(archive['quarantined'], isNot(isTrue), reason: path);
            expect(archive['language'], language, reason: path);
            expect(archive['source'], source['source'], reason: path);
            expect(archive['sourceUrl'], startsWith('https://'), reason: path);
            expect(archive['hadithCount'], expectedCount, reason: path);

            final chapters = (archive['chapters'] as List<dynamic>)
                .cast<Map<String, dynamic>>();
            expect(chapters, isNotEmpty, reason: path);
            expect(chapters, hasLength(archive['chapterCount']), reason: path);
            final chapterNumbers = <int>{};
            final hadithIds = <int>{};
            var count = 0;
            for (final chapter in chapters) {
              final chapterNumber = chapter['number'];
              expect(chapterNumber, isA<int>(), reason: path);
              expect(
                chapterNumbers.add(chapterNumber as int),
                isTrue,
                reason: 'duplicate chapter $chapterNumber in $path',
              );
              expect(
                (chapter['title'] as String? ?? '').trim(),
                isNotEmpty,
                reason: '$path chapter $chapterNumber empty title',
              );
              final hadiths = (chapter['hadiths'] as List<dynamic>)
                  .cast<Map<String, dynamic>>();
              expect(
                hadiths,
                isNotEmpty,
                reason: '$path chapter $chapterNumber',
              );
              for (final hadith in hadiths) {
                count++;
                final id = hadith['id'];
                expect(id, isA<int>(), reason: '$path row $count id');
                final numericId = id as int;
                expect(numericId, greaterThan(0));
                expect(
                  hadithIds.add(numericId),
                  isTrue,
                  reason: 'duplicate hadith id $numericId in $path',
                );
                // The source owner may legitimately omit optional grading,
                // attribution, or explanation fields. Never require fabricated
                // fallback text merely to satisfy an integrity test.
                for (final field in ['text', 'searchText']) {
                  final value = hadith[field];
                  expect(
                    value,
                    isA<String>(),
                    reason: '$path hadith $numericId field $field',
                  );
                  final text = (value as String).trim();
                  expect(
                    text,
                    isNotEmpty,
                    reason: '$path hadith $numericId empty $field',
                  );
                  expect(
                    _hasPlaceholder(text),
                    isFalse,
                    reason: '$path hadith $numericId placeholder in $field',
                  );
                }
                for (final field in ['grade', 'attribution', 'explanation']) {
                  final value = hadith[field];
                  expect(
                    value == null || value is String,
                    isTrue,
                    reason: '$path hadith $numericId optional field $field',
                  );
                  if (value is String) {
                    expect(
                      value.trim(),
                      isNotEmpty,
                      reason: '$path hadith $numericId empty optional $field',
                    );
                    expect(
                      _hasPlaceholder(value),
                      isFalse,
                      reason: '$path hadith $numericId placeholder in $field',
                    );
                  }
                }
                expect(
                  hadith['categoryIds'],
                  isA<List<dynamic>>(),
                  reason: '$path hadith $numericId categoryIds',
                );
              }
            }
            expect(count, expectedCount, reason: path);
            expect(hadithIds, hasLength(expectedCount), reason: path);
          }
        }
      },
    );

    test(
      'master index exposes no quarantined or unverified hadith entries',
      () async {
        final repo = MasterIndexRepository(reader: DirectoryAssetTextReader());
        addTearDown(repo.close);
        await repo.ensureBuilt();
        expect(repo.state, isA<IndexReady>());

        final hadithEntries = repo.entries
            .where((entry) => entry.category == IndexCategory.hadith)
            .toList();
        expect(hadithEntries, isNotEmpty);
        for (final entry in hadithEntries) {
          expect(entry.metadata?['verified'], isTrue, reason: entry.id);
          expect(
            entry.metadata?['quarantined'],
            isNot(isTrue),
            reason: entry.id,
          );
          expect(entry.id.toLowerCase(), isNot(contains('bukhari')));
          expect(entry.routeTarget.toLowerCase(), isNot(contains('bukhari')));
        }
        expect(
          hadithEntries.any((entry) => entry.id == 'hadith:hadeethenc'),
          isTrue,
        );
        final searchHits = await repo.search((
          text: 'الموسوعة الحديثية',
          kinds: <IndexCategory>{IndexCategory.hadith},
          limit: 20,
        ));
        expect(
          searchHits.map((hit) => hit.recordId),
          contains('hadith:hadeethenc'),
        );
      },
    );

    test(
      'master index filters unverified hadith entries from injected data',
      () async {
        const payload =
            '{"entries":['
            '{"id":"hadith:unverified","category":"hadith",'
            '"titleAr":"غير موثق","routeTarget":"noor://hadith:unverified",'
            '"metadata":{"verified":false}},'
            '{"id":"hadith:quarantined","category":"hadith",'
            '"titleAr":"محجوب","routeTarget":"noor://hadith:quarantined",'
            '"metadata":{"verified":true,"quarantined":true}},'
            '{"id":"hadith:verified","category":"hadith",'
            '"titleAr":"موثق","routeTarget":"noor://hadith:hadeethenc",'
            '"metadata":{"verified":true}},'
            '{"id":"screen:index","category":"screen",'
            '"titleAr":"الفهرس","routeTarget":"noor://index"}'
            ']}';
        final repo = MasterIndexRepository(
          reader: const _StringReader(payload),
        );
        addTearDown(repo.close);
        await repo.ensureBuilt();

        final hadithIds = repo.entries
            .where((entry) => entry.category == IndexCategory.hadith)
            .map((entry) => entry.id)
            .toList();
        expect(hadithIds, ['hadith:verified']);
        expect(
          repo.entries.any((entry) => entry.id == 'hadith:unverified'),
          isFalse,
        );
        expect(
          repo.entries.any((entry) => entry.id == 'hadith:quarantined'),
          isFalse,
        );
      },
    );
  });

  group('NOOR-01 Release asset bundling', () {
    test(
      'pubspec declares all required Quran and Hadith asset directories',
      () {
        final pubspec = File('pubspec.yaml')
            .readAsStringSync(encoding: utf8)
            .replaceAll('\r\n', '\n');
        final assetSection = pubspec
            .split('\n  assets:\n')
            .last
            .split('\n  fonts:')
            .first;
        final declared = <String>{
          for (final line in assetSection.split('\n'))
            if (line.trim().startsWith('- ')) line.trim().substring(2).trim(),
        };

        for (final directory in [
          'assets/quran/',
          'assets/data/quran/',
          'assets/data/hadith/',
          'assets/data/hadith/ar/',
          'assets/data/hadith/en/',
        ]) {
          expect(
            declared,
            contains(directory),
            reason: 'pubspec.yaml must bundle $directory for Release builds',
          );
        }

        final requiredAssets = <String>[
          QuranService.bundledAssetPath,
          QuranService.bundledEnAssetPath,
          QuranService.tafsirAssetPath,
          QuranService.surahInfoAssetPath,
          QuranService.quranEncAssetPath,
          'assets/quran/quran-uthmani.json',
          'assets/quran/surah_catalog.json',
          'assets/data/hadith/collections.json',
          'assets/data/hadith/ar/hadeethenc.json',
          'assets/data/hadith/en/hadeethenc.json',
        ];
        final manifest = _readJson('assets/data/hadith/collections.json');
        for (final raw in manifest['collections'] as List<dynamic>) {
          final collection = raw as Map<String, dynamic>;
          if (collection['verified'] == true &&
              collection['quarantined'] != true) {
            requiredAssets.add(collection['arAsset'] as String);
            requiredAssets.add(collection['enAsset'] as String);
          }
        }

        for (final path in requiredAssets.toSet()) {
          final parent = path.substring(0, path.lastIndexOf('/') + 1);
          expect(
            declared,
            contains(parent),
            reason: '$path is not covered by a pubspec asset directory',
          );
          if (path == QuranService.quranEncAssetPath ||
              path.endsWith('/hadeethenc.json')) {
            // External licensed datasets are intentionally ignored by git; when
            // present locally they must be non-empty and bundled as declared.
            if (File(path).existsSync()) {
              expect(File(path).lengthSync(), greaterThan(0), reason: path);
            }
            continue;
          }
          expect(
            File(path).existsSync(),
            isTrue,
            reason: 'required bundled asset is missing: $path',
          );
        }
      },
    );

    test('quarantined Bukhari files are absent from every asset directory', () {
      for (final path in [
        'assets/data/hadith/ar/bukhari.json',
        'assets/data/hadith/en/bukhari.json',
        'assets/data/hadith/bukhari/ar.json',
        'assets/data/hadith/bukhari/en.json',
      ]) {
        expect(
          File(path).existsSync(),
          isFalse,
          reason: 'corrupted placeholder asset must not exist: $path',
        );
      }
    });
  });
}
