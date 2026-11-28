import 'package:test/test.dart';
import 'package:noor_sky/noor_sky.dart';

void main() {
  group('IAU constellations', () {
    final catalog = ConstellationCatalog.standard();

    test('embedded catalog has all 88 IAU constellations', () {
      expect(catalog.length, 88);
    });

    test('Orion, the poles and the RA seam resolve', () {
      expect(catalog.abbreviationAt(raDeg: 83, decDeg: 7), 'Ori');
      expect(catalog.abbreviationAt(raDeg: 0, decDeg: 90), 'UMi');
      expect(catalog.abbreviationAt(raDeg: 120, decDeg: -90), 'Oct');
      expect(
        catalog.abbreviationAt(raDeg: 0, decDeg: 0),
        catalog.abbreviationAt(raDeg: 360, decDeg: 0),
      );
    });

    test('display strings say constellation, never a zodiac sign', () {
      final label = catalog.displayNameAt(raDeg: 83, decDeg: 7);
      expect(label, contains('كوكبة'));
      expect(label, contains('Ori'));
      expect(label, isNot(contains('برج')));
    });
  });
}
