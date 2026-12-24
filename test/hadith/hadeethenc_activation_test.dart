/// اختبارات تفعيل الأرشيف المحلي: فكّ ترميز HadeethEnc حرفيًا، ورفض المخالف،
/// والبحث المحلي دون المساس بالنص المعروض.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:noor/hadith/data/hadeethenc_archive_decoder.dart';
import 'package:noor/hadith/models/hadith_collection_ref.dart';
import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/services/hadith_service.dart';

Map<String, dynamic> _readArchive(String language) => jsonDecode(
  File('assets/data/hadith/$language/hadeethenc.json')
      .readAsStringSync(encoding: utf8),
) as Map<String, dynamic>;

HadithCollectionRef _collectionRef() => const HadithCollectionRef(
  id: 'hadeethenc',
  sourceId: 'hadeethenc',
  titleAr: 'الموسوعة الحديثية',
  titleEn: 'HadeethEnc.com',
  hadithCount: 3582,
  chapterCount: 8,
  languages: {HadithLanguage.arabic, HadithLanguage.english},
  arAsset: 'assets/data/hadith/ar/hadeethenc.json',
  enAsset: 'assets/data/hadith/en/hadeethenc.json',
);

String _minimalArchive({
  Object? grade,
  Object? attribution,
  Object? verified = true,
  Object? hadithCount = 1,
}) => jsonEncode({
  'schemaVersion': 1,
  'language': 'ar',
  'source': 'HadeethEnc.com',
  'sourceUrl': 'https://hadeethenc.com',
  'verified': verified,
  'hadithCount': hadithCount,
  'chapters': [
    {
      'number': 1,
      'title': 'باب',
      'hadiths': [
        {
          'id': 7,
          'text': 'نص الحديث كما ورد',
          'grade': grade,
          'attribution': attribution,
        },
      ],
    },
  ],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Arabic archive decodes verbatim with ids, grades and attributions', () {
    final raw = _readArchive('ar');
    final archive = HadeethEncArchiveDecoder.decode(
      jsonEncode(raw),
      collection: _collectionRef(),
      expectedLanguage: HadithLanguage.arabic,
    );

    expect(archive.source.name, 'HadeethEnc.com');
    expect(archive.source.url, startsWith('https://'));
    expect(archive.collection.chapters, hasLength(8));
    expect(archive.collection.hadithCount, raw['hadithCount']);

    final rawById = <int, Map<String, dynamic>>{};
    for (final rawChapter in raw['chapters'] as List<dynamic>) {
      for (final rawHadith
          in (rawChapter as Map<String, dynamic>)['hadiths'] as List<dynamic>) {
        final item = rawHadith as Map<String, dynamic>;
        rawById[item['id'] as int] = item;
      }
    }

    for (final chapter in archive.collection.chapters) {
      for (final hadith in chapter.hadiths) {
        final source = rawById[hadith.number]!;
        // النص والتخريج والدرجة منقولة حرفيًا.
        expect(hadith.text, source['text']);
        expect(hadith.sourceId, '${source['id']}');
        expect(hadith.sourceName, 'HadeethEnc.com');
        expect(hadith.attribution, source['attribution']);
        expect(hadith.grade?.label, source['grade']);
        expect(hadith.grade?.sourceName, 'HadeethEnc.com');
        expect(hadith.grade?.sourceUrl, 'https://hadeethenc.com');
        expect(hadith.hasGrade, isTrue);
        expect(hadith.hasSourceId, isTrue);
      }
    }
  });

  test('rejects a language mismatch and a non-HadeethEnc source', () {
    final raw = _readArchive('ar');
    expect(
      () => HadeethEncArchiveDecoder.decode(
        jsonEncode(raw),
        collection: _collectionRef(),
        expectedLanguage: HadithLanguage.english,
      ),
      throwsA(isA<HadeethEncDataException>()),
    );

    final tampered = Map<String, dynamic>.from(raw)..['source'] = 'Other.com';
    expect(
      () => HadeethEncArchiveDecoder.decode(
        jsonEncode(tampered),
        collection: _collectionRef(),
        expectedLanguage: HadithLanguage.arabic,
      ),
      throwsA(isA<HadeethEncDataException>()),
    );

    final insecure = Map<String, dynamic>.from(raw)
      ..['sourceUrl'] = 'http://hadeethenc.com';
    expect(
      () => HadeethEncArchiveDecoder.decode(
        jsonEncode(insecure),
        collection: _collectionRef(),
        expectedLanguage: HadithLanguage.arabic,
      ),
      throwsA(isA<HadeethEncDataException>()),
    );
  });

  test('rejects an unverified, quarantined or uncounted archive', () {
    for (final payload in [
      _minimalArchive(verified: false),
      _minimalArchive(verified: null),
      _minimalArchive(hadithCount: null),
      _minimalArchive(hadithCount: 2),
    ]) {
      expect(
        () => HadeethEncArchiveDecoder.decode(
          payload,
          collection: _collectionRef(),
          expectedLanguage: HadithLanguage.arabic,
        ),
        throwsA(isA<HadeethEncDataException>()),
      );
    }

    final quarantined = (jsonDecode(_minimalArchive()) as Map<String, dynamic>)
      ..['quarantined'] = true;
    expect(
      () => HadeethEncArchiveDecoder.decode(
        jsonEncode(quarantined),
        collection: _collectionRef(),
        expectedLanguage: HadithLanguage.arabic,
      ),
      throwsA(isA<HadeethEncDataException>()),
    );
  });

  test('a missing or blank grade is null, never inferred', () {
    for (final payload in [
      _minimalArchive(),
      _minimalArchive(grade: '  '),
      _minimalArchive(grade: null, attribution: '  '),
    ]) {
      final archive = HadeethEncArchiveDecoder.decode(
        payload,
        collection: _collectionRef(),
        expectedLanguage: HadithLanguage.arabic,
      );
      final hadith = archive.collection.chapters.single.hadiths.single;
      expect(hadith.grade, isNull);
      expect(hadith.hasGrade, isFalse);
      expect(hadith.attribution, isNull);
      expect(hadith.text, 'نص الحديث كما ورد');
    }
  });

  test('a documented grade is kept exactly as written', () {
    final archive = HadeethEncArchiveDecoder.decode(
      _minimalArchive(grade: 'حسن لغيره', attribution: 'رواه الترمذي'),
      collection: _collectionRef(),
      expectedLanguage: HadithLanguage.arabic,
    );
    final hadith = archive.collection.chapters.single.hadiths.single;
    expect(hadith.grade?.label, 'حسن لغيره');
    expect(hadith.grade?.sourceLabel, 'حسن لغيره');
    expect(hadith.attribution, 'رواه الترمذي');
  });

  test(
    'local search matches normalized text but returns it verbatim',
    () async {
      final service = HadithService();
      // «يُدْخِلُنِي» تُطبَّع إلى «يدخلني» للبحث فقط.
      final hits = await service.search(
        'يدخلني',
        language: HadithLanguage.arabic,
      );
      expect(hits, isNotEmpty);
      expect(hits.any((h) => h.text.contains('يُدْخِلُنِي')), isTrue);
      for (final hit in hits) {
        expect(hit.sourceId, isNotNull);
      }

      expect(
        await service.search('   ', language: HadithLanguage.arabic),
        isEmpty,
      );
    },
  );
}
