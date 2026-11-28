/// Deterministic solution of Kepler's equation `M = E - e sin(E)`.
///
/// There is no elementary closed-form inverse for general eccentricity. Newton
/// iteration is used from a Meeus initial guess and Brent's bracketed method is
/// the guaranteed fallback near `e -> 1`. Both are taken from the pure-Dart
/// numerical core; no ephemeris package is involved.
library;

import 'dart:math' as math;

import 'root_finding.dart';

/// Method that produced a Kepler solution.
enum KeplerMethod {
  /// Converged Newton iteration.
  newton,

  /// Bracketed Brent fallback.
  brent,
}

/// One solution of Kepler's equation with convergence evidence.
class KeplerSolution {
  /// Creates a solution.
  const KeplerSolution({
    required this.eccentricAnomalyRad,
    required this.meanAnomalyRad,
    required this.eccentricity,
    required this.residual,
    required this.iterations,
    required this.method,
  });

  /// Eccentric anomaly `E` in radians, reduced to `-pi..pi`.
  final double eccentricAnomalyRad;

  /// Mean anomaly `M` used for the calculation, reduced to `-pi..pi`.
  final double meanAnomalyRad;

  /// Orbital eccentricity in `0 <= e < 1`.
  final double eccentricity;

  /// Residual `|M - (E - e sin E)|` in radians.
  final double residual;

  /// Total iterations across Newton and, if needed, Brent.
  final int iterations;

  /// Method that returned the final value.
  final KeplerMethod method;

  /// Plain-data representation for tests and reports.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'eccentricAnomalyRad': eccentricAnomalyRad,
    'meanAnomalyRad': meanAnomalyRad,
    'eccentricity': eccentricity,
    'residual': residual,
    'iterations': iterations,
    'method': method.name,
  };
}

double _wrapSignedPi(double value) {
  final tau = 2 * math.pi;
  final wrapped = ((value + math.pi) % tau + tau) % tau - math.pi;
  return wrapped == -0.0 ? 0.0 : wrapped;
}

/// Solves `M = E - e sin(E)` for `E` in `-pi..pi`.
///
/// Throws [ArgumentError] for non-finite inputs, negative eccentricity or
/// `e >= 1`; the parabolic case needs a different equation.
KeplerSolution keplerEccentricAnomaly({
  required double meanAnomalyRad,
  required double eccentricity,
  double tolerance = 1e-14,
  int maxIterations = 60,
}) {
  if (!meanAnomalyRad.isFinite) {
    throw ArgumentError.value(
      meanAnomalyRad,
      'meanAnomalyRad',
      'Must be finite',
    );
  }
  if (!eccentricity.isFinite || eccentricity < 0 || eccentricity >= 1) {
    throw ArgumentError.value(
      eccentricity,
      'eccentricity',
      'Must be finite and in 0 <= e < 1',
    );
  }
  if (tolerance <= 0) {
    throw ArgumentError.value(tolerance, 'tolerance', 'Must be positive');
  }
  if (maxIterations < 1) {
    throw ArgumentError.value(
      maxIterations,
      'maxIterations',
      'Must be positive',
    );
  }

  final mean = _wrapSignedPi(meanAnomalyRad);
  if (mean == 0 || eccentricity == 0) {
    return KeplerSolution(
      eccentricAnomalyRad: mean,
      meanAnomalyRad: mean,
      eccentricity: eccentricity,
      residual: 0,
      iterations: 0,
      method: KeplerMethod.newton,
    );
  }

  double residualOf(double E) => mean - (E - eccentricity * math.sin(E));
  final initialGuess = mean + eccentricity * math.sin(mean);
  final newton = newtonRoot(
    f: residualOf,
    derivative: (E) => 1 - eccentricity * math.cos(E),
    initialGuess: initialGuess,
    tolerance: tolerance,
    maxIterations: maxIterations,
  );
  if (newton.converged && newton.residual.abs() <= tolerance) {
    return KeplerSolution(
      eccentricAnomalyRad: newton.root,
      meanAnomalyRad: mean,
      eccentricity: eccentricity,
      residual: newton.residual.abs(),
      iterations: newton.iterations,
      method: KeplerMethod.newton,
    );
  }

  // f(-pi) <= 0 <= f(pi) for every admissible mean anomaly and eccentricity.
  final brent = brentRoot(
    f: residualOf,
    lower: -math.pi,
    upper: math.pi,
    tolerance: tolerance,
    maxIterations: maxIterations,
  );
  return KeplerSolution(
    eccentricAnomalyRad: brent.root,
    meanAnomalyRad: mean,
    eccentricity: eccentricity,
    residual: brent.residual.abs(),
    iterations: newton.iterations + brent.iterations,
    method: KeplerMethod.brent,
  );
}
