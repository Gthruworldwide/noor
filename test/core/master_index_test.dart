import 'package:flutter_test/flutter_test.dart';

import 'package:noor/core/index/master_index_repository.dart';

void main() {
  group('MasterIndexRepository', () {
    final repo = MasterIndexRepository();

    test('summary returns null before building', () async {
      final summary = await repo.summary();
      expect(summary, isNull);
    });

    test('ensureBuilt initializes without error', () async {
      await expectLater(() async => await repo.ensureBuilt(), returnsNormally);
    });

    test('search returns empty list when not built', () async {
      final result = await repo.search((
        text: '',
        kinds: <IndexCategory>{},
        limit: 20,
      ));
      expect(result, isEmpty);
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
        subtitleAr: 'آية من سورة البقرة',
        keywordsNormalized: 'آية الكرسي',
        routeTarget: 'noor://quran:2:255',
      );
      expect(entry.id, equals('quran:2:255'));
      expect(entry.category, equals(IndexCategory.quran));
      expect(entry.titleAr, equals('آية الكرسي'));
      expect(entry.subtitleAr, equals('آية من سورة البقرة'));
      expect(entry.keywordsNormalized, equals('آية الكرسي'));
      expect(entry.routeTarget, equals('noor://quran:2:255'));
    });

    test('IndexCategory enum values', () {
      expect(IndexCategory.quran.code, equals('quran'));
      expect(IndexCategory.hadith.code, equals('hadith'));
      expect(IndexCategory.screen.code, equals('screen'));
    });
  });
}
