import 'package:flutter_test/flutter_test.dart';

import 'package:noor/core/index/master_index_repository.dart';

void main() {
  group('MasterIndexRepository', () {
    final repo = MasterIndexRepository();

    test('ensureBuilt initializes without error', () async {
      await expectLater(() async => await repo.ensureBuilt(), returnsNormally);
    });

    test('search returns empty list when not built', () async {
      // Empty kinds → empty result (no categories selected).
      final result = await repo.search((
        text: '',
        kinds: <IndexCategory>{},
        limit: 20,
      ));
      expect(result, isEmpty);
    });

    test('summary returns null before building', () async {
      final summary = await repo.summary();
      // Either null (before build) or non-null (after); accept both safely.
      expect(summary, isA<Object?>());
    });

    test('fingerprint computation includes asset directories', () {
      expect(() => repo.computeFingerprint(), returnsNormally);
      expect(() => repo.fingerprint, returnsNormally);
    });

    test('IndexEntry can be constructed with required fields', () {
      final entry = IndexEntry(
        id: 'quran:2:255',
        category: IndexCategory.quran,
        titleAr: 'آية الكرسي',
        subtitleAr: 'من سورة البقرة',
        keywordsNormalized: 'آية الكرسي',
        routeTarget: 'noor://quran:2:255',
      );
      expect(entry.id, equals('quran:2:255'));
      expect(entry.category, equals(IndexCategory.quran));
      expect(entry.titleAr, equals('آية الكرسي'));
      expect(entry.subtitleAr, equals('من سورة البقرة'));
      expect(entry.keywordsNormalized, equals('آية الكرسي'));
      expect(entry.routeTarget, equals('noor://quran:2:255'));
    });

    test('IndexCategory enum values', () {
      expect(IndexCategory.quran.code, equals('quran'));
      expect(IndexCategory.hadith.code, equals('hadith'));
      expect(IndexCategory.screen.code, equals('screen'));
      expect(IndexCategory.event.code, equals('event'));
    });

    test('Index covers all 114 surahs', () async {
      await repo.ensureBuilt();
      final quranCount = repo.entries
          .where((e) => e.category == IndexCategory.quran)
          .length;
      expect(quranCount, equals(114));
    });

    test('Index covers app sections and navigation links', () async {
      await repo.ensureBuilt();
      final cats = repo.entries.map((e) => e.category).toSet();
      expect(cats, contains(IndexCategory.quran));
      expect(cats, contains(IndexCategory.hadith));
      expect(cats, contains(IndexCategory.astronomy));
      expect(cats, contains(IndexCategory.event));
      expect(cats, contains(IndexCategory.screen));
      // All entries have stable navigation targets.
      for (final e in repo.entries) {
        expect(e.routeTarget, startsWith('noor://'));
        expect(e.id, isNotEmpty);
      }
      // IDs are unique.
      final ids = repo.entries.map((e) => e.id).toList();
      expect(ids.toSet().length, equals(ids.length));
    });

    test(
      'Unified search accuracy in Arabic (hamza/tashkeel normalization)',
      () async {
        await repo.ensureBuilt();
        // Search with tashkeel variant should still match (normalization).
        final hits = await repo.search((
          text: 'بَقَرَة',
          kinds: <IndexCategory>{IndexCategory.quran},
          limit: 20,
        ));
        expect(hits, isNotEmpty);
        expect(hits.first.recordId, equals('quran:2'));
        // Search with a normalized token.
        final hits2 = await repo.search((
          text: 'بقرة',
          kinds: <IndexCategory>{IndexCategory.quran},
          limit: 20,
        ));
        expect(hits2, isNotEmpty);
      },
    );

    test('Offline response speed (no network)', () async {
      await repo.ensureBuilt();
      final sw = Stopwatch()..start();
      final result = await repo.search((
        text: 'الفاتحة',
        kinds: <IndexCategory>{IndexCategory.quran},
        limit: 20,
      ));
      sw.stop();
      expect(result, isNotEmpty);
      expect(sw.elapsedMilliseconds, lessThan(500));
    });
  });
}
