/// Lagrange, Chebyshev and natural cubic-spline interpolation.
///
/// Reference: Burden & Faires, *Numerical Analysis*, 9th ed., ch. 3; Trefethen,
/// *Approximation Theory and Approximation Practice*, ch. 2. All three methods
/// are pure functions of their samples and never extrapolate silently without
/// an explicit flag.
library;

import 'dart:math' as math;

import 'least_squares.dart';

/// Lagrange interpolation through distinct nodes.
///
/// Throws [ArgumentError] for mismatched arrays, duplicate nodes or an empty
/// set. The returned polynomial is exact for samples produced by a polynomial
/// of degree `xs.length - 1`, up to floating-point rounding.
double lagrangeInterpolate(
  List<double> xs,
  List<double> ys,
  double x, {
  bool allowExtrapolation = false,
}) {
  if (xs.isEmpty || xs.length != ys.length) {
    throw ArgumentError('xs and ys must have the same non-zero length');
  }
  if (!allowExtrapolation &&
      (x < xs.reduce(math.min) || x > xs.reduce(math.max))) {
    throw ArgumentError.value(x, 'x', 'Outside the interpolation domain');
  }
  var total = 0.0;
  for (var i = 0; i < xs.length; i++) {
    var term = ys[i];
    for (var j = 0; j < xs.length; j++) {
      if (i == j) continue;
      final denominator = xs[i] - xs[j];
      if (denominator == 0) {
        throw ArgumentError.value(xs[i], 'xs', 'Duplicate interpolation node');
      }
      term *= (x - xs[j]) / denominator;
    }
    total += term;
  }
  return total;
}

/// Chebyshev approximation on `x in [-1, 1]`.
class ChebyshevApproximation {
  /// Creates an approximation from coefficients of `T_0..T_n`.
  const ChebyshevApproximation(this.coefficients);

  /// Coefficients in ascending Chebyshev order.
  final List<double> coefficients;

  /// Degree of the approximation.
  int get degree => coefficients.length - 1;

  /// Evaluates the approximation at [x] using Clenshaw recurrence.
  double evaluate(double x) {
    if (x < -1 || x > 1) {
      throw ArgumentError.value(x, 'x', 'Chebyshev domain is -1..1');
    }
    var b1 = 0.0;
    var b2 = 0.0;
    for (var k = coefficients.length - 1; k >= 1; k--) {
      final b0 = 2 * x * b1 - b2 + coefficients[k];
      b2 = b1;
      b1 = b0;
    }
    return x * b1 - b2 + coefficients[0];
  }

  /// Plain-data representation for generated reports.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'coefficients': coefficients.toList(),
  };
}

/// Fits a Chebyshev series by least squares on `x in [-1, 1]`.
ChebyshevApproximation chebyshevFit({
  required List<FitSample> samples,
  required int degree,
  List<FitSample> holdout = const <FitSample>[],
}) {
  if (degree < 0) throw ArgumentError.value(degree, 'degree', 'Must be >= 0');
  for (final sample in <FitSample>[...samples, ...holdout]) {
    if (sample.x < -1 || sample.x > 1) {
      throw ArgumentError.value(sample.x, 'sample.x', 'Domain is -1..1');
    }
  }
  final basis = <double Function(double)>[
    for (var k = 0; k <= degree; k++)
      (x) => math.cos(k * math.acos(x.clamp(-1.0, 1.0))),
  ];
  return ChebyshevApproximation(
    LeastSquaresFit.fit(
      samples: samples,
      holdout: holdout,
      basis: basis,
    ).coefficients,
  );
}

/// Natural cubic spline with zero second derivative at both end nodes.
class NaturalCubicSpline {
  /// Creates a spline from strictly increasing, distinct [xs].
  factory NaturalCubicSpline(List<double> xs, List<double> ys) {
    if (xs.length < 3 || xs.length != ys.length) {
      throw ArgumentError('A spline needs at least three matched samples');
    }
    for (var i = 1; i < xs.length; i++) {
      if (xs[i] <= xs[i - 1]) {
        throw ArgumentError.value(
          xs[i],
          'xs',
          'Nodes must be strictly increasing',
        );
      }
    }
    final n = xs.length;
    final h = <double>[for (var i = 0; i < n - 1; i++) xs[i + 1] - xs[i]];
    final alpha = List<double>.filled(n, 0);
    for (var i = 1; i < n - 1; i++) {
      alpha[i] =
          3 * ((ys[i + 1] - ys[i]) / h[i] - (ys[i] - ys[i - 1]) / h[i - 1]);
    }
    final c = List<double>.filled(n, 0);
    final l = List<double>.filled(n, 1);
    final mu = List<double>.filled(n, 0);
    final z = List<double>.filled(n, 0);
    for (var i = 1; i < n - 1; i++) {
      l[i] = 2 * (xs[i + 1] - xs[i - 1]) - h[i - 1] * mu[i - 1];
      if (l[i] == 0) throw StateError('Singular spline system');
      mu[i] = h[i] / l[i];
      z[i] = (alpha[i] - h[i - 1] * z[i - 1]) / l[i];
    }
    final b = List<double>.filled(n, 0);
    final d = List<double>.filled(n, 0);
    for (var i = n - 2; i >= 0; i--) {
      c[i] = z[i] - mu[i] * c[i + 1];
      b[i] = (ys[i + 1] - ys[i]) / h[i] - h[i] * (c[i + 1] + 2 * c[i]) / 3;
      d[i] = (c[i + 1] - c[i]) / (3 * h[i]);
    }
    return NaturalCubicSpline._(List<double>.unmodifiable(xs), ys, b, c, d);
  }

  const NaturalCubicSpline._(this.xs, this.ys, this.b, this.c, this.d);

  /// Interpolation nodes.
  final List<double> xs;

  /// Observed values at [xs].
  final List<double> ys;

  /// Linear coefficients of each segment.
  final List<double> b;

  /// Quadratic coefficients of each segment.
  final List<double> c;

  /// Cubic coefficients of each segment.
  final List<double> d;

  /// Evaluates the spline at [x].
  double evaluate(double x) {
    if (x < xs.first || x > xs.last) {
      throw ArgumentError.value(x, 'x', 'Outside the interpolation domain');
    }
    var index = 0;
    while (index < xs.length - 2 && x > xs[index + 1]) {
      index++;
    }
    final dx = x - xs[index];
    return ys[index] +
        b[index] * dx +
        c[index] * dx * dx +
        d[index] * dx * dx * dx;
  }
}
