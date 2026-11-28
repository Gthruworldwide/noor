/// Bracketed and derivative-based root finders with explicit convergence data.
///
/// Reference: Brent, *Algorithms for Minimization without Derivatives*, ch. 4;
/// Press et al., *Numerical Recipes*, 3rd ed., ch. 9. Every function reports the
/// residual and the iteration count instead of silently returning a value.
library;

import 'dart:math' as math;

/// Why a root search stopped.
enum RootConvergence {
  /// An exact zero residual was reached.
  exact,

  /// The bracket or step fell below the requested tolerance.
  tolerance,

  /// The iteration budget was exhausted before convergence.
  maxIterations,
}

/// Result of a deterministic one-dimensional root search.
class RootResult {
  /// Creates a root result.
  const RootResult({
    required this.root,
    required this.iterations,
    required this.residual,
    required this.convergence,
    required this.bracketWidth,
  });

  /// Best estimate of the root.
  final double root;

  /// Number of iterations performed.
  final int iterations;

  /// `f(root)` evaluated at the returned root.
  final double residual;

  /// Stop reason.
  final RootConvergence convergence;

  /// Final bracket width, or the final Newton step for open methods.
  final double bracketWidth;

  /// Whether the result met the requested tolerance.
  bool get converged => convergence != RootConvergence.maxIterations;

  /// Plain-data representation for tests and generated reports.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'root': root,
    'iterations': iterations,
    'residual': residual,
    'convergence': convergence.name,
    'bracketWidth': bracketWidth,
    'converged': converged,
  };
}

double _finite(double value, String label) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, label, 'Must be finite');
  }
  return value;
}

/// Finds a bracketed root by bisection.
///
/// Throws [ArgumentError] when [f] does not change sign on the interval.
RootResult bisectRoot({
  required double Function(double x) f,
  required double lower,
  required double upper,
  double tolerance = 1e-12,
  int maxIterations = 100,
}) {
  var a = _finite(lower, 'lower');
  var b = _finite(upper, 'upper');
  if (a >= b) throw ArgumentError.value(upper, 'upper', 'Must exceed lower');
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
  var fa = f(a);
  var fb = f(b);
  if (!fa.isFinite || !fb.isFinite) {
    throw ArgumentError('Function values must be finite on the bracket');
  }
  if (fa == 0) {
    return RootResult(
      root: a,
      iterations: 0,
      residual: 0,
      convergence: RootConvergence.exact,
      bracketWidth: 0,
    );
  }
  if (fb == 0) {
    return RootResult(
      root: b,
      iterations: 0,
      residual: 0,
      convergence: RootConvergence.exact,
      bracketWidth: 0,
    );
  }
  if (fa * fb > 0) {
    throw ArgumentError('f(lower) and f(upper) must have opposite signs');
  }
  for (var i = 1; i <= maxIterations; i++) {
    final mid = a + (b - a) / 2;
    final fm = f(mid);
    if (!fm.isFinite) throw StateError('Non-finite function value at $mid');
    if (fm == 0) {
      return RootResult(
        root: mid,
        iterations: i,
        residual: 0,
        convergence: RootConvergence.exact,
        bracketWidth: 0,
      );
    }
    if (fa * fm <= 0) {
      b = mid;
      fb = fm;
    } else {
      a = mid;
      fa = fm;
    }
    if (b - a <= tolerance || fm.abs() <= tolerance) {
      final root = a + (b - a) / 2;
      return RootResult(
        root: root,
        iterations: i,
        residual: f(root),
        convergence: RootConvergence.tolerance,
        bracketWidth: b - a,
      );
    }
  }
  final root = a + (b - a) / 2;
  return RootResult(
    root: root,
    iterations: maxIterations,
    residual: f(root),
    convergence: RootConvergence.maxIterations,
    bracketWidth: b - a,
  );
}

