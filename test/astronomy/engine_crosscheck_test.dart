/// مقارنة الواجهة المحلية بلقطة تولّدها مكتبة astronomy-engine لمرة واحدة.
/// التحمّلات هنا هي حدود فشل الاختبار؛ لا تُوسَّع لتمرير اختبار فاشل.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/astronomy/engine/sky_engine.dart';

const String _fixturePath = 'test/fixtures/astronomy_engine_1900_2100.json';

double _wrappedDelta(double first, double second) {
  final delta = (first - second) % 360.0;
  return (delta > 180 ? delta - 360 : delta).abs();
}

void main() {
  late Map<String, dynamic> fixture;
  late Map<String, dynamic> source;
  late double positionToleranceDeg;
  late double separationToleranceDeg;
  late int timeToleranceSeconds;

  setUpAll(() {
    fixture = jsonDecode(
      File(_fixturePath).readAsStringSync(),
    ) as Map<String, dynamic>;
    source = fixture['source'] as Map<String, dynamic>;
    final tolerance = fixture['tolerance'] as Map<String, dynamic>;
    positionToleranceDeg = tolerance['eclipticPositionDeg'] as double;
    separationToleranceDeg = tolerance['angularSeparationDeg'] as double;
    timeToleranceSeconds = tolerance['eventSeconds'] as int;
  });

  test(
    'the checked-in fixture records library, version and generation date',
    () {
      expect(fixture['version'], 2);
      expect(source['library'], 'astronomy-engine');
      expect(source['version'], '2.1.19');
      expect(source['license'], 'MIT');
      expect(source['url'], 'https://github.com/cosinekitty/astronomy#readme');
      expect(DateTime.parse(source['generatedAtUtc'] as String).year, 2026);
      expect(source['generator'], contains('generate-fixtures.ts'));
      expect(positionToleranceDeg, 1 / 60);
      expect(separationToleranceDeg, 1 / 60);
      expect(timeToleranceSeconds, greaterThan(0));
      expect(timeToleranceSeconds, lessThanOrEqualTo(120));
      // Nine bodies × 21 years × 4 months.
      expect((fixture['positions'] as List).length, 756);
      expect((fixture['separations'] as List).length, 60);
      expect((fixture['events'] as List).length, greaterThanOrEqualTo(40));
      // Sun and Moon × four sites × five years × two months.
      expect((fixture['riseSets'] as List).length, 80);
    },
  );

  test('ecliptic-of-date positions agree within one arcminute (1900–2100)', () {
    for (final raw in fixture['positions'] as List<dynamic>) {
      final row = raw as Map<String, dynamic>;
      final body = SkyBodyId.fromWireId((row['body'] as String).toLowerCase());
      expect(body, isNotNull, reason: 'unknown body ${row['body']}');
      final actual = SkyEngine.bodyPosition(
        body!,
        DateTime.parse(row['utc'] as String),
      );
      final longitudeDelta = _wrappedDelta(
        actual.eclipticLongitudeDeg,
        row['eclipticLongitudeDeg'] as double,
      );
      final latitudeDelta =
          (actual.eclipticLatitudeDeg - (row['eclipticLatitudeDeg'] as double))
              .abs();
      expect(
        longitudeDelta,
        lessThan(positionToleranceDeg),
        reason: '${row['body']} ${row['utc']} longitude',
      );
      expect(
        latitudeDelta,
        lessThan(positionToleranceDeg),
        reason: '${row['body']} ${row['utc']} latitude',
      );
    }
  });

  test('angular separations and elongations agree within one arcminute', () {
    for (final raw in fixture['separations'] as List<dynamic>) {
      final row = raw as Map<String, dynamic>;
      final first = SkyBodyId.fromWireId(
        (row['first'] as String).toLowerCase(),
      );
      final second = SkyBodyId.fromWireId(
        (row['second'] as String).toLowerCase(),
      );
      expect(first, isNotNull, reason: 'unknown body ${row['first']}');
      expect(second, isNotNull, reason: 'unknown body ${row['second']}');
      final utc = DateTime.parse(row['utc'] as String);
      final expected = row['separationDeg'] as double;
      final actual = SkyEngine.angularSeparationDeg(first!, second!, utc);
      expect(
        (actual - expected).abs(),
        lessThan(separationToleranceDeg),
        reason: '${row['first']}/${row['second']} ${row['utc']}',
      );
      if (first == SkyBodyId.sun) {
        expect(
          SkyEngine.elongationDeg(second, utc),
          closeTo(actual, 1e-9),
          reason: 'elongation must reuse the facade separation ${row['utc']}',
        );
      }
    }
  });

  test(
    'moon phases and seasons agree within the documented time tolerance',
    () {
      final cachedYears = <int, List<MoonPhaseEvent>>{};
      final cachedSeasons = <int, List<SeasonEvent>>{};
      for (final raw in fixture['events'] as List<dynamic>) {
        final row = raw as Map<String, dynamic>;
        final year = row['year'] as int;
        final expected = DateTime.parse(row['utc'] as String);
        final DateTime actual;
        switch (row['kind'] as String) {
          case 'moonPhase':
            final kind = MoonPhaseEventKind.values.byName(
              row['name'] as String,
            );
            final events = cachedYears.putIfAbsent(
              year,
              () => SkyEngine.moonPhaseTimes(year),
            );
            final candidates =
                events.where((event) => event.kind == kind).toList()..sort(
                  (a, b) => a.utc
                      .difference(expected)
                      .abs()
                      .compareTo(b.utc.difference(expected).abs()),
                );
            actual = candidates.first.utc;
          case 'season':
            final kind = SeasonEventKind.values.byName(row['name'] as String);
            final events = cachedSeasons.putIfAbsent(
              year,
              () => SkyEngine.equinoxesAndSolstices(year),
            );
            actual = events.firstWhere((event) => event.kind == kind).utc;
          default:
            fail('unknown fixture event ${row['kind']}');
        }
        expect(
          actual.difference(expected).abs().inSeconds,
          lessThanOrEqualTo(timeToleranceSeconds),
          reason: '${row['kind']} ${row['name']} $year',
        );
      }
    },
  );

  test(
    'Sun/Moon rise, transit and set agree within two minutes at four sites',
    () {
      for (final raw in fixture['riseSets'] as List<dynamic>) {
        final row = raw as Map<String, dynamic>;
        final date = DateTime.parse(row['utc'] as String);
        final body = switch (row['body'] as String) {
          'Sun' => SkyBodyId.sun,
          'Moon' => SkyBodyId.moon,
          _ => fail('unknown fixture body ${row['body']}'),
        };
        final site = row['location'] as String;
        final actual = SkyEngine.riseSetTransit(
          utcDate: date,
          body: body,
          latitudeDeg: row['latitudeDeg'] as double,
          longitudeEastDeg: row['longitudeEastDeg'] as double,
        );
        for (final key in const ['riseUtc', 'transitUtc', 'setUtc']) {
          final expectedText = row[key] as String?;
          final actualValue = switch (key) {
            'riseUtc' => actual.riseUtc,
            'transitUtc' => actual.transitUtc,
            _ => actual.setUtc,
          };
          if (expectedText == null) {
            expect(actualValue, isNull, reason: '$site $body $key $date');
            continue;
          }
          expect(actualValue, isNotNull, reason: '$site $body $key $date');
          expect(
            actualValue!
                .difference(DateTime.parse(expectedText))
                .abs()
                .inSeconds,
            lessThanOrEqualTo(timeToleranceSeconds),
            reason: '$site $body $key $date',
          );
        }
      }
    },
  );
}
