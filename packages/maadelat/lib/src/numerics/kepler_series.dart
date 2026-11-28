/// Third-order Lagrange inversion series for Kepler's elliptic equation.
///
/// This is a mathematical approximation, not a fit to observations. Its domain
/// is deliberately limited to `0 <= e <= 0.3`; an approximation intended for
/// runtime use must first pass the dev-time proposal gate in
/// `lib/src/proposal_review.dart`.
library;

import 'dart:math' as math;

/// Coefficients of `e sin M`, `e² sin 2M`, `e³ sin 3M`, `e³ sin M`.
const List<double> kKeplerSeriesCoefficients = <double>[1, 0.5, 0.375, -0.125];

/// Evaluates the third-order series at mean anomaly [meanAnomalyRad].
double keplerSeriesEstimate({
  required double meanAnomalyRad,
  required double eccentricity,
  List<double> coefficients = kKeplerSeriesCoefficients,
}) {
  if (coefficients.length != kKeplerSeriesCoefficients.length) {
    throw ArgumentError.value(
      coefficients,
      'coefficients',
      'Expected four Kepler series coefficients',
    );
  }
  if (!meanAnomalyRad.isFinite) {
    throw ArgumentError.value(
      meanAnomalyRad,
      'meanAnomalyRad',
      'Must be finite',
    );
  }
  if (eccentricity < 0 || eccentricity > 0.3) {
    throw ArgumentError.value(
      eccentricity,
      'eccentricity',
      'This series is only valid for 0 <= e <= 0.3',
    );
  }
  final tau = 2 * math.pi;
  final mean = ((meanAnomalyRad + math.pi) % tau + tau) % tau - math.pi;
  final e = eccentricity;
  return mean +
      coefficients[0] * e * math.sin(mean) +
      coefficients[1] * e * e * math.sin(2 * mean) +
      coefficients[2] * e * e * e * math.sin(3 * mean) +
      coefficients[3] * e * e * e * math.sin(mean);
}
