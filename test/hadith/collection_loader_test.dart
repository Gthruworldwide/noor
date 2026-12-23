import 'package:flutter_test/flutter_test.dart';

import 'package:noor/hadith/data/hadith_repository_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Hadith Repository Implementation', () {
    test('loadManifest reads collections.json', () async {
      final repo = HadithRepositoryImpl();
      final manifest = await repo.loadManifest();
      expect(manifest.sources, isNotEmpty);
      expect(manifest.collections, isNotEmpty);
    });

    test('loadManifest has grade glossary', () async {
      final repo = HadithRepositoryImpl();
      final manifest = await repo.loadManifest();
      expect(manifest.gradeGlossary, isNotEmpty);
    });
  });
}
