/// مقارنة المحرك المحلي بلقطة تولّدها مكتبة astronomy-engine لمرة واحدة.
/// التحمّلات هنا هي حدود فشل الاختبار؛ لا تُوسَّع لتمرير اختبار فاشل.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/astronomy/engine/engine.dart';

const String _fixturePath = 'test/fixtures/astronomy_engine_1900_2100.json';

GeocentricPosition _positionAt(SkyBodyId body, DateTime utc) => switch (body) {
  SkyBodyId.sun => sunPositionAtUtc(utc),
  SkyBodyId.moon => moonPositionAtUtc(utc),
  _ => planetPositionAtUtc(body, utc),
};

double _wrappedDelta(double first, double second) {
  final delta = (first - second) % 360.0;
  return (delta > 180 ? delta - 360 : delta).abs();
}

void main() {
  late Map<String, dynamic> fixture;
  late Map<String, dynamic> source;
  late double positionToleranceDeg;
  late int timeToleranceSeconds;

  setUpAll(() {
    fixture = jsonDecode(
      File(_fixturePath).readAsStringSync(),
    ) as Map<String, dynamic>;
    source = fixture['source'] as Map<String, dynamic>;
    final tolerance = fixture['tolerance'] as Map<String, dynamic>;
    positionToleranceDeg = tolerance['eclipticPositionDeg'] as double;
    timeToleranceSeconds = tolerance['eventSeconds'] as int;
  });

  test(
    'the checked-in fixture records library, version and generation date',
    () {
      expect(fixture['version'], 1);
      expect(source['library'], 'astronomy-engine');
      expect(source['version'], '2.1.19');
      expect(source['license'], 'MIT');
      expect(source['url'], 'https://github.com/cosinekitty/astronomy#readme');
      expect(DateTime.parse(source['generatedAtUtc'] as String).year, 2026);
      expect(source['generator'], contains('generate-fixtures.ts'));
      expect(positionToleranceDeg, 1 / 60);
      expect(timeToleranceSeconds, greaterThan(0));
      expect(timeToleranceSeconds, lessThanOrEqualTo(120));
      expect((fixture['positions'] as List).length, greaterThanOrEqualTo(500));
      expect((fixture['events'] as List).length, greaterThanOrEqualTo(40));
      expect((fixture['riseSets'] as List).length, greaterThanOrEqualTo(10));
    },
  );

  test('ecliptic-of-date positions agree within one arcminute (1900–2100)', () {
    for (final raw in fixture['positions'] as List<dynamic>) {
      final row = raw as Map<String, dynamic>;
      final body = SkyBodyId.fromWireId((row['body'] as String).toLowerCase());
      expect(body, isNotNull, reason: 'unknown body ${row['body']}');
      final actual = _positionAt(body!, DateTime.parse(row['utc'] as String));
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
              () => moonPhaseEventsInYear(year),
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
              () => seasonEventsInYear(year),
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

  test('Cairo sunrise, transit and sunset agree within two minutes', () {
    for (final raw in fixture['riseSets'] as List<dynamic>) {
      final row = raw as Map<String, dynamic>;
      final date = DateTime.parse(row['utc'] as String);
      final actual = riseSetTransitForUtcDate(
        utcDate: date,
        body: SkyBodyId.sun,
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
          expect(actualValue, isNull, reason: '$key $date');
          continue;
        }
        expect(actualValue, isNotNull, reason: '$key $date');
        expect(
          actualValue!.difference(DateTime.parse(expectedText)).abs().inSeconds,
          lessThanOrEqualTo(timeToleranceSeconds),
          reason: '$key $date',
        );
      }
    }
  });
}
