/// Geocentric Moon position, illumination and phase instants.
///
/// References: Meeus, *Astronomical Algorithms*, 2nd ed. (1998), ch. 47
/// "Position of the Moon" (60 main periodic terms, ~10″ longitude / 4″
/// latitude), ch. 48 "Illuminated Fraction of the Moon's Disk" (eq. 48.3,
/// 48.5) and ch. 49 "Phases of the Moon" (Table 49.A, ~seconds to a minute).
/// Implemented by `astronomia 1.1.1`, offline, with deterministic output.
library;

import 'dart:math' as math;

import 'package:astronomia/moonillum.dart' as moonillum;
import 'package:astronomia/moonphase.dart' as moonphase;
import 'package:astronomia/moonposition.dart' as moonposition;

import 'coordinates.dart' as coordinates;
import 'models.dart';
import 'sun.dart' as sun;
import 'time.dart' as time;

const double _deg = 180 / math.pi;
const double _rad = math.pi / 180;

/// Mean synodic month in days (Meeus ch. 49, Table 49.A leading term).
const double synodicMonthDays = 29.530588853;

/// Mean daily elongation of the Moon from the Sun, in degrees.
const double meanElongationPerDayDeg = 12.190749;

/// Apparent geocentric Moon for [utc], referred to the true equinox of date.
GeocentricPosition moonPositionAtUtc(DateTime utc) =>
    moonPositionAtJde(time.jdeFromUtc(utc));

/// Geocentric Moon at Julian Ephemeris Day [jde].
///
/// When [apparent] is true the nutation in longitude is added to λ
/// (Meeus ch. 47, p. 310). Set it to false to reproduce the uncorrected
/// values of worked example 47.a. Distances are in kilometres.
GeocentricPosition moonPositionAtJde(double jde, {bool apparent = true}) {
  final p = moonposition.position(jde);
  final correction = apparent ? coordinates.nutationDeg(jde).dPsiDeg : 0.0;
  final lonDeg = (p.lon * _deg + correction) % 360;
  final latDeg = p.lat * _deg;
  final eq = coordinates.eclipticToEquatorial(
    longitudeDeg: lonDeg,
    latitudeDeg: latDeg,
    obliquityDeg: coordinates.trueObliquityDeg(jde),
  );
  return GeocentricPosition(
    body: SkyBodyId.moon,
    raDeg: eq.raDeg,
    decDeg: eq.decDeg,
    eclipticLongitudeDeg: lonDeg,
    eclipticLatitudeDeg: latDeg,
    distanceKm: p.delta,
  );
}

/// Horizontal parallax in degrees for a geocentric distance in km
/// (Meeus ch. 47, `sin(p) = Earth radius / distance`).
double moonParallaxDeg(double distanceKm) =>
    moonposition.parallax(distanceKm) * _deg;

/// Phase angle in degrees from apparent equatorial positions (Meeus eq. 48.3).
///
/// Distances must use the same unit; the facade passes kilometres.
double moonPhaseAngleDegFromEquatorial({
  required double moonRaDeg,
  required double moonDecDeg,
  required double moonDistanceKm,
  required double sunRaDeg,
  required double sunDecDeg,
  required double sunDistanceKm,
}) =>
    moonillum.phaseAngleEq(
      moonRaDeg * _rad,
      moonDecDeg * _rad,
      moonDistanceKm,
      sunRaDeg * _rad,
      sunDecDeg * _rad,
      sunDistanceKm,
    ) *
    _deg;

/// Illuminated fraction `k` from phase angle [phaseAngleDeg] (Meeus eq. 48.1).
double moonIlluminatedFraction(double phaseAngleDeg) =>
    moonillum.illuminated(phaseAngleDeg * _rad).clamp(0.0, 1.0);

/// Arabic phase label from signed elongation, using eight equal sectors.
/// This is a descriptive name only — no astrological meaning is attached.
String phaseName(double signedElongationDeg) {
  final a = signedElongationDeg.abs();
  if (a < 22.5) return 'محاق';
  if (a < 67.5) {
    return signedElongationDeg >= 0 ? 'هلال متزايد' : 'هلال متناقص';
  }
  if (a < 112.5) {
    return signedElongationDeg >= 0 ? 'الربع الأول' : 'الربع الأخير';
  }
  if (a < 157.5) {
    return signedElongationDeg >= 0 ? 'أحدب متزايد' : 'أحدب متناقص';
  }
  return 'بدر';
}

/// Illumination fraction, phase angle, elongation and approximate Moon age.
///
/// The age is derived from elongation divided by the mean daily motion; it is
/// an educational approximation, not a precise time since last conjunction.
MoonPhaseState moonPhaseAtUtc(DateTime utc) {
  final jde = time.jdeFromUtc(utc);
  final moon = moonPositionAtJde(jde);
  final sunPosition = sun.sunPositionAtJde(jde);
  final phaseAngle = moonPhaseAngleDegFromEquatorial(
    moonRaDeg: moon.raDeg,
    moonDecDeg: moon.decDeg,
    moonDistanceKm: moon.distanceKm,
    sunRaDeg: sunPosition.raDeg,
    sunDecDeg: sunPosition.decDeg,
    sunDistanceKm: sunPosition.distanceKm,
  );
  final illumination = moonIlluminatedFraction(phaseAngle);
  final elongation = _wrapSigned(
    moon.eclipticLongitudeDeg - sunPosition.eclipticLongitudeDeg,
  );
  final ageDays = elongation < 0
      ? (elongation + 360) / meanElongationPerDayDeg
      : elongation / meanElongationPerDayDeg;

  return MoonPhaseState(
    illuminationFraction: illumination,
    phaseAngleDeg: phaseAngle,
    signedElongationDeg: elongation,
    ageDays: ageDays,
    nameAr: phaseName(elongation),
    isWaxing: elongation >= 0,
  );
}

double _wrapSigned(double degrees) {
  var d = degrees % 360;
  if (d > 180) d -= 360;
  if (d <= -180) d += 360;
  return d;
}

/// All four principal Moon phases whose UTC instant falls in [year].
///
/// Candidate decimal years use a twice-monthly grid (Meeus ch. 49), including
/// the neighbouring December/January candidates, so phases in the first or
/// last days of [year] are not lost. Duplicates across candidates are removed
/// by kind + UTC date. Returned [MoonPhaseEvent.jde] values are dynamical-time
/// instants.
List<MoonPhaseEvent> moonPhaseEventsInYear(int year) {
  final kinds = <({MoonPhaseEventKind kind, double Function(double) calc})>[
    (kind: MoonPhaseEventKind.newMoon, calc: moonphase.newMoon),
    (kind: MoonPhaseEventKind.firstQuarter, calc: moonphase.first),
    (kind: MoonPhaseEventKind.fullMoon, calc: moonphase.full),
    (kind: MoonPhaseEventKind.lastQuarter, calc: moonphase.last),
  ];
  final seen = <String>{};
  final events = <MoonPhaseEvent>[];
  for (var halfMonth = 0; halfMonth <= 25; halfMonth++) {
    final y = year + (halfMonth - 0.5) / 24;
    for (final entry in kinds) {
      final jde = entry.calc(y);
      final utc = time.utcFromJde(jde);
      if (utc.year != year) continue;
      final key = '${entry.kind.wireId}-${utc.month}-${utc.day}';
      if (!seen.add(key)) continue;
      events.add(MoonPhaseEvent(kind: entry.kind, jde: jde, utc: utc));
    }
  }
  events.sort((a, b) => a.jde.compareTo(b.jde));
  return events;
}
