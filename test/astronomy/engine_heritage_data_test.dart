import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/astronomy/engine/engine.dart';

void main() {
  group('Astronomy engine — deterministic Coptic calendar', () {
    test('Coptic New Year maps to the published Gregorian dates', () {
      final pairs = <MapEntry<DateTime, String>>[
        MapEntry(DateTime.utc(2025, 9, 11), '1742-1-1'),
        MapEntry(DateTime.utc(2026, 9, 11), '1743-1-1'),
        MapEntry(DateTime.utc(2027, 9, 12), '1744-1-1'),
        MapEntry(DateTime.utc(2028, 9, 11), '1745-1-1'),
      ];
      for (final pair in pairs) {
        final coptic = copticFromGregorian(pair.key);
        expect(coptic.toString(), pair.value);
        expect(gregorianFromCoptic(coptic), pair.key);
        expect(coptic.seasonAr, 'آخت');
      }
    });

    test('leap years have six epagomenal days; common years have five', () {
      // kiahk follows the documented Julian-style rule: the leap day belongs
      // to the Coptic year before the Julian leap year.
      expect(isCopticLeapYear(1743), isTrue);
      expect(isCopticLeapYear(1744), isFalse);
      final epagomenal = copticFromGregorian(DateTime.utc(2027, 9, 11));
      expect(epagomenal.toString(), '1743-13-6');
      expect(epagomenal.seasonAr, 'الأيام النسيئة');
      expect(
        gregorianFromCoptic(CopticDate(year: 1743, month: 13, day: 6)),
        DateTime.utc(2027, 9, 11),
      );
      expect(
        () => gregorianFromCoptic(CopticDate(year: 1744, month: 13, day: 6)),
        throwsA(isA<Exception>()),
      );
    });

    test('Gregorian ↔ Coptic round-trip is exact across four years', () {
      var date = DateTime.utc(2025, 9, 11);
      for (var i = 0; i < 1461; i++) {
        final coptic = copticFromGregorian(date);
        expect(gregorianFromCoptic(coptic), date, reason: '$date → $coptic');
        date = date.add(const Duration(days: 1));
      }
    });

    test('Sothic cycle progress stays in [0, 1) and wraps at 1461 years', () {
      expect(sothicCycleYears, 1461);
      expect(sothicCycleProgress(1), 0);
      expect(
        sothicCycleProgress(1744),
        closeTo(((1744 - 1) % 1461) / 1461, 1e-12),
      );
      expect(sothicCycleProgress(2919), lessThan(1));
    });
  });

  group('Astronomy engine — IAU constellation catalogue', () {
    late ConstellationCatalog catalog;

    setUpAll(() {
      catalog = ConstellationCatalog.fromJson(
        boundsJson: File('assets/astronomy/iau_constellation_bounds.json')
            .readAsStringSync(),
        namesJson: File('assets/astronomy/iau_constellation_names.json')
            .readAsStringSync(),
      );
    });

    test('contains exactly the 88 IAU constellations', () {
      expect(catalog.length, 88);
    });

    test('identifies stars by IAU constellation, never by zodiac sign', () {
      // Betelgeuse (Orion) and Sirius (Canis Major).
      expect(catalog.abbreviationAt(raDeg: 88.7929, decDeg: 7.4071), 'Ori');
      expect(catalog.abbreviationAt(raDeg: 101.287, decDeg: -16.716), 'CMa');
      expect(
        catalog.displayNameAt(raDeg: 88.7929, decDeg: 7.4071),
        contains('كوكبة'),
      );
    });

    test('assigns the celestial poles to Ursa Minor and Octans', () {
      expect(catalog.abbreviationAt(raDeg: 0, decDeg: 90), 'UMi');
      expect(catalog.abbreviationAt(raDeg: 0, decDeg: -90), 'Oct');
    });

    test('handles the RA = 0/360 seam and wrapped source polygons', () {
      expect(catalog.abbreviationAt(raDeg: 359.9, decDeg: 10), isNotNull);
      expect(catalog.abbreviationAt(raDeg: 0.1, decDeg: 10), isNotNull);
    });
  });
}
