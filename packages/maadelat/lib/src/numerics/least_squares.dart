/// Deterministic least-squares fitting with measured in-sample and holdout error.
///
/// Reference: Golub & Van Loan, *Matrix Computations*, 4th ed., ch. 5. The normal
/// equations are solved by Gaussian elimination with partial pivoting; the
/// small dimensions used by this package make that both stable enough and easy
/// to audit.
library;

import 'dart:math' as math;

/// One `(x, y)` observation for a fit.
class FitSample {
  /// Creates an observation.
  const FitSample(this.x, this.y);

  /// Independent variable.
  final double x;

  /// Observed dependent variable.
  final double y;

  /// Plain-data representation.
  Map<String, dynamic> toJson() => <String, dynamic>{'x': x, 'y': y};
}

/// Result of a linear least-squares fit in a supplied basis.
class LeastSquaresFit {
  /// Creates a fit result.
  const LeastSquaresFit({
    required this.coefficients,
    required this.basis,
    required this.rmse,
    required this.maxAbsError,
    required this.holdoutMaxAbsError,
  });

  /// Coefficients in the same order as [basis].
  final List<double> coefficients;

  /// Basis functions used by [evaluate].
  final List<double Function(double)> basis;

  /// Root mean square error on the fitting samples.
  final double rmse;

  /// Largest absolute error on the fitting samples.
  final double maxAbsError;

  /// Largest absolute error on holdout samples, or zero when none were given.
  final double holdoutMaxAbsError;

  /// Evaluates the fitted function at [x].
  double evaluate(double x) {
    var total = 0.0;
    for (var i = 0; i < coefficients.length; i++) {
      total += coefficients[i] * basis[i](x);
    }
    return total;
  }

  /// Fits coefficients for `basis[i](x)`.
  static LeastSquaresFit fit({
    required List<FitSample> samples,
    required List<double Function(double)> basis,
    List<FitSample> holdout = const <FitSample>[],
  }) {
    if (samples.length < basis.length || basis.isEmpty) {
      throw ArgumentError('Need at least as many samples as basis functions');
    }
    final size = basis.length;
    final matrix = List<List<double>>.generate(
      size,
      (i) => List<double>.filled(size + 1, 0),
    );
    for (final sample in samples) {
      final values = <double>[for (final function in basis) function(sample.x)];
      for (var i = 0; i < size; i++) {
        for (var j = 0; j < size; j++) {
          matrix[i][j] += values[i] * values[j];
        }
        matrix[i][size] += values[i] * sample.y;
      }
    }
    final coefficients = _solve(matrix);
    double squared = 0;
    var maximum = 0.0;
    for (final sample in samples) {
      var predicted = 0.0;
      for (var i = 0; i < size; i++) {
        predicted += coefficients[i] * basis[i](sample.x);
      }
      final error = (predicted - sample.y).abs();
      squared += error * error;
      if (error > maximum) maximum = error;
    }
    var holdoutMaximum = 0.0;
    for (final sample in holdout) {
      var predicted = 0.0;
      for (var i = 0; i < size; i++) {
        predicted += coefficients[i] * basis[i](sample.x);
      }
      final error = (predicted - sample.y).abs();
      if (error > holdoutMaximum) holdoutMaximum = error;
    }
    return LeastSquaresFit(
      coefficients: List<double>.unmodifiable(coefficients),
      basis: List<double Function(double)>.unmodifiable(basis),
      rmse: math.sqrt(squared / samples.length),
      maxAbsError: maximum,
      holdoutMaxAbsError: holdoutMaximum,
    );
  }

  static List<double> _solve(List<List<double>> augmented) {
    final n = augmented.length;
    for (var column = 0; column < n; column++) {
      var pivot = column;
      for (var row = column + 1; row < n; row++) {
        if (augmented[row][column].abs() > augmented[pivot][column].abs()) {
          pivot = row;
        }
      }
      if (augmented[pivot][column].abs() < 1e-14) {
        throw ArgumentError('Fit basis is linearly dependent');
      }
      final temporary = augmented[column];
      augmented[column] = augmented[pivot];
      augmented[pivot] = temporary;
      final divisor = augmented[column][column];
      for (var j = column; j <= n; j++) {
        augmented[column][j] /= divisor;
      }
      for (var row = 0; row < n; row++) {
        if (row == column) continue;
        final factor = augmented[row][column];
        if (factor == 0) continue;
        for (var j = column; j <= n; j++) {
          augmented[row][j] -= factor * augmented[column][j];
        }
      }
    }
    return <double>[for (var i = 0; i < n; i++) augmented[i][n]];
  }
}

/// Fits a polynomial of degree [degree] in the monomial basis.
LeastSquaresFit polynomialFit({
  required List<FitSample> samples,
  required int degree,
  List<FitSample> holdout = const <FitSample>[],
}) {
  if (degree < 0) throw ArgumentError.value(degree, 'degree', 'Must be >= 0');
  return LeastSquaresFit.fit(
    samples: samples,
    holdout: holdout,
    basis: <double Function(double)>[
      for (var power = 0; power <= degree; power++)
        (x) => math.pow(x, power).toDouble(),
    ],
  );
}

/// Fits `a0 + sum(ak cos(kx) + bk sin(kx))` with [harmonics] harmonics.
///
/// [period] defaults to `2*pi`, so fitters may pass a time or angle variable
/// directly.
LeastSquaresFit fourierFit({
  required List<FitSample> samples,
  required int harmonics,
  double period = 2 * math.pi,
  List<FitSample> holdout = const <FitSample>[],
}) {
  if (harmonics < 0) {
    throw ArgumentError.value(harmonics, 'harmonics', 'Must be >= 0');
  }
  final basis = <double Function(double)>[(_) => 1];
  for (var k = 1; k <= harmonics; k++) {
    basis.add((x) => math.cos(2 * math.pi * k * x / period));
    basis.add((x) => math.sin(2 * math.pi * k * x / period));
  }
  return LeastSquaresFit.fit(samples: samples, holdout: holdout, basis: basis);
}
