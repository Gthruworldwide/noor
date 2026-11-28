/// Fixed-step RK4, adaptive Dormand-Prince and symplectic n-body integrators.
///
/// Reference: Hairer, Norsett & Wanner, *Solving Ordinary Differential Equations
/// I*, 2nd ed.; Yoshida, *Construction of higher order symplectic integrators*
/// (Phys. Lett. A 150, 1990). Energy and angular-momentum drift are returned as
/// measured values rather than assumed.
library;

import 'dart:math' as math;

/// One state of an ordinary differential equation.
class OdeState {
  /// Creates an immutable state.
  const OdeState({required this.t, required this.y});

  /// Independent variable, normally time in seconds or days.
  final double t;

  /// Dependent variables in a fixed order.
  final List<double> y;

  /// Copy with a new independent-variable value.
  OdeState withTime(double time) => OdeState(t: time, y: y);
}

/// Right-hand side `dy/dt = f(t, y)`.
typedef OdeDerivative = List<double> Function(double t, List<double> y);

/// Result of an adaptive integration.
class AdaptiveOdeResult {
  /// Creates an adaptive result.
  const AdaptiveOdeResult({
    required this.steps,
    required this.acceptedSteps,
    required this.rejectedSteps,
    required this.maxLocalError,
    required this.reachedEnd,
  });

  /// Accepted states including the initial state.
  final List<OdeState> steps;

  /// Number of accepted steps.
  final int acceptedSteps;

  /// Number of rejected steps.
  final int rejectedSteps;

  /// Largest estimated local error seen on an accepted step.
  final double maxLocalError;

  /// Whether [AdaptiveOdeResult.steps] ends exactly at the requested time.
  final bool reachedEnd;

  /// Plain-data summary for tests; vectors are not expanded.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'acceptedSteps': acceptedSteps,
    'rejectedSteps': rejectedSteps,
    'maxLocalError': maxLocalError,
    'reachedEnd': reachedEnd,
    'finalState': steps.last.y.toList(),
  };
}

/// One classical fourth-order Runge-Kutta step.
OdeState rk4Step(OdeDerivative f, OdeState state, double h) {
  if (!h.isFinite || h <= 0) {
    throw ArgumentError.value(h, 'h', 'Must be positive and finite');
  }
  final k1 = f(state.t, state.y);
  final t2 = state.t + h / 2;
  final k2 = f(t2, <double>[
    for (var i = 0; i < state.y.length; i++) state.y[i] + h * k1[i] / 2,
  ]);
  final k3 = f(t2, <double>[
    for (var i = 0; i < state.y.length; i++) state.y[i] + h * k2[i] / 2,
  ]);
  final k4 = f(state.t + h, <double>[
    for (var i = 0; i < state.y.length; i++) state.y[i] + h * k3[i],
  ]);
  return OdeState(
    t: state.t + h,
    y: <double>[
      for (var i = 0; i < state.y.length; i++)
        state.y[i] + h * (k1[i] + 2 * k2[i] + 2 * k3[i] + k4[i]) / 6,
    ],
  );
}

/// Integrates [initial] to [endTime] with fixed RK4 steps.
List<OdeState> rk4Integrate({
  required OdeDerivative f,
  required OdeState initial,
  required double endTime,
  required double step,
}) {
  if (step <= 0 || endTime <= initial.t) {
    throw ArgumentError(
      'endTime must exceed initial.t and step must be positive',
    );
  }
  final result = <OdeState>[initial];
  var state = initial;
  while (state.t < endTime) {
    final h = math.min(step, endTime - state.t);
    state = rk4Step(f, state, h);
    result.add(state);
  }
  return List<OdeState>.unmodifiable(result);
}

