/// Rise, transit and set times using Meeus ch. 15 interpolation.
///
/// References: Meeus, *Astronomical Algorithms*, 2nd ed. (1998), ch. 15
/// "Rising, Transit and Setting" (eq. 15.1–15.4), ch. 16 (refraction) and
/// ch. 25 (solar semidiameter). The standard altitude `h0` is chosen per body:
/// * Sun: -0°50′ (upper limb + mean refraction, ch. 15);
/// * Moon: `0.7275 × parallax − 0°34′` (eq. 15.4);
/// * planets: -0°34′ (stellar limit, mean refraction).
///
/// Expected accuracy of the three-day interpolation is about one minute at
/// mid-latitudes; it degrades near the poles and is not valid for circumpolar
/// objects (the API returns `null` rather than inventing a time).
/// Implemented entirely offline through `astronomia 1.1.1`.
library;

import 'dart:math' as math;

import 'package:astronomia/coord.dart' as coord;
import 'package:astronomia/moonposition.dart' as moonposition;
import 'package:astronomia/nutation.dart' as nutation;
import 'package:astronomia/rise.dart' as rise;
import 'package:astronomia/sidereal.dart' as sidereal;
import 'package:astronomia/sunrise.dart' as sunrise;

import 'coordinates.dart' as coordinates;
import 'moon.dart' as moon;
import 'models.dart';
import 'planets.dart' as planets;
import 'sun.dart' as sun;
import 'time.dart' as time;

const double _rad = math.pi / 180;

/// Seconds of day for rise, transit and set; `null` means the event does not
/// occur at that latitude (circumpolar / never rises).
typedef RiseSetSeconds = ({
  double? riseSeconds,
  double? transitSeconds,
  double? setSeconds,
});

/// Standard altitude in degrees used for [body] at rise/set (Meeus ch. 15).
/// [parallaxDeg] is required only for the Moon.
double standardAltitudeDeg(SkyBodyId body, {double parallaxDeg = 0}) {
  switch (body) {
    case SkyBodyId.sun:
      return -50 / 60;
    case SkyBodyId.moon:
      return 0.7275 * parallaxDeg - 34 / 60;
    default:
      return -34 / 60;
  }
}

/// Refines rise/transit/set from three days of apparent equatorial positions.
///
/// This is the thin facade over Meeus eq. 15.2–15.4 used by
/// [riseSetTransitForUtcDate] and by the published example 15.a golden test.
/// [longitudeEastDeg] is positive east; [apparentSiderealSecondsAt0Ut] is the
/// Greenwich apparent sidereal time at 0h UT of the middle day, in seconds.
RiseSetSeconds riseSetTransitFromCoordinates({
  required double latitudeDeg,
  required double longitudeEastDeg,
  required double deltaTSec,
  required double standardAltitude,
  required double apparentSiderealSecondsAt0Ut,
  required List<double> raDeg3,
  required List<double> decDeg3,
}) {
  if (raDeg3.length != 3 || decDeg3.length != 3) {
    throw ArgumentError.value(
      (raDeg3.length, decDeg3.length),
      'raDeg3/decDeg3',
      'Exactly three days of coordinates are required',
    );
  }
  final result = rise.times(
    latitudeDeg * _rad,
    -longitudeEastDeg * _rad,
    deltaTSec,
    standardAltitude * _rad,
    apparentSiderealSecondsAt0Ut,
    raDeg3.map((v) => v * _rad).toList(),
    decDeg3.map((v) => v * _rad).toList(),
  );
  return (
    riseSeconds: result?.rise,
    transitSeconds: result?.transit,
    setSeconds: result?.set,
  );
}

({double ra, double dec}) _equatorialAtJde(SkyBodyId body, double jde) {
  switch (body) {
    case SkyBodyId.sun:
      final p = sun.sunPositionAtJde(jde);
      return (ra: p.raDeg * _rad, dec: p.decDeg * _rad);
    case SkyBodyId.moon:
      final p = moon.moonPositionAtJde(jde);
      return (ra: p.raDeg * _rad, dec: p.decDeg * _rad);
    default:
      final p = planets.planetPositionAtJde(body, jde);
      return (ra: p.raDeg * _rad, dec: p.decDeg * _rad);
  }
}

