/// Long-run conservation checks for the symplectic n-body integrators.
///
/// Units are normalized (G = 1, Sun mass = 1, Earth at 1 AU). The Moon uses a
/// scaled Earth mass and a 0.0025 AU circular orbit so the three-body system
/// stays hierarchical for the whole run.
library;

import 'dart:math' as math;

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

NBodyState _earthSunMoon() {
  const earthMass = 3e-6;
  const moonMass = 3.7e-8;
  const moonDistance = 0.0025;
  final moonSpeed = math.sqrt(earthMass / moonDistance);
  return NBodyState(
    masses: <double>[1, earthMass, moonMass],
    positions: <double>[0, 0, 0, 1, 0, 0, 1 + moonDistance, 0, 0],
    velocities: <double>[0, 0, 0, 0, 1, 0, 0, 1 + moonSpeed, 0],
  );
}

void main() {
  final initial = _earthSunMoon();
  final start = nBodyInvariants(initial);
  final initialEnergy = start.energy.abs();
  final initialMomentum = start.angularMomentumMagnitude;

  test(
    'leapfrog keeps energy and angular momentum bounded over 100 time units',
    () {
      var state = initial;
      const step = 0.005;
      for (var i = 0; i < 20000; i++) {
        state = leapfrogStep(state, step);
      }
      final end = nBodyInvariants(state);
      final energyDrift = (end.energy - start.energy).abs() / initialEnergy;
      final momentumDrift =
          (end.angularMomentumMagnitude - initialMomentum).abs() /
          initialMomentum;
      expect(energyDrift, lessThan(1e-4), reason: 'relative energy drift');
      expect(momentumDrift, lessThan(1e-10), reason: 'relative momentum drift');
    },
  );

  test(
    'Yoshida 4 keeps energy and angular momentum bounded over 100 time units',
    () {
      var state = initial;
      const step = 0.01;
      for (var i = 0; i < 10000; i++) {
        state = yoshida4Step(state, step);
      }
      final end = nBodyInvariants(state);
      final energyDrift = (end.energy - start.energy).abs() / initialEnergy;
      final momentumDrift =
          (end.angularMomentumMagnitude - initialMomentum).abs() /
          initialMomentum;
      expect(energyDrift, lessThan(1e-7), reason: 'relative energy drift');
      expect(momentumDrift, lessThan(1e-10), reason: 'relative momentum drift');
    },
  );

  test('n-body inputs are validated', () {
    expect(() => leapfrogStep(initial, 0), throwsArgumentError);
    expect(
      () => nBodyInvariants(
        NBodyState(
          masses: <double>[1, 1],
          positions: <double>[0, 0, 0, 0, 0, 0],
          velocities: <double>[0, 0, 0, 0, 0, 0],
        ),
      ),
      throwsArgumentError,
    );
  });
}
