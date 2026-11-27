/// Ecliptic/equatorial/horizontal coordinate transforms with refraction.
///
/// References and expected accuracy:
/// * Meeus, *Astronomical Algorithms*, 2nd ed., ch. 13 (eq. 13.1–13.4),
///   ch. 16 (Bennett/Saemundsson refraction, ~0.07′ / 0.015′), ch. 21
///   (precession, precision ~1″ over a century) and ch. 22 (IAU 1982 nutation,
///   63 terms, ~0.5″). The wrapper delegates the series to
///   `astronomia 1.1.1`; it performs no network calls.
/// * Horizontal conversion uses apparent sidereal time, so azimuth is a
///   compass bearing (north 0°, east 90°), not astronomia's internal
///   "westward from south" angle.
library;

import 'dart:math' as math;

import 'package:astronomia/coord.dart' as coord;
import 'package:astronomia/nutation.dart' as nutation;
import 'package:astronomia/refraction.dart' as refraction;
import 'package:astronomia/sidereal.dart' as sidereal;

import 'models.dart';
import 'time.dart' as time;

const double _deg = 180 / math.pi;
const double _rad = math.pi / 180;

/// Mean obliquity of the ecliptic (Meeus ch. 22, eq. 22.2), degrees.
double meanObliquityDeg(double jde) => nutation.meanObliquity(jde) * _deg;

/// Nutation in longitude and obliquity (Meeus ch. 22, Table 22.A), degrees.
({double dPsiDeg, double dEpsDeg}) nutationDeg(double jde) {
  final n = nutation.nutation(jde);
  return (dPsiDeg: n.dPsi * _deg, dEpsDeg: n.dEps * _deg);
}

/// True obliquity of date: mean obliquity + nutation in obliquity.
double trueObliquityDeg(double jde) =>
    meanObliquityDeg(jde) + nutationDeg(jde).dEpsDeg;

/// Ecliptic longitude/latitude → equatorial RA/Dec (Meeus eq. 13.3, 13.4).
({double raDeg, double decDeg}) eclipticToEquatorial({
  required double longitudeDeg,
  required double latitudeDeg,
  required double obliquityDeg,
}) {
  final r = coord.eclToEq(
    longitudeDeg * _rad,
    latitudeDeg * _rad,
    math.sin(obliquityDeg * _rad),
    math.cos(obliquityDeg * _rad),
  );
  return (raDeg: (r.ra * _deg) % 360, decDeg: r.dec * _deg);
}

/// Equatorial RA/Dec → ecliptic longitude/latitude (Meeus eq. 13.1, 13.2).
({double longitudeDeg, double latitudeDeg}) equatorialToEcliptic({
  required double raDeg,
  required double decDeg,
  required double obliquityDeg,
}) {
  final r = coord.eqToEcl(
    raDeg * _rad,
    decDeg * _rad,
    math.sin(obliquityDeg * _rad),
    math.cos(obliquityDeg * _rad),
  );
  return (longitudeDeg: (r.lon * _deg) % 360, latitudeDeg: r.lat * _deg);
}

/// Atmospheric refraction in arcminutes for a *true* altitude.
///
/// Saemundsson's formula (Meeus ch. 16, eq. 16.6), valid above about -1° and
/// accurate to a few arcseconds for 10 °C / 1010 hPa. Below -1° it returns 0
/// so the caller never manufactures a horizon crossing.
double refractionArcmin(double trueAltitudeDeg) {
  if (trueAltitudeDeg <= -1) return 0;
  return refraction.saemundsson(trueAltitudeDeg * _rad) * _deg * 60;
}

/// Horizontal altitude/azimuth at [jd] (UT) for a site given in east-positive
/// longitude. Longitude is negated only at the astronomia boundary.
HorizontalPosition equatorialToHorizontal({
  required double raDeg,
  required double decDeg,
  required double latitudeDeg,
  required double longitudeEastDeg,
  required double jd,
  bool applyRefraction = true,
}) {
  final st = sidereal.apparent(jd) / 86400 * 2 * math.pi;
  final h = coord.eqToHz(
    raDeg * _rad,
    decDeg * _rad,
    latitudeDeg * _rad,
    -longitudeEastDeg * _rad,
    st,
  );
  final trueAlt = h.alt * _deg;
  final correction = applyRefraction ? refractionArcmin(trueAlt) / 60 : 0.0;
  final localSiderealDeg =
      time.gmstApparentSeconds(jd) / 240 + longitudeEastDeg;
  return HorizontalPosition(
    trueAltitudeDeg: trueAlt,
    apparentAltitudeDeg: trueAlt + correction,
    // astronomia: azimuth increases westward from south. Compass: north 0.
    azimuthDeg: ((h.az * _deg) + 180) % 360,
    hourAngleDeg: _wrapSigned(localSiderealDeg - raDeg),
  );
}

double _wrapSigned(double degrees) {
  var d = degrees % 360;
  if (d > 180) d -= 360;
  if (d <= -180) d += 360;
  return d;
}

/// Greenwich apparent sidereal time in degrees (thin wrapper for callers that
/// prefer angles to seconds). Meeus ch. 12.
double greenwichApparentSiderealDeg(double jd) =>
    time.gmstApparentSeconds(jd) / 240;