/// Rise/transit/set on the UT date of [utcDate], in UTC.
///
/// [longitudeEastDeg] is positive east. `null` components mean the body does
/// not rise or set on that date (circumpolar / never rises), not "unknown".
RiseSetTimes riseSetTransitForUtcDate({
  required DateTime utcDate,
  required SkyBodyId body,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  final midnight = DateTime.utc(utcDate.year, utcDate.month, utcDate.day);
  final jd0 = time.jdFromUtc(midnight);
  final jde0 = time.jdeFromUtc(midnight);
  final deltaTSec = time.deltaTSeconds(midnight);
  final th0 = sidereal.apparent0UT(jd0);

  final ra3 = <double>[];
  final dec3 = <double>[];
  for (final offset in const <double>[-1, 0, 1]) {
    final p = _equatorialAtJde(body, jde0 + offset);
    ra3.add(p.ra / _rad);
    dec3.add(p.dec / _rad);
  }

  final parallaxDeg = body == SkyBodyId.moon
      ? moon.moonParallaxDeg(moon.moonPositionAtJde(jde0).distanceKm)
      : 0.0;
  final h0Deg = standardAltitudeDeg(body, parallaxDeg: parallaxDeg);
  final times = riseSetTransitFromCoordinates(
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
    deltaTSec: deltaTSec,
    standardAltitude: h0Deg,
    apparentSiderealSecondsAt0Ut: th0,
    raDeg3: ra3,
    decDeg3: dec3,
  );

  DateTime? toUtc(double? seconds) =>
      seconds == null ? null : time.utcFromJd(jd0 + seconds / 86400);

  return RiseSetTimes(
    riseUtc: toUtc(times.riseSeconds),
    transitUtc: toUtc(times.transitSeconds),
    setUtc: toUtc(times.setSeconds),
    standardAltitudeDeg: h0Deg,
  );
}

/// Refined solar events as Julian Dates, plus the true altitude at culmination.
///
/// Delegates to `astronomia/sunrise.dart`, which walks the UT day in
/// five-minute steps and refines each crossing of the -0°50′ standard
/// altitude. [jd0] must be the Julian Date at 0h UT of the requested day and
/// [longitudeEastDeg] is positive east. `null` rise/set means polar day/night,
/// never a fabricated time.
typedef SolarDayJdTimes = ({
  double? riseJd,
  double transitJd,
  double? setJd,
  double transitAltitudeDeg,
});

/// Solar rise, transit and set for the UT day beginning at [jd0].
SolarDayJdTimes solarDayJdAt({
  required double jd0,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  final solar = sunrise.sunriseSunset(
    jd0,
    latitudeDeg * _rad,
    -longitudeEastDeg * _rad,
  );
  final noon = sun.sunPositionAtJde(solar.noon);
  final horizontal = coordinates.equatorialToHorizontal(
    raDeg: noon.raDeg,
    decDeg: noon.decDeg,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
    jd: solar.noon,
    applyRefraction: false,
  );
  return (
    riseJd: solar.rise,
    transitJd: solar.noon,
    setJd: solar.set,
    transitAltitudeDeg: horizontal.trueAltitudeDeg,
  );
}

/// Seconds of day for lunar rise/transit/set; `null` means no crossing.
typedef LunarDaySeconds = ({
  double? riseSeconds,
  double? transitSeconds,
  double? setSeconds,
});

/// Lunar rise, transit and set for the UT day beginning at [jd0].
///
/// Uses Meeus eq. 15.1–15.4 with the uncorrected geocentric Moon position and
/// the parallax-dependent standard altitude. At polar latitudes, where no
/// solution exists, all components are `null` rather than a guess.
LunarDaySeconds lunarDaySecondsAt({
  required double jd0,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  final utcMidnight = time.utcFromJd(jd0);
  final deltaTSec = time.deltaTSeconds(utcMidnight);
  final th0 = sidereal.apparent0UT(jd0);
  try {
    final lunar = rise.moonTimes(
      jd0,
      latitudeDeg * _rad,
      -longitudeEastDeg * _rad,
      deltaTSec,
      th0,
      (jde) {
        final n = nutation.nutation(jde);
        final eps = nutation.meanObliquity(jde) + n.dEps;
        final p = moonposition.position(jde);
        final eq = coord.eclToEq(p.lon, p.lat, math.sin(eps), math.cos(eps));
        return (
          ra: eq.ra,
          dec: eq.dec,
          parallax: moonposition.parallax(p.delta),
        );
      },
    );
    return (
      riseSeconds: lunar?.rise,
      transitSeconds: lunar?.transit,
      setSeconds: lunar?.set,
    );
  } on Object {
    return (riseSeconds: null, transitSeconds: null, setSeconds: null);
  }
}
