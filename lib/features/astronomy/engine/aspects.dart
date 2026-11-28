/// Geometrical configurations present on one local calendar date.
///
/// Reference: Meeus, *Astronomical Algorithms*, 2nd ed., ch. 25 (solar
/// longitude), ch. 32–33 (apparent planetary longitude), ch. 36 (planetary
/// phenomena). Conjunction/quadrature/opposition are searched in geocentric
/// **ecliptic longitude** (`λ₁ − λ₂ = 0°, 90°, 180°`), not in three-dimensional
/// separation; greatest elongation is a searched maximum of the true angular
/// separation from the Sun.
///
/// The root and maximum searches are supplied by the publishable `maadelat`
/// package; this module only injects the local ephemeris providers and maps
/// the result into app models. Bisection refines roots to well under one
/// minute of time and the ephemeris itself is accurate to roughly 1″ over
/// 1900–2100. The educational display orbs (5°/3°/5°/1°) are *presentation
/// windows*, not observational tolerances, and are documented in
/// `docs/ASTRONOMY.md`. No astrological interpretation or personal data is
/// produced here.
library;

import 'dart:math' as math;

import 'package:maadelat/maadelat.dart' as sky;

import 'models.dart';
import 'moon.dart' as moon;
import 'planets.dart' as planets;
import 'sun.dart' as sun;

/// Educational display windows in degrees, sourced from `maadelat`.
const double conjunctionOrbDeg = sky.conjunctionOrbDeg;
const double quadratureOrbDeg = sky.quadratureOrbDeg;
const double oppositionOrbDeg = sky.oppositionOrbDeg;
const double greatestElongationOrbDeg = sky.greatestElongationOrbDeg;

double _longitude(SkyBodyId body, DateTime utc) {
  switch (body) {
    case SkyBodyId.sun:
      return sun.sunPositionAtUtc(utc).eclipticLongitudeDeg;
    case SkyBodyId.moon:
      return moon.moonPositionAtUtc(utc).eclipticLongitudeDeg;
    default:
      return planets.planetPositionAtUtc(body, utc).eclipticLongitudeDeg;
  }
}

double _elongation(SkyBodyId body, DateTime utc) {
  final first = sun.sunPositionAtUtc(utc);
  final second = body == SkyBodyId.moon
      ? moon.moonPositionAtUtc(utc)
      : planets.planetPositionAtUtc(body, utc);
  final radians = math.pi / 180;
  final b1 = first.eclipticLatitudeDeg * radians;
  final b2 = second.eclipticLatitudeDeg * radians;
  final deltaLambda =
      (second.eclipticLongitudeDeg - first.eclipticLongitudeDeg) * radians;
  final cosine =
      math.sin(b1) * math.sin(b2) +
      math.cos(b1) * math.cos(b2) * math.cos(deltaLambda);
  return math.acos(math.min(1.0, math.max(-1.0, cosine))) / radians;
}

SkyAspectKind _kind(sky.AspectKind kind) => switch (kind) {
  sky.AspectKind.conjunction => SkyAspectKind.conjunction,
  sky.AspectKind.quadrature => SkyAspectKind.quadrature,
  sky.AspectKind.opposition => SkyAspectKind.opposition,
  sky.AspectKind.greatestElongation => SkyAspectKind.greatestElongation,
};

/// All aspects whose computed instant falls on the local date of [localDate].
///
/// Time and place are not required: this is a geocentric configuration search.
/// The returned list is sorted by UTC instant and contains no narrative field.
/// Uranus and Neptune are excluded by using [kClassicalBodies].
List<SkyAspect> aspectsOnLocalDate(DateTime localDate) {
  // Enum order of the first seven bodies matches indices 0..6 in the detector.
  final bodies = kClassicalBodies;
  final detector = sky.AspectDetector(
    bodyCount: bodies.length,
    longitudeAt: (index, utc) => _longitude(bodies[index], utc),
    elongationAt: (index, utc) => _elongation(bodies[index], utc),
    greatestElongationBodies: <int>[
      bodies.indexOf(SkyBodyId.mercury),
      bodies.indexOf(SkyBodyId.venus),
    ],
    minimumElongationDeg: <int, double>{
      bodies.indexOf(SkyBodyId.mercury): 10.0,
      bodies.indexOf(SkyBodyId.venus): 30.0,
    },
  );
  final found = detector.findOnLocalDate(localDate);
  return List<SkyAspect>.unmodifiable([
    for (final result in found)
      SkyAspect(
        first: bodies[result.firstIndex],
        second: bodies[result.secondIndex],
        kind: _kind(result.kind),
        utc: result.utc,
        measuredDeg: result.measuredDeg,
        orbDeg: result.orbDeg,
      ),
  ]);
}
