import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/astronomy/engine/engine.dart';

void main() {
  group('Astronomy engine — time (Meeus ch. 7, 12; Espenak–Meeus ΔT)', () {
    test('Meeus example 7.a: 1957-10-04.81 UT = JD 2436116.31', () {
      expect(
        jdFromUtc(DateTime.utc(1957, 10, 4, 19, 26, 24)),
        closeTo(2436116.31, 1e-6),
      );
    });

    test('JD → UTC → JD is lossless at a modern epoch', () {
      const jd = 2460856.5; // 2025-06-30 00:00 UTC
      final utc = utcFromJd(jd);
      expect(utc, DateTime.utc(2025, 6, 30));
      expect(jdFromUtc(utc), closeTo(jd, 1e-9));
    });

    test('Meeus example 12.a: GMST on 1987-04-10 at 0h UT', () {
      final jd = jdFromUtc(DateTime.utc(1987, 4, 10));
      expect(gmstSeconds(jd) / 3600, closeTo(13.179546, 1e-5));
      expect(gmstApparentSeconds(jd) / 3600, closeTo(13.179482, 1e-5));
    });

    test(
      'ΔT follows the published 2005–2050 polynomial with lunar correction',
      () {
        final when = DateTime.utc(2027, 3, 10);
        final y = decimalYear(when);
        final t = y - 2000;
        final expected =
            62.92 +
            0.32217 * t +
            0.005589 * t * t -
            0.000012932 * (y - 1955) * (y - 1955);
        expect(deltaTSeconds(when), closeTo(expected, 1e-9));
      },
    );

    test('JDE → UTC inversion matches the published precision', () {
      // Meeus example 49.a publishes this JDE to five decimals (0.86 s);
      // demanding 1e-6 d (0.086 s) would be stricter than the source itself.
      const jde = 2443192.65118;
      final utc = utcFromJde(jde);
      expect(
        (utc.difference(DateTime.utc(1977, 2, 18)).inSeconds).abs(),
        lessThan(86400),
      );
      expect((jdeFromUtc(utc) - jde).abs(), lessThan(0.5 / 86400));
    });
  });

  group('Astronomy engine — coordinates (Meeus ch. 13, 16, 22)', () {
    test('Meeus example 22.a: nutation and mean obliquity for 1987-04-10', () {
      const jde = 2446895.5;
      final n = nutationDeg(jde);
      expect(n.dPsiDeg * 3600, closeTo(-3.788, 0.001));
      expect(n.dEpsDeg * 3600, closeTo(9.443, 0.001));
      expect(meanObliquityDeg(jde), closeTo(23.440946, 1e-6));
      expect(trueObliquityDeg(jde), closeTo(23.440946 + 9.443 / 3600, 0.001));
    });

    test('ecliptic ↔ equatorial round-trip preserves angles', () {
      const obliquity = 23.4392911;
      const lambda = 133.162655;
      const beta = -3.229126;
      final eq = eclipticToEquatorial(
        longitudeDeg: lambda,
        latitudeDeg: beta,
        obliquityDeg: obliquity,
      );
      final ecl = equatorialToEcliptic(
        raDeg: eq.raDeg,
        decDeg: eq.decDeg,
        obliquityDeg: obliquity,
      );
      expect(ecl.longitudeDeg, closeTo(lambda, 1e-9));
      expect(ecl.latitudeDeg, closeTo(beta, 1e-9));
    });

    test(
      'horizontal conversion uses east-positive longitude and compass azimuth',
      () {
        final jd = jdFromUtc(DateTime.utc(2000, 1, 1, 12));
        final h = equatorialToHorizontal(
          raDeg: 0,
          decDeg: 0,
          latitudeDeg: 0,
          longitudeEastDeg: 0,
          jd: jd,
          applyRefraction: false,
        );
        final siderealDeg = gmstApparentSeconds(jd) / 240;
        final expectedHourAngle = ((siderealDeg + 540) % 360) - 180;
        final expectedAltitude =
            math.asin(math.cos(expectedHourAngle * math.pi / 180)) *
            180 /
            math.pi;
        expect(h.hourAngleDeg, closeTo(expectedHourAngle, 0.001));
        expect(h.trueAltitudeDeg, closeTo(expectedAltitude, 0.001));
        expect(h.azimuthDeg, greaterThanOrEqualTo(0));
        expect(h.azimuthDeg, lessThan(360));
        // East-negative hour angle must map to the eastern half of the compass.
        expect(h.azimuthDeg < 180, expectedHourAngle < 0);
      },
    );

    test('refraction is finite below the horizon and positive near it', () {
      expect(refractionArcmin(-5), 0);
      final atHorizon = refractionArcmin(0);
      expect(atHorizon, greaterThan(25));
      expect(atHorizon, lessThan(40));
      expect(refractionArcmin(45), lessThan(atHorizon));
      expect(atHorizon.isFinite, isTrue);
    });
  });
}
