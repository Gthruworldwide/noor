import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/data/egyptian_heritage_catalog.dart';
import 'package:noor/astronomy/models/education_models.dart';

void main() {
  final raw = File(EgyptianHeritageCatalog.assetPath).readAsStringSync();

  group('egyptian_heritage.json', () {
    late EgyptianHeritageCatalog catalog;

    setUpAll(() {
      catalog = EgyptianHeritageCatalog.fromJson(raw);
    });

    test('يحمل الوسوم الثلاثة فقط ويغطي الموضوعات المطلوبة', () {
      expect(catalog.retrieved, '2026-11-28');
      final usedLabels = catalog.entries
          .map((e) => educationKindAr(e.kind))
          .toSet();
      expect(usedLabels.length, 3);
      for (final label in EgyptianHeritageCatalog.allowedLabels) {
        expect(usedLabels, contains(label));
      }
      final ids = catalog.entries.map((e) => e.id).toSet();
      expect(
        ids,
        containsAll(<String>[
          'sirius-heliacal-rising',
          'sirius-nile-relation',
          'sothic-cycle',
          'decans',
          'temple-sky-ceilings',
          'pyramid-cardinal-orientation',
          'pyramid-orientation-methods',
          'sirius-flood-causation-claim',
        ]),
      );
      expect(
        catalog.entriesFor(EducationClaimKind.verifiedScience),
        isNotEmpty,
      );
      expect(
        catalog.entriesFor(EducationClaimKind.historicalInterpretation),
        isNotEmpty,
      );
      final unverified = catalog.entriesFor(EducationClaimKind.unverifiedClaim);
      expect(unverified, hasLength(1));
      expect(
        unverified.single.bodyAr.startsWith(
          EgyptianHeritageCatalog.unverifiedPrefix,
        ),
        isTrue,
      );
    });

    test('كل معلومة موثّقة لها مصادر HTTPS بتاريخ لقطة', () {
      for (final source in catalog.sources) {
        expect(source.url, startsWith('https://'));
        expect(Uri.tryParse(source.url), isNotNull);
        expect(source.retrieved, '2026-11-28');
        expect(source.publisher, isNotEmpty);
      }
      for (final entry in catalog.entries) {
        final sources = catalog.sourcesOf(entry);
        if (entry.kind == EducationClaimKind.unverifiedClaim) {
          expect(entry.sourceIds, isNotEmpty);
        } else {
          expect(sources, isNotEmpty, reason: entry.id);
        }
        expect(sources.length, entry.sourceIds.length, reason: entry.id);
      }
    });

    test('لا ادعاءات شخصية أو تنجيمية في النص', () {
      for (final entry in catalog.entries) {
        final texts = <String>[
          entry.titleAr,
          entry.bodyAr,
          ...entry.highlights,
        ];
        for (final text in texts) {
          for (final phrase in EgyptianHeritageCatalog.forbiddenPhrases) {
            expect(
              text.contains(phrase),
              isFalse,
              reason: '$phrase في ${entry.id}',
            );
          }
        }
      }
    });

    test('يرفض وسمًا رابعًا أو مصدر HTTP', () {
      final withFourthLabel = jsonDecode(raw) as Map<String, dynamic>;
      (withFourthLabel['labels'] as List).add('وسم رابع');
      expect(
        () => EgyptianHeritageCatalog.fromJson(jsonEncode(withFourthLabel)),
        throwsFormatException,
      );

      final withHttp = jsonDecode(raw) as Map<String, dynamic>;
      ((withHttp['sources'] as List<dynamic>).first
              as Map<String, dynamic>)['url'] =
          'http://example.com/source';
      expect(
        () => EgyptianHeritageCatalog.fromJson(jsonEncode(withHttp)),
        throwsFormatException,
      );
    });

    test('يرفض مصدرًا غير موجود وادعاءً غير موثّق بلا عبارة التحذير', () {
      final withUnknownSource = jsonDecode(raw) as Map<String, dynamic>;
      ((withUnknownSource['entries'] as List<dynamic>).first
          as Map<String, dynamic>)['sourceIds'] = <String>[
        'not-a-source',
      ];
      expect(
        () => EgyptianHeritageCatalog.fromJson(jsonEncode(withUnknownSource)),
        throwsFormatException,
      );

      final unverifiedWithoutPrefix = jsonDecode(raw) as Map<String, dynamic>;
      ((unverifiedWithoutPrefix['entries'] as List<dynamic>).last
              as Map<String, dynamic>)['body'] =
          'الشعرى تسبب الفيضان';
      expect(
        () => EgyptianHeritageCatalog.fromJson(
          jsonEncode(unverifiedWithoutPrefix),
        ),
        throwsFormatException,
      );
    });
  });
}
