/// Boundary-case tests for every executable tool in the formula catalogue.
library;

import 'dart:math' as math;

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

const Map<String, List<Map<String, num>>> _boundaries =
    <String, List<Map<String, num>>>{
      'astronomy.angular_separation': <Map<String, num>>[
        <String, num>{
          'ra1Deg': 0,
          'dec1Deg': -90,
          'ra2Deg': 360,
          'dec2Deg': -90,
        },
        <String, num>{'ra1Deg': 360, 'dec1Deg': 90, 'ra2Deg': 0, 'dec2Deg': 90},
      ],
      'astronomy.greatest_elongation': <Map<String, num>>[
        <String, num>{'inferiorOrbitAu': 0.001},
        <String, num>{'inferiorOrbitAu': 0.999, 'aEarthAu': 1},
      ],
      'astronomy.longitude_aspect': <Map<String, num>>[
        <String, num>{'lambda1Deg': 0, 'lambda2Deg': 360, 'targetDeg': 0},
        <String, num>{'lambda1Deg': 360, 'lambda2Deg': 0, 'targetDeg': 270},
      ],
      'astronomy.parabolic_peak': <Map<String, num>>[
        <String, num>{'left': 0, 'middle': 1, 'right': 0},
        <String, num>{'left': 1, 'middle': 0, 'right': 1},
      ],
      'astronomy.synodic_period': <Map<String, num>>[
        <String, num>{'planetPeriodDays': 0.001, 'earthPeriodDays': 1},
        <String, num>{'planetPeriodDays': 1e6, 'earthPeriodDays': 0.001},
      ],
      'astronomy.kepler_eccentric_anomaly': <Map<String, num>>[
        <String, num>{'meanAnomalyRad': -math.pi, 'eccentricity': 0},
        <String, num>{'meanAnomalyRad': math.pi, 'eccentricity': 0.99},
      ],
      'astronomy.kepler_series_approx': <Map<String, num>>[
        <String, num>{'meanAnomalyRad': -math.pi, 'eccentricity': 0},
        <String, num>{'meanAnomalyRad': math.pi, 'eccentricity': 0.3},
      ],
      'egypt.civil_from_jd': <Map<String, num>>[
        <String, num>{'jd': 1772027.5},
        <String, num>{'jd': 2451545.5},
      ],
      'egypt.jd_from_civil': <Map<String, num>>[
        <String, num>{'civilYear': 1, 'civilMonth': 1, 'civilDay': 1},
        <String, num>{'civilYear': 2100, 'civilMonth': 13, 'civilDay': 5},
      ],
      'egypt.sirius_heliacal_estimate': <Map<String, num>>[
        <String, num>{
          'year': 1,
          'latitudeDeg': 15,
          'longitudeDeg': -180,
          'arcusVisionisDeg': 3,
        },
        <String, num>{
          'year': 2100,
          'latitudeDeg': 50,
          'longitudeDeg': 180,
          'arcusVisionisDeg': 15,
        },
      ],
      'egypt.sothic_drift': <Map<String, num>>[
        <String, num>{'year': 140, 'latitudeDeg': 15, 'longitudeDeg': -180},
        <String, num>{'year': 2100, 'latitudeDeg': 50, 'longitudeDeg': 180},
      ],
      'islamic.kaaba_distance': <Map<String, num>>[
        <String, num>{'latitudeDeg': -90, 'longitudeDeg': -180},
        <String, num>{'latitudeDeg': 90, 'longitudeDeg': 180},
      ],
      'islamic.qibla_bearing': <Map<String, num>>[
        <String, num>{'latitudeDeg': -90, 'longitudeDeg': -180},
        <String, num>{'latitudeDeg': 90, 'longitudeDeg': 180},
      ],
    };

void main() {
  final registry = FormulaRegistry.instance;

  test('boundary cases are defined for every formula tool', () {
    expect(
      _boundaries.keys.toSet(),
      registry.all.map((formula) => formula.id).toSet(),
    );
  });

  for (final formula in registry.all) {
    test('${formula.id} evaluates its documented boundaries', () {
      final cases = _boundaries[formula.id]!;
      for (final inputs in cases) {
        final result = registry.evaluate(formula.id, inputs);
        expect(result.keys, formula.outputs.map((o) => o.id).toSet());
        for (final entry in result.entries) {
          expect(
            entry.value.toDouble().isFinite,
            isTrue,
            reason: '${entry.key} at $inputs',
          );
        }
        expect(
          registry.evaluate(formula.id, inputs),
          result,
          reason: 'boundary result must be deterministic',
        );
      }
    });

    test('${formula.id} rejects a missing required input', () {
      final incomplete = Map<String, num>.from(_boundaries[formula.id]!.first);
      incomplete.remove(formula.inputs.first.id);
      expect(
        () => registry.evaluate(formula.id, incomplete),
        throwsArgumentError,
      );
    });
  }
}