/// Integrates with the Dormand-Prince 5(4) embedded error estimate.
///
/// [tolerance] is an absolute local-error target per step. Step size is
/// adjusted by the standard fifth-order exponent and clamped to avoid violent
/// oscillations.
AdaptiveOdeResult dormandPrinceIntegrate({
  required OdeDerivative f,
  required OdeState initial,
  required double endTime,
  double initialStep = 0.01,
  double tolerance = 1e-10,
  int maxSteps = 100000,
}) {
  if (endTime <= initial.t) {
    throw ArgumentError.value(endTime, 'endTime', 'Must exceed initial.t');
  }
  if (initialStep <= 0 || tolerance <= 0 || maxSteps < 1) {
    throw ArgumentError('initialStep, tolerance and maxSteps must be positive');
  }

  const a2 = 1 / 5;
  const a3 = 3 / 10;
  const a4 = 4 / 5;
  const a5 = 8 / 9;
  const a6 = 1;
  const a7 = 1;
  const b21 = 1 / 5;
  const b31 = 3 / 40;
  const b32 = 9 / 40;
  const b41 = 44 / 45;
  const b42 = -56 / 15;
  const b43 = 32 / 9;
  const b51 = 19372 / 6561;
  const b52 = -25360 / 2187;
  const b53 = 64448 / 6561;
  const b54 = -212 / 729;
  const b61 = 9017 / 3168;
  const b62 = -355 / 33;
  const b63 = 46732 / 5247;
  const b64 = 49 / 176;
  const b65 = -5103 / 18656;
  const b71 = 35 / 384;
  const b73 = 500 / 1113;
  const b74 = 125 / 192;
  const b75 = -2187 / 6784;
  const b76 = 11 / 84;
  const e1 = 71 / 57600;
  const e3 = -71 / 16695;
  const e4 = 71 / 1920;
  const e5 = -17253 / 339200;
  const e6 = 22 / 525;
  const e7 = -1 / 40;

  final steps = <OdeState>[initial];
  var state = initial;
  var h = math.min(initialStep, endTime - initial.t);
  var accepted = 0;
  var rejected = 0;
  var maxError = 0.0;

  while (state.t < endTime && accepted + rejected < maxSteps) {
    final k1 = f(state.t, state.y);
    List<double> at(
      double a,
      List<double> k,
      double hValue,
      List<double> base,
    ) => <double>[
      for (var i = 0; i < state.y.length; i++)
        state.y[i] + hValue * a * k[i] + (hValue * (base[i] - state.y[i])),
    ];
    final y2 = at(b21, k1, h, state.y);
    final k2 = f(state.t + a2 * h, y2);
    final y3 = <double>[
      for (var i = 0; i < state.y.length; i++)
        state.y[i] + h * (b31 * k1[i] + b32 * k2[i]),
    ];
    final k3 = f(state.t + a3 * h, y3);
    final y4 = <double>[
      for (var i = 0; i < state.y.length; i++)
        state.y[i] + h * (b41 * k1[i] + b42 * k2[i] + b43 * k3[i]),
    ];
    final k4 = f(state.t + a4 * h, y4);
    final y5 = <double>[
      for (var i = 0; i < state.y.length; i++)
        state.y[i] +
            h * (b51 * k1[i] + b52 * k2[i] + b53 * k3[i] + b54 * k4[i]),
    ];
    final k5 = f(state.t + a5 * h, y5);
    final y6 = <double>[
      for (var i = 0; i < state.y.length; i++)
        state.y[i] +
            h *
                (b61 * k1[i] +
                    b62 * k2[i] +
                    b63 * k3[i] +
                    b64 * k4[i] +
                    b65 * k5[i]),
    ];
    final k6 = f(state.t + a6 * h, y6);
    final y7 = <double>[
      for (var i = 0; i < state.y.length; i++)
        state.y[i] +
            h *
                (b71 * k1[i] +
                    b73 * k3[i] +
                    b74 * k4[i] +
                    b75 * k5[i] +
                    b76 * k6[i]),
    ];
    final k7 = f(state.t + a7 * h, y7);

    var error = 0.0;
    for (var i = 0; i < state.y.length; i++) {
      final estimate =
          h *
          (e1 * k1[i] +
              e3 * k3[i] +
              e4 * k4[i] +
              e5 * k5[i] +
              e6 * k6[i] +
              e7 * k7[i]);
      final magnitude = estimate.abs();
      if (magnitude > error) error = magnitude;
    }
    if (!error.isFinite) throw StateError('Dormand-Prince error is not finite');

    if (error <= tolerance) {
      state = OdeState(t: state.t + h, y: y7);
      steps.add(state);
      accepted++;
      if (error > maxError) maxError = error;
      final factor = error == 0 ? 5.0 : 0.9 * math.pow(tolerance / error, 0.2);
      final adjusted = factor < 0.2 ? 0.2 : (factor > 5 ? 5 : factor);
      // Never let a grown step overshoot the requested end time.
      h = math.min(h * adjusted, endTime - state.t);
    } else {
      rejected++;
      final factor = 0.9 * math.pow(tolerance / error, 0.2);
      h *= factor < 0.1 ? 0.1 : factor;
      if (h < 1e-14) throw StateError('Adaptive step size underflowed');
    }
  }

  return AdaptiveOdeResult(
    steps: List<OdeState>.unmodifiable(steps),
    acceptedSteps: accepted,
    rejectedSteps: rejected,
    maxLocalError: maxError,
    reachedEnd: (state.t - endTime).abs() <= 1e-9,
  );
}

/// One gravitating body in an n-body integration.
class NBodyState {
  /// Creates an immutable n-body state.
  const NBodyState({
    required this.masses,
    required this.positions,
    required this.velocities,
  });

  /// Body masses in a consistent unit system.
  final List<double> masses;

  /// Flat `[x, y, z]` positions, one triple per body.
  final List<double> positions;

  /// Flat `[vx, vy, vz]` velocities, one triple per body.
  final List<double> velocities;

  int get _count => masses.length;

  /// Copy with new positions and velocities.
  NBodyState withMotion(
    List<double> newPositions,
    List<double> newVelocities,
  ) => NBodyState(
    masses: masses,
    positions: newPositions,
    velocities: newVelocities,
  );
}

/// Measured conserved quantities of an n-body state.
class NBodyInvariants {
  /// Creates an invariants record.
  const NBodyInvariants({
    required this.energy,
    required this.angularMomentumX,
    required this.angularMomentumY,
    required this.angularMomentumZ,
  });