/// Finds a root by Newton iteration with an explicit iteration budget.
///
/// The caller supplies both `f` and its derivative. A zero derivative throws
/// instead of producing an unbounded step.
RootResult newtonRoot({
  required double Function(double x) f,
  required double Function(double x) derivative,
  required double initialGuess,
  double tolerance = 1e-12,
  int maxIterations = 50,
}) {
  var x = _finite(initialGuess, 'initialGuess');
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
  var fx = f(x);
  for (var i = 1; i <= maxIterations; i++) {
    if (!fx.isFinite) throw StateError('Non-finite function value at $x');
    if (fx == 0) {
      return RootResult(
        root: x,
        iterations: i - 1,
        residual: 0,
        convergence: RootConvergence.exact,
        bracketWidth: 0,
      );
    }
    final df = derivative(x);
    if (!df.isFinite || df == 0) {
      throw ArgumentError.value(
        df,
        'derivative',
        'Derivative must be non-zero and finite',
      );
    }
    final step = fx / df;
    x -= step;
    if (!x.isFinite) throw StateError('Newton iteration diverged');
    fx = f(x);
    if (step.abs() <= tolerance || fx.abs() <= tolerance) {
      return RootResult(
        root: x,
        iterations: i,
        residual: fx,
        convergence: RootConvergence.tolerance,
        bracketWidth: step.abs(),
      );
    }
  }
  return RootResult(
    root: x,
    iterations: maxIterations,
    residual: fx,
    convergence: RootConvergence.maxIterations,
    bracketWidth: 0,
  );
}

/// Brent's bracketed root finder: bisection safety with superlinear speed.
///
/// The implementation follows the classic Dekker/Brent update and never
/// evaluates outside the current bracket.
RootResult brentRoot({
  required double Function(double x) f,
  required double lower,
  required double upper,
  double tolerance = 1e-12,
  int maxIterations = 100,
}) {
  var a = _finite(lower, 'lower');
  var b = _finite(upper, 'upper');
  if (a >= b) throw ArgumentError.value(upper, 'upper', 'Must exceed lower');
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
  var fa = f(a);
  var fb = f(b);
  if (!fa.isFinite || !fb.isFinite) {
    throw ArgumentError('Function values must be finite on the bracket');
  }
  if (fa == 0) {
    return RootResult(
      root: a,
      iterations: 0,
      residual: 0,
      convergence: RootConvergence.exact,
      bracketWidth: 0,
    );
  }
  if (fb == 0) {
    return RootResult(
      root: b,
      iterations: 0,
      residual: 0,
      convergence: RootConvergence.exact,
      bracketWidth: 0,
    );
  }
  if (fa * fb > 0) {
    throw ArgumentError('f(lower) and f(upper) must have opposite signs');
  }

  var c = a;
  var fc = fa;
  var d = b - a;
  var e = d;
  final eps = math.pow(2, -52).toDouble();

  for (var i = 1; i <= maxIterations; i++) {
    // Restore the bracket: `b` is the best estimate, `c` the contrapoint.
    if (fb * fc > 0) {
      c = a;
      fc = fa;
      d = b - a;
      e = d;
    }
    if (fc.abs() < fb.abs()) {
      a = b;
      b = c;
      c = a;
      fa = fb;
      fb = fc;
      fc = fa;
    }
    final tol1 = 2 * eps * b.abs() + 0.5 * tolerance;
    final xm = 0.5 * (c - b);
    if (xm.abs() <= tol1 || fb == 0) {
      return RootResult(
        root: b,
        iterations: i - 1,
        residual: fb,
        convergence: fb == 0
            ? RootConvergence.exact
            : RootConvergence.tolerance,
        bracketWidth: (c - b).abs(),
      );
    }

    if (e.abs() >= tol1 && fa.abs() > fb.abs()) {
      final s = fb / fa;
      double p;
      double q;
      if (a == c) {
        p = 2 * xm * s;
        q = 1 - s;
      } else {
        q = fa / fc;
        final r = fb / fc;
        p = s * (2 * xm * q * (q - r) - (b - a) * (r - 1));
        q = (q - 1) * (r - 1) * (s - 1);
      }
      if (p > 0) q = -q;
      p = p.abs();
      final min1 = 3 * xm * q - tol1;
      final min2 = e.abs();
      final min = min1 < min2 ? min1 : min2;
      if (2 * p < min && q != 0) {
        e = d;
        d = p / q;
      } else {
        d = xm;
        e = xm;
      }
    } else {
      d = xm;
      e = xm;
    }

    a = b;
    fa = fb;
    b += d.abs() > tol1 ? d : (xm > 0 ? tol1 : -tol1);
    fb = f(b);
    if (!fb.isFinite) throw StateError('Non-finite function value at $b');
    if (fb * fc > 0) {
      c = a;
      fc = fa;
      d = b - a;
      e = d;
    }
  }
  return RootResult(
    root: b,
    iterations: maxIterations,
    residual: fb,
    convergence: RootConvergence.maxIterations,
    bracketWidth: (c - b).abs(),
  );
}
