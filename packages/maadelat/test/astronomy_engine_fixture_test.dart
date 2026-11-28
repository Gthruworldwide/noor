/// Cross-checks the bundled 1900–2100 astronomy-engine snapshot.
library;

import 'dart:convert';
import 'dart:io';

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

const String _fixturePath = 'test/fixtures/astronomy_engine_1900_2100.json';

Map<String, dynamic> _fixture() =>
    jsonDecode(File(_fixturePath).readAsStringSync()) as Map<String, dynamic>;

double _number(dynamic value) => (value as num).toDouble();

/// Checks all 60 separation rows with the unchanged one-arcminute tolerance.
void main() {
  final fixture = _fixture();
  final tolerance =
      (fixture['tolerance'] as Map<String, dynamic>)['angularSeparationDeg']
          as num;

  test('fixture provenance, counts and tolerances are unchanged', () {
    final source = fixture['source'] as Map<String, dynamic>;
    expect(fixture['version'], 2);
    expect(source['library'], 'astronomy-engine');
    expect(source['version'], '2.1.19');
    expect(source['url'], 'https://github.com/cosinekitty/astronomy#readme');
    expect(tolerance.toDouble(), closeTo(1 / 60, 1e-12));
    expect((fixture['tolerance'] as Map<String, dynamic>)['eventSeconds'], 120);
    expect((fixture['positions'] as List<dynamic>).length, 756);
    expect((fixture['separations'] as List<dynamic>).length, 60);
    expect((fixture['events'] as List<dynamic>).length, 40);
    expect((fixture['riseSets'] as List<dynamic>).length, 80);
  });

  test('all 60 separations agree within 1/60 degree', () {
    final positions = <String, Map<String, dynamic>>{
      for (final entry in fixture['positions'] as List<dynamic>)
        '${entry['body']}|${entry['utc']}': entry as Map<String, dynamic>,
    };
    var worst = 0.0;
    for (final row in fixture['separations'] as List<dynamic>) {
      final separation = row as Map<String, dynamic>;
      final first = positions['${separation['first']}|${separation['utc']}']!;
      final second = positions['${separation['second']}|${separation['utc']}']!;
      final computed = angularSeparationDeg(
        _number(first['eclipticLongitudeDeg']),
        _number(first['eclipticLatitudeDeg']),
        _number(second['eclipticLongitudeDeg']),
        _number(second['eclipticLatitudeDeg']),
      );
      final difference = (computed - _number(separation['separationDeg']))
          .abs();
      if (difference > worst) worst = difference;
      expect(
        difference,
        lessThanOrEqualTo(tolerance.toDouble()),
        reason:
            '${separation['first']}/${separation['second']} '
            '${separation['utc']} differed by $difference deg',
      );
    }
    expect(worst, lessThanOrEqualTo(tolerance.toDouble()));
  });

  test('event and rise/set instants keep parseable UTC timestamps', () {
    for (final key in const <String>['events', 'riseSets']) {
      for (final row in fixture[key] as List<dynamic>) {
        final map = row as Map<String, dynamic>;
        for (final field in const <String>[
          'utc',
          'riseUtc',
          'transitUtc',
          'setUtc',
        ]) {
          final value = map[field];
          if (value == null) continue;
          expect(DateTime.tryParse(value as String), isNotNull);
        }
      }
    }
  });
}
