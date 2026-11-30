import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:noor/core/assets/asset_text_reader.dart';
import 'package:noor/core/index/master_index_repository.dart';

class _StringReader implements AssetTextReader {
  const _StringReader(this.text);

  final String text;

  @override
  Future<String> readString(String assetKey) async => text;
}

class _CountingReader implements AssetTextReader {
  _CountingReader(this._inner);

  final AssetTextReader _inner;
  int reads = 0;

  @override
  Future<String> readString(String assetKey) async {
    reads++;
    return _inner.readString(assetKey);
  }
}

void main() {
  group('MasterIndexRepository', () {
    // لا بديل صامت من القرص: الاختبارات تحقن القارئ صراحةً.
    late MasterIndexRepository repo;

    setUp(() {
      repo = MasterIndexRepository(reader: DirectoryAssetTextReader());
    });

    tearDown(() async {
      await repo.close();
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

    test('summary reflects a successful build', () async {
      await repo.ensureBuilt();
      final summary = await repo.summary();
      expect(summary, isNotNull);
      expect(summary!.status, IndexBuildStatus.ready);
      expect(summary.fingerprint, matches(RegExp(r'^[0-9a-f]{8}$')));
    });

    test('fingerprint is deterministic and content-dependent', () async {
      const first =
          '{"entries":[{"id":"a","category":"screen",'
          '"titleAr":"أول","routeTarget":"noor://index"}]}';
      const second =
          '{"entries":[{"id":"b","category":"screen",'
          '"titleAr":"ثانٍ","routeTarget":"noor://index"}]}';

      final a = MasterIndexRepository(reader: const _StringReader(first));
      final b = MasterIndexRepository(reader: const _StringReader(first));
      final c = MasterIndexRepository(reader: const _StringReader(second));
      addTearDown(() async {
        await a.close();
        await b.close();
        await c.close();
      });

      await a.ensureBuilt();
      await b.ensureBuilt();
      await c.ensureBuilt();

      expect(a.fingerprint, b.fingerprint);
      expect(a.fingerprint, isNot(c.fingerprint));
      expect(a.computeFingerprint(), a.fingerprint);
    });

    test('concurrent ensureBuilt shares one build', () async {
      final counting = _CountingReader(DirectoryAssetTextReader());
      final concurrent = MasterIndexRepository(reader: counting);
      addTearDown(() async => concurrent.close());

      await Future.wait(<Future<void>>[
        concurrent.ensureBuilt(),
        concurrent.ensureBuilt(),
        concurrent.ensureBuilt(),
      ]);

      expect(counting.reads, 1);
      expect(concurrent.entries, isNotEmpty);
      expect(concurrent.state, isA<IndexReady>());
    });

    test('reopen after close rebuilds from a fresh stream', () async {
      await repo.ensureBuilt();
      final before = repo.entries.length;
      await repo.close();
      expect(repo.state, isA<IndexIdle>());
      final probe = repo.states.listen((_) {});
      expect(probe, isA<StreamSubscription<IndexBuildState>>());
      await probe.cancel();

      await repo.ensureBuilt();
      expect(repo.entries, hasLength(before));
      expect(repo.state, isA<IndexReady>());
    });

    test(
      'incomplete entries are rejected; all-invalid means failure',
      () async {
        const partial =
            '{"entries":['
            '{"id":"ok","category":"screen","titleAr":"صحيح","routeTarget":"noor://index"},'
            '{"id":"","category":"screen","titleAr":"بلا معرف","routeTarget":"noor://index"},'
            '{"id":"bad","category":"unknown","titleAr":"بلا تصنيف","routeTarget":"noor://index"}'
            ']}';

        final filtered = MasterIndexRepository(
          reader: const _StringReader(partial),
        );
        addTearDown(() async => filtered.close());
        await filtered.ensureBuilt();
        expect(filtered.entries, hasLength(1));
        expect(filtered.entries.single.id, 'ok');

        const allBad =
            '{"entries":[{"id":"","category":"screen",'
            '"titleAr":"ناقص","routeTarget":"noor://index"}]}';
        final failed = MasterIndexRepository(
          reader: const _StringReader(allBad),
        );
        addTearDown(() async => failed.close());
        await failed.ensureBuilt();
        expect(failed.state, isA<IndexFailed>());
        expect(failed.entries, isEmpty);
        expect(await failed.summary(), isNull);
      },
    );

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
      for (final e in repo.entries) {
        expect(e.routeTarget, startsWith('noor://'));
        expect(e.id, isNotEmpty);
      }
      final ids = repo.entries.map((e) => e.id).toList();
      expect(ids.toSet().length, equals(ids.length));
    });

    test(
      'Unified search accuracy in Arabic (hamza/tashkeel normalization)',
      () async {
        await repo.ensureBuilt();
        final hits = await repo.search((
          text: 'بَقَرَة',
          kinds: <IndexCategory>{IndexCategory.quran},
          limit: 20,
        ));
        expect(hits, isNotEmpty);
        expect(hits.first.recordId, equals('quran:2'));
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
