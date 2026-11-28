import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/astronomy/engine/engine.dart';

void main() {
  group('Astronomy engine — Meeus worked examples', () {
    test('example 25.a: true solar longitude on 1992-10-13', () {
      expect(sunTrueLongitudeDegAtJde(2448908.5), closeTo(199.90987, 0.00001));
    });

    test('example 47.a: Moon position and parallax on 1992-04-12', () {
      final p = moonPositionAtJde(2448724.5, apparent: false);
      expect(p.eclipticLongitudeDeg, closeTo(133.162655, 0.00001));
      expect(p.eclipticLatitudeDeg, closeTo(-3.229126, 0.00001));
      expect(p.distanceKm, closeTo(368409.7, 0.1));
      expect(moonParallaxDeg(p.distanceKm), closeTo(0.991990, 0.000005));
      expect(
        moonPositionAtJde(2448724.5).eclipticLongitudeDeg,
        closeTo(133.167265, 0.00001),
      );
    });

    test('example 48.a: phase angle and illuminated fraction', () {
      final i = moonPhaseAngleDegFromEquatorial(
        moonRaDeg: 134.6885,
        moonDecDeg: 13.7684,
        moonDistanceKm: 368410,
        sunRaDeg: 20.6579,
        sunDecDeg: 8.6964,
        sunDistanceKm: 149971520,
      );
      expect(i, closeTo(69.0756, 0.0001));
      expect(moonIlluminatedFraction(i), closeTo(0.6786, 0.0001));
    });

    test('example 49.a/b: principal Moon phase instants', () {
      final newMoon = moonPhaseEventsInYear(1977).firstWhere(
        (e) => e.kind == MoonPhaseEventKind.newMoon && e.utc.month == 2,
      );
      final lastQuarter = moonPhaseEventsInYear(2044).firstWhere(
        (e) => e.kind == MoonPhaseEventKind.lastQuarter && e.utc.month == 1,
      );
      expect(newMoon.jde, closeTo(2443192.65118, 0.00005));
      expect(lastQuarter.jde, closeTo(2467636.49186, 0.00005));
    });

    test('example 15.a: Venus rise, transit and set at Boston', () {
      final times = riseSetTransitFromCoordinates(
        latitudeDeg: 42 + 20 / 60,
        longitudeEastDeg: -(71 + 5 / 60),
        deltaTSec: 56,
        standardAltitude: standardAltitudeDeg(SkyBodyId.venus),
        apparentSiderealSecondsAt0Ut: 11 * 3600 + 50 * 60 + 58.10,
        raDeg3: [
          (2 + 42 / 60 + 44 / 3600) * 15,
          (2 + 46 / 60 + 55 / 3600) * 15,
          (2 + 51 / 60 + 7 / 3600) * 15,
        ],
        decDeg3: [18 + 2 / 60, 18 + 26 / 60, 18 + 50 / 60],
      );
      expect(times.riseSeconds, isNotNull);
      expect(times.transitSeconds, isNotNull);
      expect(times.setSeconds, isNotNull);
      expect(times.riseSeconds! / 3600, closeTo(12.43, 0.15));
      expect(times.transitSeconds! / 3600, closeTo(19.69, 0.15));
      expect(times.setSeconds! / 3600, closeTo(2.9, 0.3));
    });

    test('a moonset after midnight is not wrapped onto the same UTC date', () {
      final date = DateTime.utc(1900, 1, 10);
      final times = riseSetTransitForUtcDate(
        utcDate: date,
        body: SkyBodyId.moon,
        latitudeDeg: 30.0444,
        longitudeEastDeg: 31.2357,
      );
      expect(times.riseUtc?.day, 10);
      expect(times.setUtc, isNull);
      final lunar = lunarDaySecondsAt(
        jd0: SkyEngine.julianDay(date),
        latitudeDeg: 30.0444,
        longitudeEastDeg: 31.2357,
      );
      expect(lunar.riseSeconds, isNotNull);
      expect(lunar.setSeconds, isNull);
    });
  });

  group('Astronomy engine — one-time JPL Horizons fixture', () {
    test('ecliptic-of-date positions agree within documented tolerances', () {
      final fixture = File('test/fixtures/horizons_2027-03-10.json')
          .readAsStringSync();
      final decoded = jsonDecode(fixture) as Map<String, dynamic>;
      final source = decoded['source'] as Map<String, dynamic>;
      final instant = DateTime.parse(decoded['epochUtc'] as String);
      final targets = decoded['targets'] as Map<String, dynamic>;

      expect(source['url'], 'https://ssd.jpl.nasa.gov/api/horizons.api');
      expect(DateTime.parse(source['fetchedAtUtc'] as String).year, 2026);
      for (final raw in source['rawFiles'] as List<dynamic>) {
        expect(File('test/fixtures/$raw').existsSync(), isTrue);
      }

      final engines = <String, GeocentricPosition Function(DateTime)>{
        'sun': sunPositionAtUtc,
        'moon': moonPositionAtUtc,
        'mars': (utc) => planetPositionAtUtc(SkyBodyId.mars, utc),
      };
      for (final entry in targets.entries) {
        final expected = entry.value as Map<String, dynamic>;
        final actual = engines[entry.key]!(instant);
        final expectedLongitude = expected['eclipticLongitudeDeg'] as double;
        final expectedLatitude = expected['eclipticLatitudeDeg'] as double;
        final longitudeDelta = _wrappedDelta(
          actual.eclipticLongitudeDeg,
          expectedLongitude,
        );
        final latitudeDelta = (actual.eclipticLatitudeDeg - expectedLatitude)
            .abs();
        expect(
          longitudeDelta,
          lessThan(0.002),
          reason: '${entry.key} ecliptic longitude',
        );
        expect(
          latitudeDelta,
          lessThan(0.002),
          reason: '${entry.key} ecliptic latitude',
        );
      }
    });
  });

  group('Astronomy engine — yearly computed events', () {
    test('equinoxes and solstices are four ordered UTC instants', () {
      final events = seasonEventsInYear(2027);
      expect(events, hasLength(4));
      expect(events.map((e) => e.kind).toSet(), SeasonEventKind.values.toSet());
      for (var i = 1; i < events.length; i++) {
        expect(events[i].jde, greaterThan(events[i - 1].jde));
      }
      final march = events.firstWhere(
        (e) => e.kind == SeasonEventKind.marchEquinox,
      );
      expect(march.utc.toIso8601String().substring(0, 10), '2027-03-20');
    });

    test(
      'planetary phenomena stay inside the requested year and use known kinds',
      () {
        final events = planetaryPhenomenaInYear(2027);
        expect(events, isNotEmpty);
        for (final event in events) {
          expect(event.utc.year, 2027);
          expect(event.jde, greaterThan(0));
          expect(PlanetaryPhenomenonKind.values, contains(event.kind));
          if (event.kind == PlanetaryPhenomenonKind.greatestElongationEast ||
              event.kind == PlanetaryPhenomenonKind.greatestElongationWest) {
            expect(event.elongationDeg, isNotNull);
            expect(event.elongationDeg!, greaterThanOrEqualTo(15));
            expect(event.elongationDeg!, lessThanOrEqualTo(48));
          }
        }
      },
    );

    test('planets facade rejects non-planetary bodies', () {
      expect(
        () => planetPositionAtUtc(SkyBodyId.sun, DateTime.utc(2027)),
        throwsArgumentError,
      );
    });
  });
}

double _wrappedDelta(double a, double b) {
  var d = (a - b) % 360;
  if (d > 180) d -= 360;
  if (d <= -180) d += 360;
  return d.abs();
}
