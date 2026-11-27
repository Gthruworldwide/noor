/// Geocentric solar position from Meeus ch. 25.
///
/// Reference: Meeus, *Astronomical Algorithms*, 2nd ed. (1998), ch. 25
/// "Solar Coordinates", eq. 25.2–25.4; apparent longitude includes the ch. 23
/// aberration and ch. 22 nutation corrections. The series implementation is
/// `astronomia 1.1.1` (pure Dart, offline).
///
/// Expected accuracy: about 1″ in longitude over 1900–2100 when compared with
/// an apparent ecliptic longitude of date; distance about 1e-4 AU. Smaller
/// differences versus JPL Horizons come from the almanac vs. ICRF frames and
/// are documented in `docs/ASTRONOMY.md`.
library;

import 'package:astronomia/julian.dart' as julian;
import 'package:astronomia/solar.dart' as solar;

import 'coordinates.dart' as coordinates;
import 'models.dart';
import 'time.dart' as time;

const double _kmPerAu = 149597870.7;
const double _deg = 180 / 3.141592653589793;

/// Apparent geocentric Sun for [utc], referred to the true equinox of date.
GeocentricPosition sunPositionAtUtc(DateTime utc) =>
    sunPositionAtJde(time.jdeFromUtc(utc));

/// Apparent geocentric Sun at Julian Ephemeris Day [jde].
///
/// Use this overload for published worked examples whose input is already a
/// JDE; [sunPositionAtUtc] applies the Espenak–Meeus ΔT correction first.
GeocentricPosition sunPositionAtJde(double jde) {
  final t = julian.j2000Century(jde);
  final equatorial = solar.apparentEquatorial(jde);
  final raDeg = (equatorial.ra * _deg) % 360;
  final decDeg = equatorial.dec * _deg;
  final ecliptic = coordinates.equatorialToEcliptic(
    raDeg: raDeg,
    decDeg: decDeg,
    obliquityDeg: coordinates.trueObliquityDeg(jde),
  );
  // The direct ch. 25 apparent longitude already contains aberration and
  // nutation; the transformed apparent position is used only for β.
  return GeocentricPosition(
    body: SkyBodyId.sun,
    raDeg: raDeg,
    decDeg: decDeg,
    eclipticLongitudeDeg: sunApparentLongitudeDegAtJde(jde),
    eclipticLatitudeDeg: ecliptic.latitudeDeg,
    distanceKm: solar.radius(t) * _kmPerAu,
  );
}

/// True geometric ecliptic longitude at [jde], degrees (Meeus eq. 25.2).
///
/// Matches Meeus worked example 25.a to 1e-5° when evaluated at
/// JDE 2448908.5. Callers working from civil time should use
/// [sunTrueLongitudeDegAtUtc] instead.
double sunTrueLongitudeDegAtJde(double jde) =>
    (solar.trueSun(julian.j2000Century(jde)).lon * _deg) % 360;

/// Apparent ecliptic longitude at [jde], degrees (Meeus ch. 23 + ch. 25).
double sunApparentLongitudeDegAtJde(double jde) =>
    (solar.apparentLongitude(julian.j2000Century(jde)) * _deg) % 360;

/// True geometric ecliptic longitude at civil [utc], degrees.
double sunTrueLongitudeDegAtUtc(DateTime utc) =>
    sunTrueLongitudeDegAtJde(time.jdeFromUtc(utc));

/// Sun's geometric mean anomaly in degrees (Meeus eq. 25.3).
double sunMeanAnomalyDeg(DateTime utc) =>
    (solar.meanAnomaly(julian.j2000Century(time.jdeFromUtc(utc))) * _deg) % 360;
