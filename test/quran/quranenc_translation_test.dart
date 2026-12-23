import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/core/arabic.dart';
import 'package:noor/core/quranenc_models.dart';
import 'package:noor/features/quran/quran_enc_card.dart';
import 'package:noor/services/quran_service.dart';

Map<String, dynamic> _readArchive() {
  final raw = File('assets/data/quran/quranenc_english_saheeh.json')
      .readAsStringSync(encoding: utf8);
  return jsonDecode(raw) as Map<String, dynamic>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuranEnc.com bundled translation integrity', () {
    test('asset metadata and 114 surahs / 6236 ayahs are preserved', () {
      final root = _readArchive();
      expect(root['schema_version'], 1);
      expect(root['source'], 'QuranEnc.com');
      expect(root['source_url'], 'https://quranenc.com');
      expect(root['translation_key'], 'english_saheeh');
      expect(root['title'], 'English Translation - Noor International Center');
      expect(root['version'], '1.1.2');
      expect(root['description'], 'Issued by Noor International Center.');
      expect(root['translator_name'], 'Issued by Noor International Center.');
      expect(root['language_code'], 'en');
      expect(root['direction'], 'ltr');
      expect(root['audio_path'], isNull);
      expect(root['ayah_count'], 6236);

      final bundle = QuranEncBundle.fromArchiveJson(root);
      expect(bundle.info.sourceName, 'QuranEnc.com');
      expect(bundle.info.sourceUrl, startsWith('https://'));
      expect(bundle.info.translationKey, 'english_saheeh');
      expect(bundle.info.version, '1.1.2');
      expect(bundle.info.title, root['title']);
      expect(bundle.info.translatorName, root['translator_name']);
      expect(
        bundle.info.translatorLabel,
        'Issued by Noor International Center.',
      );
      expect(bundle.info.isDocumented, isTrue);
      expect(bundle.ayahs, hasLength(6236));

      final rawSurahs = (root['surahs'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(rawSurahs, hasLength(114));
      final rawAyahs = <String, Map<String, dynamic>>{};
      for (final surah in rawSurahs) {
        final sn = surah['number'] as int;
        for (final rawAyah in surah['ayahs'] as List<dynamic>) {
          final ayah = rawAyah as Map<String, dynamic>;
          rawAyahs['$sn:${ayah['numberInSurah']}'] = ayah;
        }
      }
      expect(rawAyahs, hasLength(6236));

      var footnotesCount = 0;
      for (final ayah in bundle.ayahs) {
        final raw = rawAyahs[ayah.reference]!;
        // The displayed text/footnotes are copied verbatim from the source.
        expect(ayah.text, raw['text']);
        expect(ayah.footnotes, raw['footnotes']);
        expect(ayah.arabicText, raw['arabic_text']);
        // Search text is a separate normalized copy, never replacing text.
        expect(ayah.searchText, ArabicText.normalize(raw['text'] as String));
        expect(ayah.translationKey, 'english_saheeh');
        if (ayah.footnotes != null) footnotesCount++;
      }
      expect(footnotesCount, 1613);

      final first = bundle.ayahs.first;
      expect(first.reference, '1:1');
      expect(
        first.text,
        'In the name of Allāh,[2] the Entirely Merciful, the Especially '
        'Merciful.[3]',
      );
      expect(first.searchText, isNot(first.text));
      expect(first.footnotes, isNotNull);
      expect(first.arabicText, rawAyahs['1:1']!['arabic_text']);
      expect(first.arabicText, contains('بِسۡمِ'));

      // The constants used by the UI match the bundled archive.
      expect(
        QuranEncTranslationInfo.bundledEnglishKey,
        bundle.info.translationKey,
      );
      expect(QuranEncTranslationInfo.bundledEnglishTitle, bundle.info.title);
      expect(
        QuranEncTranslationInfo.bundledEnglishVersion,
        bundle.info.version,
      );
      expect(
        QuranEncTranslationInfo.bundledEnglishTranslator,
        bundle.info.translatorName,
      );
    });

    test('parser rejects incomplete or unversioned archives', () {
      final root = _readArchive();
      final short = Map<String, dynamic>.from(root)
        ..['surahs'] = (root['surahs'] as List<dynamic>).take(113).toList();
      expect(
        () => QuranEncBundle.fromArchiveJson(short),
        throwsFormatException,
      );

      final noVersion = Map<String, dynamic>.from(root)..['version'] = '';
      expect(
        () => QuranEncBundle.fromArchiveJson(noVersion),
        throwsFormatException,
      );

      final insecure = Map<String, dynamic>.from(root)
        ..['source_url'] = 'http://quranenc.com';
      expect(
        () => QuranEncBundle.fromArchiveJson(insecure),
        throwsFormatException,
      );
    });
  });

  group('QuranService QuranEnc access', () {
    test('returns verbatim passage with source and version metadata', () async {
      final root = _readArchive();
      final rawFirst =
          ((root['surahs'] as List<dynamic>).first
                  as Map<String, dynamic>)['ayahs']
              as List<dynamic>;
      final rawAyah = rawFirst.first as Map<String, dynamic>;

      final service = QuranService();
      final passage = await service.quranEncPassage(1, 1);
      expect(passage, isNotNull);
      expect(passage!.info.sourceName, 'QuranEnc.com');
      expect(passage.info.version, '1.1.2');
      expect(passage.info.translationKey, 'english_saheeh');
      expect(
        passage.info.translatorLabel,
        'Issued by Noor International Center.',
      );
      expect(passage.ayah.text, rawAyah['text']);
      expect(passage.ayah.footnotes, rawAyah['footnotes']);

      final info = await service.quranEncInfo();
      expect(info?.version, '1.1.2');

      expect(await service.quranEncAyah(1, 1), isNotNull);
      expect(await service.quranEncPassage(1, 999), isNull);
      expect(await service.quranEncPassage(999, 1), isNull);
    });
  });

  group('QuranEncTranslationCard display', () {
    testWidgets('shows source, title, version, translator and verbatim text', (
      tester,
    ) async {
      final root = _readArchive();
      final bundle = QuranEncBundle.fromArchiveJson(root);
      final passage = QuranEncPassage(
        info: bundle.info,
        ayah: bundle.ayahs.firstWhere((a) => a.reference == '1:1'),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: QuranEncTranslationCard(passage: passage),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الترجمة (QuranEnc.com)'), findsOneWidget);
      expect(
        find.text('العنوان: English Translation - Noor International Center'),
        findsOneWidget,
      );
      expect(find.text('المصدر: QuranEnc.com'), findsOneWidget);
      expect(
        find.text(
          'اسم المترجم/الجهة المُصدِرة: Issued by Noor International Center.',
        ),
        findsOneWidget,
      );
      expect(find.text('الإصدار: 1.1.2'), findsOneWidget);
      expect(find.text('مفتاح الترجمة: english_saheeh'), findsOneWidget);

      final selectableTexts = tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .map((widget) => widget.data)
          .toList();
      expect(selectableTexts, contains(passage.ayah.text));
      expect(selectableTexts, contains(passage.ayah.footnotes));
      expect(selectableTexts, isNot(contains(passage.ayah.searchText)));
    });
  });
}
