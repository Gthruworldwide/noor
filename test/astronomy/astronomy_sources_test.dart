/// إسناد مصادر الفلك: روابط مشفّرة وتراخيص مضمّنة بلا أسرار.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/data/astronomy_sources.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تقرأ الأصول المضمّنة وتتحقق من التراخيص والروابط', () async {
    final catalog = await AstronomySourcesCatalog.load();
    expect(catalog.entries, isNotEmpty);
    for (final entry in catalog.entries) {
      expect(entry.id, isNotEmpty);
      expect(entry.titleAr, isNotEmpty);
      expect(entry.bodyAr, isNotEmpty);
      if (entry.url != null) {
        expect(entry.url, startsWith('https://'));
      }
    }
    expect(catalog.iauNotice, contains('BSD 3-Clause'));
    expect(catalog.iauNotice, contains('IAU'));
    expect(catalog.engineLicense, contains('MIT License'));
    expect(catalog.engineLicense, contains('astronomy-engine 2.1.19'));
    expect(catalog.engineLicense, contains('Don Cross'));
    expect(catalog.engineLicense, isNot(contains('ANTHROPIC_API_KEY')));
  });
}
