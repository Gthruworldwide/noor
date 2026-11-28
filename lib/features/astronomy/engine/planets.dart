/// Apparent geocentric positions and phenomena of the five naked-eye planets.
///
/// References: Meeus, *Astronomical Algorithms*, 2nd ed., ch. 32 "Positions of
/// the Planets" (VSOP87B ellipses), ch. 33 "Elliptic Motion" (eq. 33.1–33.4,
/// light-time, aberration, FK5 and nutation) and ch. 36 "Calculation of some
/// Planetary Phenomena" (Tables 36.A–36.D).
///
/// Accuracy: VSOP87B full series is better than the abbreviated series allowed
/// by the brief (typically <1″ for 1800–2050). Ch. 36 phenomena are mean
/// phenomena, not definitive ephemeris events; documented as such.
/// All computation is local and deterministic, using `astronomia 1.1.1`.
library;

import 'dart:math' as math;

import 'package:astronomia/elliptic.dart' as elliptic;
import 'package:astronomia/planetposition.dart' as planetposition;
import 'package:astronomia/planetary.dart' as planetary;

import 'coordinates.dart' as coordinates;
import 'models.dart';
import 'time.dart' as time;

const double _kmPerAu = 149597870.7;
const double _deg = 180 / math.pi;

const Map<SkyBodyId, int> _planetIndex = <SkyBodyId, int>{
  SkyBodyId.mercury: planetposition.planetMercury,
  SkyBodyId.venus: planetposition.planetVenus,
  SkyBodyId.mars: planetposition.planetMars,
  SkyBodyId.jupiter: planetposition.planetJupiter,
  SkyBodyId.saturn: planetposition.planetSaturn,
  SkyBodyId.uranus: planetposition.planetUranus,
  SkyBodyId.neptune: planetposition.planetNeptune,
};

/// Apparent geocentric planet for [utc], true equinox of date.
GeocentricPosition planetPositionAtUtc(SkyBodyId body, DateTime utc) =>
    planetPositionAtJde(body, time.jdeFromUtc(utc));

/// Apparent geocentric planet at Julian Ephemeris Day [jde].
///
/// Use this overload for interpolation inside rise/set calculations and for
/// published examples already expressed in dynamical time.
GeocentricPosition planetPositionAtJde(SkyBodyId body, double jde) {
  final index = _planetIndex[body];
  if (index == null) {
    throw ArgumentError.value(body, 'body', 'Not a supported planet');
  }
  final planet = planetposition.Planet(index);
  final earth = planetposition.Planet(planetposition.planetEarth);
  final eq = elliptic.position(planet, earth, jde);
  final raDeg = (eq.ra * _deg) % 360;
  final decDeg = eq.dec * _deg;
  final ecliptic = coordinates.equatorialToEcliptic(
    raDeg: raDeg,
    decDeg: decDeg,
    obliquityDeg: coordinates.trueObliquityDeg(jde),
  );
  return GeocentricPosition(
    body: body,
    raDeg: raDeg,
    decDeg: decDeg,
    eclipticLongitudeDeg: ecliptic.longitudeDeg,
    eclipticLatitudeDeg: ecliptic.latitudeDeg,
    distanceKm: _geocentricDistanceAu(planet, earth, jde) * _kmPerAu,
  );
}

/// Geocentric distance in AU with one light-time iteration (Meeus 33.4).
double _geocentricDistanceAu(
  planetposition.Planet planet,
  planetposition.Planet earth,
  double jde,
) {
  ({double x, double y, double z}) rectangular(double tau) {
    final p = planet.position(jde - tau);
    final e = earth.position(jde);
    return (
      x:
          p.range * math.cos(p.lat) * math.cos(p.lon) -
          e.range * math.cos(e.lat) * math.cos(e.lon),
      y:
          p.range * math.cos(p.lat) * math.sin(p.lon) -
          e.range * math.cos(e.lat) * math.sin(e.lon),
      z: p.range * math.sin(p.lat) - e.range * math.sin(e.lat),
    );
  }

  var r = rectangular(0);
  var delta = math.sqrt(r.x * r.x + r.y * r.y + r.z * r.z);
  // Meeus ch. 33: light-time in days for a distance in AU.
  const lightTimePerAu = 0.0057755183;
  final tau = lightTimePerAu * delta;
  r = rectangular(tau);
  delta = math.sqrt(r.x * r.x + r.y * r.y + r.z * r.z);
  return delta;
}

