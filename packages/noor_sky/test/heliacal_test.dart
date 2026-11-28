import 'package:test/test.dart';
import 'package:noor_sky/noor_sky.dart';

void main() {
  group('Sirius heliacal rising', () {
    test('J2000 astrometry is the documented SIMBAD values', () {
      final s = siriusEquatorialAtEpoch(epoch: 2000.0);
      expect(s.raDeg, closeTo(siriusRaJ2000Hours * 15, 1e-6));
      expect(s.decDeg, closeTo(siriusDecJ2000Deg, 1e-6));
    });

    test('proper motion and precession move the star over a century', () {
      final a = siriusEquatorialAtEpoch(epoch: 1900.0);
      final b = siriusEquatorialAtEpoch(epoch: 2000.0);
      expect((a.raDeg - b.raDeg).abs(), greaterThan(0.5));
      expect((a.decDeg - b.decDeg).abs(), greaterThan(0.1));
    });

    test('Cairo estimate is deterministic and respects the criterion', () {
      final first = siriusHeliacalRising(
        year: 2026,
        latitudeDeg: cairoLatitudeDeg,
      );
      final second = siriusHeliacalRising(
        year: 2026,
        latitudeDeg: cairoLatitudeDeg,
      );
      expect(first, isNotNull);
      expect(second?.toJson(), first?.toJson());
      expect(first!.dateUtc.year, 2026);
      expect(first.dateUtc.month, inInclusiveRange(6, 10));
      expect(
        first.sunAltitudeDeg,
        lessThanOrEqualTo(
          HeliacalCriterion.gautschyLowerEgypt.sunAltitudeMaxDeg,
        ),
      );
      expect(
        first.starAltitudeDeg,
        greaterThanOrEqualTo(
          HeliacalCriterion.gautschyLowerEgypt.starAltitudeMinDeg,
        ),
      );
      expect(first.noteAr, contains('تقدير تعليمي'));
    });

    test('rejects latitudes outside the Nile-valley criterion', () {
      expect(
        () => siriusHeliacalRising(year: 2026, latitudeDeg: 60),
        throwsArgumentError,
      );
    });
  });
}
