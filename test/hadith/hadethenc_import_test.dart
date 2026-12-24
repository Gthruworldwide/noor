/// اختبارات وحدة لأصول HadeethEnc المولّدة، وعرض المصدر/التخريج/الدرجة
/// الموثّقة فقط، وتفعيل الأرشيف المحلي الرسمي.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/features/settings/sources_screen.dart';
import 'package:noor/hadith/data/hadeethenc_archive_decoder.dart';
import 'package:noor/hadith/data/hadith_repository_impl.dart';
import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/presentation/hadith_card.dart';

Map<String, dynamic> _readJson(String path) {
  return jsonDecode(File(path).readAsStringSync(encoding: utf8))
      as Map<String, dynamic>;
}

Map<String, dynamic> _readArchive(String language) =>
    _readJson('assets/data/hadith/$language/hadeethenc.json');

Iterable<Map<String, dynamic>> _hadithsOf(Map<String, dynamic> archive) sync* {
  for (final rawChapter in archive['chapters'] as List<dynamic>) {
    final chapter = rawChapter as Map<String, dynamic>;
    for (final rawHadith in chapter['hadiths'] as List<dynamic>) {
      yield rawHadith as Map<String, dynamic>;
    }
  }
}

Map<String, dynamic> _hadithById(Map<String, dynamic> archive, int id) {
  return _hadithsOf(archive).firstWhere((item) => item['id'] == id);
}

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