/// Mean planetary phenomena occurring in [year] (Meeus ch. 36).
///
/// These are computed from the book's polynomial tables; they are intended for
/// education and for building the year list, not for telescopic timing.
List<PlanetaryPhenomenon> planetaryPhenomenaInYear(int year) {
  final calculators =
      <
        SkyBodyId,
        List<({PlanetaryPhenomenonKind kind, double Function(double) calc})>
      >{
        SkyBodyId.mercury: const [
          (
            kind: PlanetaryPhenomenonKind.inferiorConjunction,
            calc: planetary.mercuryInfConj,
          ),
          (
            kind: PlanetaryPhenomenonKind.superiorConjunction,
            calc: planetary.mercurySupConj,
          ),
        ],
        SkyBodyId.venus: const [
          (
            kind: PlanetaryPhenomenonKind.inferiorConjunction,
            calc: planetary.venusInfConj,
          ),
        ],
        SkyBodyId.mars: const [
          (kind: PlanetaryPhenomenonKind.opposition, calc: planetary.marsOpp),
        ],
        SkyBodyId.jupiter: const [
          (
            kind: PlanetaryPhenomenonKind.opposition,
            calc: planetary.jupiterOpp,
          ),
        ],
        SkyBodyId.saturn: const [
          (kind: PlanetaryPhenomenonKind.opposition, calc: planetary.saturnOpp),
          (
            kind: PlanetaryPhenomenonKind.conjunction,
            calc: planetary.saturnConj,
          ),
        ],
      };
  final elongationCalculators =
      <
        SkyBodyId,
        List<
          ({
            PlanetaryPhenomenonKind kind,
            ({double jde, double elongation}) Function(double) calc,
          })
        >
      >{
        SkyBodyId.mercury: const [
          (
            kind: PlanetaryPhenomenonKind.greatestElongationEast,
            calc: planetary.mercuryEastElongation,
          ),
          (
            kind: PlanetaryPhenomenonKind.greatestElongationWest,
            calc: planetary.mercuryWestElongation,
          ),
        ],
      };

  final seen = <String>{};
  final result = <PlanetaryPhenomenon>[];
  for (var month = 1; month <= 12; month++) {
    final y = year + (month - 0.5) / 12;
    for (final entry in calculators.entries) {
      for (final calc in entry.value) {
        final jde = calc.calc(y);
        final utc = time.utcFromJde(jde);
        if (utc.year != year) continue;
        final key =
            '${entry.key.wireId}-${calc.kind.wireId}-${utc.month}-${utc.day}';
        if (!seen.add(key)) continue;
        result.add(
          PlanetaryPhenomenon(
            body: entry.key,
            kind: calc.kind,
            jde: jde,
            utc: utc,
          ),
        );
      }
    }
    for (final entry in elongationCalculators.entries) {
      for (final calc in entry.value) {
        final value = calc.calc(y);
        final utc = time.utcFromJde(value.jde);
        if (utc.year != year) continue;
        final key =
            '${entry.key.wireId}-${calc.kind.wireId}-${utc.month}-${utc.day}';
        if (!seen.add(key)) continue;
        result.add(
          PlanetaryPhenomenon(
            body: entry.key,
            kind: calc.kind,
            jde: value.jde,
            utc: utc,
            elongationDeg: value.elongation * _deg,
          ),
        );
      }
    }
  }
  result.sort((a, b) => a.jde.compareTo(b.jde));
  return result;
}
