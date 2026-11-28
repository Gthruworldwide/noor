/// Exercises the executable catalogue through its public registry API.
library;

import 'dart:convert';

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

const Map<String, Map<String, num>> _samples = <String, Map<String, num>>{
  'astronomy.angular_separation': <String, num>{
    'ra1Deg': 0,
    'dec1Deg': 0,
    'ra2Deg': 90,
    'dec2Deg': 0,
  },
  'astronomy.greatest_elongation': <String, num>{'inferiorOrbitAu': 0.723},
  'astronomy.kepler_eccentric_anomaly': <String, num>{
    'meanAnomalyRad': 1.2,
    'eccentricity': 0.75,
  },
  'astronomy.kepler_series_approx': <String, num>{
    'meanAnomalyRad': 1.2,
    'eccentricity': 0.25,
  },
  'astronomy.longitude_aspect': <String, num>{
    'lambda1Deg': 100,
    'lambda2Deg': 10,
    'targetDeg': 90,
  },
  'astronomy.parabolic_peak': <String, num>{'left': 1, 'middle': 3, 'right': 1},
  'astronomy.synodic_period': <String, num>{
    'planetPeriodDays': 225,
    'earthPeriodDays': 365,
  },
  'egypt.civil_from_jd': <String, num>{'jd': 1772027.5},
  'egypt.jd_from_civil': <String, num>{
    'civilYear': 1,
    'civilMonth': 1,
    'civilDay': 1,
  },
  'egypt.sirius_heliacal_estimate': <String, num>{
    'year': 2026,
    'latitudeDeg': 30.0444,
    'longitudeDeg': 31.2357,
    'arcusVisionisDeg': 10,
  },
  'egypt.sothic_drift': <String, num>{
    'year': 2026,
    'latitudeDeg': 30.0444,
    'longitudeDeg': 31.2357,
  },
  'islamic.kaaba_distance': <String, num>{
    'latitudeDeg': 24.4709,
    'longitudeDeg': 39.6111,
  },
  'islamic.qibla_bearing': <String, num>{
    'latitudeDeg': 30.0444,
    'longitudeDeg': 31.2357,
  },
};

/// Verifies registry ordering, metadata, search and real execution.
void main() {
  final registry = FormulaRegistry.instance;

  test('every registered formula is documented and executable', () {
    final ids = registry.all.map((formula) => formula.id).toList();
    expect(ids, ids.toSet().toList(), reason: 'ids must be unique');
    expect(
      ids,
      ids.toList()..sort(),
      reason: 'all must be sorted by field then id',
    );

    for (final formula in registry.all) {
      expect(
        formula.id,
        matches(RegExp(r'^(astronomy|egypt|islamic)\.[a-z0-9_]+$')),
      );
      expect(formula.nameAr, isNotEmpty);
      expect(formula.nameEn, isNotEmpty);
      expect(formula.equation, isNotEmpty);
      expect(formula.inputs, isNotEmpty);
      expect(formula.outputs, isNotEmpty);
      expect(formula.reference, isNotEmpty);
      expect(formula.expectedAccuracy, isNotEmpty);
      expect(
        _samples.containsKey(formula.id),
        isTrue,
        reason: 'Missing executable sample for ${formula.id}',
      );

      final inputs = _samples[formula.id]!;
      final first = registry.evaluate(formula.id, inputs);
      final second = registry.evaluate(formula.id, inputs);
      expect(second, first, reason: '${formula.id} must be deterministic');
      expect(first.keys.toSet(), formula.outputs.map((o) => o.id).toSet());
      for (final value in first.values) {
        expect(value.toDouble().isFinite, isTrue);
      }
    }
  });

  test('search works in Arabic and English', () {
    expect(
      registry.search('قبلة').map((f) => f.id),
      contains('islamic.qibla_bearing'),
    );
    expect(
      registry.search('القبلة').map((f) => f.id),
      registry.search('قبلة').map((f) => f.id),
    );
    expect(
      registry.search('qibla').map((f) => f.id),
      contains('islamic.qibla_bearing'),
    );
    expect(
      registry.search('الكعبة').map((f) => f.id),
      contains('islamic.kaaba_distance'),
    );
    expect(registry.search('').length, registry.all.length);
    expect(registry.search('لا يوجدSuchThing'), isEmpty);
  });

  test('byField and toJson expose plain data only', () {
    for (final field in <String>['astronomy', 'egypt', 'islamic']) {
      final rows = registry.byField(field);
      expect(rows, isNotEmpty);
      expect(rows.every((formula) => formula.field == field), isTrue);
    }

    final rows = registry.toJson();
    expect(rows.length, registry.all.length);
    for (final row in rows) {
      expect(
        row.containsKey('evaluate'),
        isFalse,
        reason: 'functions must never be exported',
      );
      expect(
        row.keys,
        containsAll(<String>[
          'id',
          'nameAr',
          'nameEn',
          'field',
          'equation',
          'inputs',
          'outputs',
          'reference',
          'expectedAccuracy',
          'status',
          'errorBound',
          'errorBoundUnit',
          'measuredError',
          'validityRange',
          'method',
          'kind',
          'derivation',
        ]),
      );
    }
    expect(jsonDecode(jsonEncode(rows)), rows);
  });

  test('unknown ids and missing inputs fail explicitly', () {
    expect(
      () => registry.evaluate('astronomy.unknown', const <String, num>{}),
      throwsArgumentError,
    );
    expect(
      () => registry.evaluate(
        'astronomy.angular_separation',
        const <String, num>{'ra1Deg': 0},
      ),
      throwsArgumentError,
    );
  });
}
