/// Boundary and accuracy tests for the dependency-free numerical core.
library;

import 'dart:math' as math;

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

void main() {
  group('root finding', () {
    double square(double x) => x * x - 2;

    test('bisection, Newton and Brent agree on sqrt(2)', () {
      final bisection = bisectRoot(
        f: square,
        lower: 1,
        upper: 2,
        tolerance: 1e-14,
      );
      final newton = newtonRoot(
        f: square,
        derivative: (x) => 2 * x,
        initialGuess: 1.5,
        tolerance: 1e-14,
      );
      final brent = brentRoot(f: square, lower: 1, upper: 2, tolerance: 1e-14);
      for (final result in <RootResult>[bisection, newton, brent]) {
        expect(result.converged, isTrue);
        expect(result.root, closeTo(math.sqrt2, 1e-12));
        expect(result.residual.abs(), lessThan(1e-11));
      }
      expect(bisection.iterations, lessThanOrEqualTo(100));
    });

    test('invalid brackets and iteration limits are explicit', () {
      expect(
        () => bisectRoot(f: square, lower: 1, upper: 2, maxIterations: 0),
        throwsArgumentError,
      );
      expect(
        () => bisectRoot(f: square, lower: 2, upper: 3),
        throwsArgumentError,
      );
      expect(
        () => newtonRoot(f: square, derivative: (_) => 0, initialGuess: 1.5),
        throwsArgumentError,
      );
      final limited = bisectRoot(
        f: square,
        lower: 1,
        upper: 2,
        maxIterations: 2,
      );
      expect(limited.converged, isFalse);
      expect(limited.convergence, RootConvergence.maxIterations);
    });

    test('Brent handles a shallow cubic root', () {
      final result = brentRoot(
        f: (x) => (x - 0.3) * (x - 0.3) * (x - 0.3),
        lower: 0,
        upper: 1,
      );
      expect(result.converged, isTrue);
      expect(result.root, closeTo(0.3, 1e-7));
    });
  });

  group('ordinary differential equations', () {
    test('fixed RK4 matches exp(1)', () {
      final result = rk4Integrate(
        f: (_, y) => <double>[y[0]],
        initial: const OdeState(t: 0, y: <double>[1]),
        endTime: 1,
        step: 0.01,
      );
      expect(result.last.y.single, closeTo(math.e, 1e-9));
      expect(result.length, 101);
      expect(
        () => rk4Step((_, y) => y, const OdeState(t: 0, y: <double>[1]), 0),
        throwsArgumentError,
      );
    });

    test('adaptive Dormand-Prince reaches the end with a small error', () {
      final result = dormandPrinceIntegrate(
        f: (_, y) => <double>[y[0]],
        initial: const OdeState(t: 0, y: <double>[1]),
        endTime: 1,
        initialStep: 0.1,
        tolerance: 1e-12,
      );
      expect(result.reachedEnd, isTrue);
      expect(result.steps.last.y.single, closeTo(math.e, 1e-6));
      expect(result.acceptedSteps, greaterThan(0));
      expect(result.maxLocalError, lessThan(1e-11));
    });
  });

  group('interpolation', () {
    test('Lagrange reproduces a quadratic and rejects extrapolation', () {
      final xs = <double>[0, 1, 2, 3];
      final ys = xs.map((x) => x * x + 1).toList();
      for (final x in <double>[0, 0.5, 1.5, 2.75, 3]) {
        expect(lagrangeInterpolate(xs, ys, x), closeTo(x * x + 1, 1e-9));
      }
      expect(() => lagrangeInterpolate(xs, ys, 4), throwsArgumentError);
      expect(
        () => lagrangeInterpolate(xs, ys, 4, allowExtrapolation: true),
        returnsNormally,
      );
    });

    test('Chebyshev and natural spline interpolate smooth functions', () {
      final samples = <FitSample>[
        for (var i = 0; i <= 24; i++)
          FitSample(-1 + i / 12, math.cos(math.pi * (-1 + i / 12) / 2)),
      ];
      final approximation = chebyshevFit(samples: samples, degree: 10);
      for (var i = 0; i <= 20; i++) {
        final x = -1 + i / 10;
        expect(
          approximation.evaluate(x),
          closeTo(math.cos(math.pi * x / 2), 1e-4),
        );
      }
      expect(approximation.degree, 10);
      expect(() => approximation.evaluate(1.2), throwsArgumentError);

      final splineXs = <double>[for (var i = 0; i <= 10; i++) i / 10];
      final spline = NaturalCubicSpline(
        splineXs,
        splineXs.map(math.sin).toList(),
      );
      expect(spline.evaluate(0.55), closeTo(math.sin(0.55), 1e-4));
      expect(() => spline.evaluate(-0.1), throwsArgumentError);
    });
  });

  group('least squares', () {
    test('polynomial and Fourier fits report in-sample and holdout error', () {
      final samples = <FitSample>[
        for (var i = 0; i < 20; i++) FitSample(i / 10, 3 + 2 * i / 10),
      ];
      final fit = polynomialFit(
        samples: samples,
        degree: 1,
        holdout: const <FitSample>[FitSample(2.5, 8)],
      );
      expect(fit.coefficients[0], closeTo(3, 1e-10));
      expect(fit.coefficients[1], closeTo(2, 1e-10));
      expect(fit.evaluate(2.5), closeTo(8, 1e-10));
      expect(fit.maxAbsError, lessThan(1e-10));
      expect(fit.holdoutMaxAbsError, lessThan(1e-10));

      final wave = <FitSample>[
        for (var i = 0; i < 40; i++)
          FitSample(i / 4, math.sin(2 * math.pi * (i / 4) / 10)),
      ];
      final fourier = fourierFit(samples: wave, harmonics: 1, period: 10);
      expect(
        fourier.evaluate(1.25),
        closeTo(math.sin(2 * math.pi * 1.25 / 10), 1e-9),
      );
      expect(fourier.maxAbsError, lessThan(1e-9));
      expect(
        () => polynomialFit(samples: const <FitSample>[], degree: 1),
        throwsArgumentError,
      );
    });
  });

  group('uncertainty', () {
    test('interval arithmetic bounds a monotone expression', () {
      final x = Interval.around(2, 0.1);
      final y = Interval.around(3, 0.1);
      final sum = x + y;
      expect(sum.lower, closeTo(4.8, 1e-12));
      expect(sum.upper, closeTo(5.2, 1e-12));
      expect(
        () => Interval.around(1, 1) / Interval.around(0, 1),
        throwsArgumentError,
      );
      final propagated = propagateInterval(<Interval>[
        x,
        y,
      ], (values) => values[0] + values[1]);
      expect(propagated.lower, closeTo(4.8, 1e-12));
      expect(propagated.upper, closeTo(5.2, 1e-12));
    });

    test('Monte-Carlo propagation is deterministic and bounded', () {
      final inputs = <Interval>[Interval.around(10, 1)];
      final first = monteCarlo(
        inputs: inputs,
        f: (values) => values.single * 2,
        samples: 2048,
      );
      final second = monteCarlo(
        inputs: inputs,
        f: (values) => values.single * 2,
        samples: 2048,
      );
      expect(first.toJson(), second.toJson());
      expect(first.mean, closeTo(20, 0.1));
      expect(first.minimum, greaterThanOrEqualTo(18));
      expect(first.maximum, lessThanOrEqualTo(22));
      expect(first.standardDeviation, greaterThan(0));
    });
  });

  test('constants carry sources and exactness flags', () {
    expect(kPhysicalConstants, hasLength(9));
    expect(
      kPhysicalConstants.every(
        (constant) =>
            constant.source.toLowerCase().contains('http') ||
            constant.source.contains('Meeus') ||
            constant.source.contains('IAU'),
      ),
      isTrue,
    );
    expect(speedOfLight.exact, isTrue);
    expect(gravitationalConstant.uncertainty, greaterThan(0));
    expect(astronomicalUnit.value, 149597870700);
    expect(
      kPhysicalConstants.map((c) => c.id).toSet(),
      hasLength(kPhysicalConstants.length),
    );
  });
}