  /// Total mechanical energy.
  final double energy;

  /// X component of total angular momentum.
  final double angularMomentumX;

  /// Y component of total angular momentum.
  final double angularMomentumY;

  /// Z component of total angular momentum.
  final double angularMomentumZ;

  /// Magnitude of the angular-momentum vector.
  double get angularMomentumMagnitude => math.sqrt(
    angularMomentumX * angularMomentumX +
        angularMomentumY * angularMomentumY +
        angularMomentumZ * angularMomentumZ,
  );

  /// Plain-data representation for tests and reports.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'energy': energy,
    'angularMomentumMagnitude': angularMomentumMagnitude,
  };
}

List<double> _accelerations(NBodyState state, double G) {
  final n = state._count;
  final result = List<double>.filled(n * 3, 0);
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final dx = state.positions[j * 3] - state.positions[i * 3];
      final dy = state.positions[j * 3 + 1] - state.positions[i * 3 + 1];
      final dz = state.positions[j * 3 + 2] - state.positions[i * 3 + 2];
      final r2 = dx * dx + dy * dy + dz * dz;
      if (r2 <= 0) throw ArgumentError('Coincident bodies are not supported');
      final invR3 = 1 / (r2 * math.sqrt(r2));
      final scale = G * invR3;
      for (var axis = 0; axis < 3; axis++) {
        final delta =
            state.positions[j * 3 + axis] - state.positions[i * 3 + axis];
        result[i * 3 + axis] += scale * state.masses[j] * delta;
        result[j * 3 + axis] -= scale * state.masses[i] * delta;
      }
    }
  }
  return result;
}

/// Signed velocity-Verlet step used by the public wrapper and compositions.
NBodyState _signedLeapfrogStep(NBodyState state, double h, {double G = 1}) {
  final initialAcceleration = _accelerations(state, G);
  final halfKicked = List<double>.generate(
    state.velocities.length,
    (i) => state.velocities[i] + initialAcceleration[i] * h / 2,
  );
  final drifted = List<double>.generate(
    state.positions.length,
    (i) => state.positions[i] + halfKicked[i] * h,
  );
  final moved = state.withMotion(drifted, halfKicked);
  final finalAcceleration = _accelerations(moved, G);
  final velocities = List<double>.generate(
    halfKicked.length,
    (i) => halfKicked[i] + finalAcceleration[i] * h / 2,
  );
  return moved.withMotion(drifted, velocities);
}

/// One velocity-Verlet (leapfrog) step, which is symplectic for n-body gravity.
NBodyState leapfrogStep(NBodyState state, double h, {double G = 1}) {
  if (h <= 0 || !h.isFinite) {
    throw ArgumentError.value(h, 'h', 'Must be positive and finite');
  }
  return _signedLeapfrogStep(state, h, G: G);
}

/// One fourth-order Yoshida composition of three signed leapfrog steps.
NBodyState yoshida4Step(NBodyState state, double h, {double G = 1}) {
  if (h <= 0 || !h.isFinite) {
    throw ArgumentError.value(h, 'h', 'Must be positive and finite');
  }
  final cubeRoot2 = math.pow(2, 1 / 3).toDouble();
  final w1 = 1 / (2 - cubeRoot2);
  final w0 = -cubeRoot2 * w1;
  var next = _signedLeapfrogStep(state, w1 * h, G: G);
  next = _signedLeapfrogStep(next, w0 * h, G: G);
  return _signedLeapfrogStep(next, w1 * h, G: G);
}

/// Measures total energy and angular momentum of an n-body state.
NBodyInvariants nBodyInvariants(NBodyState state, {double G = 1}) {
  var energy = 0.0;
  var lx = 0.0;
  var ly = 0.0;
  var lz = 0.0;
  for (var i = 0; i < state._count; i++) {
    final vx = state.velocities[i * 3];
    final vy = state.velocities[i * 3 + 1];
    final vz = state.velocities[i * 3 + 2];
    energy += 0.5 * state.masses[i] * (vx * vx + vy * vy + vz * vz);
    final x = state.positions[i * 3];
    final y = state.positions[i * 3 + 1];
    final z = state.positions[i * 3 + 2];
    lx += state.masses[i] * (y * vz - z * vy);
    ly += state.masses[i] * (z * vx - x * vz);
    lz += state.masses[i] * (x * vy - y * vx);
    for (var j = i + 1; j < state._count; j++) {
      final dx = state.positions[j * 3] - x;
      final dy = state.positions[j * 3 + 1] - y;
      final dz = state.positions[j * 3 + 2] - z;
      final r = math.sqrt(dx * dx + dy * dy + dz * dz);
      if (r <= 0) {
        throw ArgumentError('Coincident bodies are not supported');
      }
      energy -= G * state.masses[i] * state.masses[j] / r;
    }
  }
  return NBodyInvariants(
    energy: energy,
    angularMomentumX: lx,
    angularMomentumY: ly,
    angularMomentumZ: lz,
  );
}