HadithEntry _entry({
  HadithLanguage language = HadithLanguage.arabic,
  String? sourceName,
  String? attribution,
  HadithGrade? grade,
}) => HadithEntry(
  collectionId: 'hadeethenc',
  chapterNumber: 4,
  chapterTitle: language == HadithLanguage.english
      ? 'Jurisprudence and Juristic Principles'
      : 'الفقه وأصوله',
  number: 123,
  text: language == HadithLanguage.english
      ? 'Verily actions are but by intentions.'
      : 'إنما الأعمال بالنيات',
  language: language,
  sourceUrl: 'https://hadeethenc.com',
  sourceName: sourceName,
  attribution: attribution,
  grade: grade,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HadeethEnc generated archive integrity', () {
    test('manifest records the verified source and collection', () {
      final manifest = _readJson('assets/data/hadith/collections.json');
      final source = (manifest['sources'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .firstWhere((item) => item['id'] == 'hadeethenc');
      expect(source['name'], 'HadeethEnc.com');
      expect(source['source'], 'HadeethEnc.com');
      expect(source['verified'], isTrue);
      expect(source['url'], startsWith('https://'));
      expect(source['datasetUrl'], startsWith('https://'));

      final collection = (manifest['collections'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .firstWhere((item) => item['id'] == 'hadeethenc');
      expect(collection['sourceId'], 'hadeethenc');
      expect(collection['source'], 'HadeethEnc.com');
      expect(collection['verified'], isTrue);
      expect(collection['arAsset'], 'assets/data/hadith/ar/hadeethenc.json');
      expect(collection['enAsset'], 'assets/data/hadith/en/hadeethenc.json');
      expect(collection['languages'], containsAll(<String>['ar', 'en']));

      // The corrupted Bukhari stub is quarantined and its files removed.
      final bukhari = (manifest['collections'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .firstWhere((item) => item['id'] == 'bukhari');
      expect(bukhari['verified'], isFalse);
      expect(bukhari['quarantined'], isTrue);
      expect(File('assets/data/hadith/ar/bukhari.json').existsSync(), isFalse);
      expect(File('assets/data/hadith/en/bukhari.json').existsSync(), isFalse);
      final bukhariSource = (manifest['sources'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .firstWhere((item) => item['id'] == 'bukhari');
      expect(bukhariSource['verified'], isFalse);
      expect(bukhariSource['quarantined'], isTrue);
    });

    test('Arabic archive contains every source hadith once, verbatim', () {
      final archive = _readArchive('ar');
      expect(archive['schemaVersion'], 1);
      expect(archive['source'], 'HadeethEnc.com');
      expect(archive['sourceUrl'], startsWith('https://'));
      expect(archive['verified'], isTrue);
      expect(archive['language'], 'ar');
      expect(archive['hadithCount'], 3582);
      expect(archive['categoryCount'], 493);
      expect(archive['categoryMappingCount'], 4896);
      expect(archive['chapterCount'], 8);
      expect(archive['unclassifiedCount'], 8);
      expect(archive['sourceSha256'], hasLength(64));

      final categories = (archive['categories'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(categories, hasLength(493));
      final categoryIds = categories.map((item) => item['id']).toSet();
      expect(categoryIds, hasLength(493));

      final seenIds = <int>{};
      var count = 0;
      var unclassified = 0;
      for (final chapter
          in (archive['chapters'] as List<dynamic>)
              .cast<Map<String, dynamic>>()) {
        expect((chapter['title'] as String).trim(), isNotEmpty);
        final chapterHadiths = chapter['hadiths'] as List<dynamic>;
        expect(chapterHadiths, isNotEmpty);
        expect(
          chapter['unclassified'],
          chapter['categoryId'] == null,
          reason: 'unclassified flag must match a null categoryId',
        );
        for (final raw in chapterHadiths) {
          final item = raw as Map<String, dynamic>;
          final id = item['id'] as int;
          expect(id, greaterThan(0));
          expect(seenIds.add(id), isTrue, reason: 'duplicate hadith id $id');
          expect((item['text'] as String).trim(), isNotEmpty);
          expect((item['grade'] as String).trim(), isNotEmpty);
          expect((item['attribution'] as String).trim(), isNotEmpty);
          expect((item['explanation'] as String).trim(), isNotEmpty);
          expect((item['searchText'] as String).trim(), isNotEmpty);
          expect(item['categoryIds'], isA<List<dynamic>>());
          for (final categoryId in item['categoryIds'] as List<dynamic>) {
            expect(categoryIds, contains(categoryId));
          }
          if (chapter['unclassified'] == true) {
            expect(item['categoryId'], isNull);
            expect(item['categoryIds'], isEmpty);
            unclassified++;
          } else {
            expect(item['categoryId'], isNotNull);
            expect(categoryIds, contains(item['categoryId']));
          }
          count++;
        }
      }

      expect(count, 3582);
      expect(seenIds, hasLength(3582));
      expect(unclassified, 8);
      final unclassifiedChapter = (archive['chapters'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .singleWhere((item) => item['unclassified'] == true);
      expect(unclassifiedChapter['title'], 'غير مصنّف');
      expect(
        (unclassifiedChapter['hadiths'] as List<dynamic>)
            .map((item) => (item as Map<String, dynamic>)['id'])
            .toSet(),
        <int>{65585, 65960, 65990, 66108, 66109, 66117, 66285, 66286},
      );
    });

    test('English archive copies source fields and preserves anomalies', () {
      final archive = _readArchive('en');
      expect(archive['schemaVersion'], 1);
      expect(archive['source'], 'HadeethEnc.com');
      expect(archive['verified'], isTrue);
      expect(archive['language'], 'en');
      expect(archive['hadithCount'], 2328);
      expect(archive['categoryCount'], 452);
      expect(archive['categoryMappingCount'], 3160);
      expect(archive['chapterCount'], 7);
      expect(archive['unclassifiedCount'], 0);
      expect(archive['sourceSha256'], hasLength(64));

      final seenIds = <int>{};
      for (final item in _hadithsOf(archive)) {
        expect(seenIds.add(item['id'] as int), isTrue);
        expect((item['text'] as String).trim(), isNotEmpty);
        expect((item['grade'] as String).trim(), isNotEmpty);
        expect((item['attribution'] as String).trim(), isNotEmpty);
        expect((item['searchText'] as String).trim(), isNotEmpty);
      }
      expect(seenIds, hasLength(2328));

      // Mixed-script source anomalies are preserved, never silently edited.
      expect(
        (_hadithById(archive, 5338)['text'] as String).startsWith('\u0650'),
        isTrue,
      );
      expect(
        (_hadithById(archive, 64642)['text'] as String).contains('\u0632'),
        isTrue,
      );
      expect(
        (_hadithById(archive, 3052)['title'] as String).contains('\u0648'),
        isTrue,
      );
      expect(
        (_hadithById(archive, 3876)['explanation'] as String).contains(
          '\u0648',
        ),
        isTrue,
      );
    });

    test(
      'repository manifest exposes HadeethEnc and loads the enabled archive',
      () async {
        final repo = HadithRepositoryImpl();
        final manifest = await repo.loadManifest();
        final source = manifest.sources.singleWhere(
          (item) => item.id == 'hadeethenc',
        );
        expect(source.name, 'HadeethEnc.com');
        expect(source.url, startsWith('https://'));
        final collection = manifest.collections.singleWhere(
          (item) => item.id == 'hadeethenc',
        );
        expect(collection.hadithCount, 3582);
        expect(collection.chapterCount, 8);
        expect(collection.supports(HadithLanguage.arabic), isTrue);
        expect(collection.supports(HadithLanguage.english), isTrue);
        // The unverified/quarantined Bukhari stub is not exposed at all.
        expect(
          manifest.collections.any((item) => item.id == 'bukhari'),
          isFalse,
        );
        expect(manifest.sources.any((item) => item.id == 'bukhari'), isFalse);
        expect(
          manifest.collections.every((item) => item.id == 'hadeethenc'),
          isTrue,
        );

        expect(kLocalHadithArchiveEnabled, isTrue);
        final ar = await repo.loadCollection(
          'hadeethenc',
          language: HadithLanguage.arabic,
        );
        expect(ar.language, HadithLanguage.arabic);
        expect(ar.source.name, 'HadeethEnc.com');
        expect(ar.collection.chapters, hasLength(8));
        expect(ar.collection.hadithCount, 3582);

        final en = await repo.loadCollection(
          'hadeethenc',
          language: HadithLanguage.english,
        );
        expect(en.language, HadithLanguage.english);
        expect(en.collection.hadithCount, 2328);

        await expectLater(
          repo.loadCollection('bukhari', language: HadithLanguage.arabic),
          throwsA(isA<HadeethEncDataException>()),
        );
      },
    );
  });

  group('HadithCard attribution display', () {
    testWidgets('shows nothing when grade and attribution are absent', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HadithCard(hadith: _entry(), onFavorite: () {}),
          ),
        ),
      );
      expect(find.textContaining('Sunnah.com'), findsNothing);
      expect(find.textContaining('المصدر:'), findsNothing);
      expect(find.textContaining('التخريج:'), findsNothing);
      expect(find.textContaining('الدرجة:'), findsNothing);
    });

    testWidgets('does not display a grade that lacks a documented source', (
      tester,
    ) async {
      final undocumented = HadithGrade(
        label: 'صحيح',
        gradedBy: '',
        sourceName: '',
        sourceUrl: '',
        sourceLabel: '',
      );
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HadithCard(
              hadith: _entry(grade: undocumented),
              onFavorite: () {},
            ),
          ),
        ),
      );
      expect(_entry(grade: undocumented).hasGrade, isFalse);
      expect(find.textContaining('الدرجة:'), findsNothing);
      expect(find.textContaining('صحيح'), findsNothing);

      final insecure = HadithGrade(
        label: 'صحيح',
        gradedBy: '',
        sourceName: 'HadeethEnc.com',
        sourceUrl: 'http://hadeethenc.com',
        sourceLabel: 'صحيح',
      );
      expect(_entry(grade: insecure).hasGrade, isFalse);
    });

    testWidgets('displays source, attribution and grade only when present', (
      tester,
    ) async {
      final grade = HadithGrade(
        label: 'صحيح',
        gradedBy: '',
        sourceName: 'HadeethEnc.com',
        sourceUrl: 'https://hadeethenc.com',
        sourceLabel: 'صحيح',
      );
      final entry = _entry(
        sourceName: 'HadeethEnc.com',
        attribution: 'رواه البخاري (1) ومسلم (2)',
        grade: grade,
      );
      expect(entry.hasSource, isTrue);
      expect(entry.hasAttribution, isTrue);
      expect(entry.hasGrade, isTrue);

      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HadithCard(hadith: entry, onFavorite: () {}),
          ),
        ),
      );
      expect(find.text('المصدر: HadeethEnc.com'), findsOneWidget);
      expect(find.text('التخريج: رواه البخاري (1) ومسلم (2)'), findsOneWidget);
      expect(find.text('الدرجة: صحيح — HadeethEnc.com'), findsOneWidget);
      expect(find.textContaining('Sunnah.com'), findsNothing);
    });

    testWidgets('uses English labels for an English entry', (tester) async {
      final entry = _entry(
        language: HadithLanguage.english,
        sourceName: 'HadeethEnc.com',
        attribution: 'Narrated by Al-Bukhari (1) and Muslim (2)',
        grade: HadithGrade(
          label: 'Sahih',
          gradedBy: '',
          sourceName: 'HadeethEnc.com',
          sourceUrl: 'https://hadeethenc.com',
          sourceLabel: 'Sahih',
        ),
      );
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: HadithCard(hadith: entry, onFavorite: () {}),
          ),
        ),
      );
      expect(find.text('Source: HadeethEnc.com'), findsOneWidget);
      expect(
        find.text('Attribution: Narrated by Al-Bukhari (1) and Muslim (2)'),
        findsOneWidget,
      );
      expect(find.text('Grade: Sahih — HadeethEnc.com'), findsOneWidget);
    });
  });

  testWidgets('sources screen documents HadeethEnc and IslamHouse', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const AppSourcesScreen()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('HadeethEnc.com'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('HadeethEnc.com'), findsOneWidget);
    expect(find.textContaining('https://hadeethenc.com'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('IslamHouse.com'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('IslamHouse.com'), findsOneWidget);
    expect(find.textContaining('https://islamhouse.com'), findsOneWidget);
  });
}
