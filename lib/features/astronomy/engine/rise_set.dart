/// Rise, transit and set times following Meeus ch. 15.
///
/// References: Meeus, *Astronomical Algorithms*, 2nd ed. (1998), ch. 15
/// "Rising, Transit and Setting" (eq. 15.1–15.4), ch. 16 (refraction) and
/// ch. 25 (solar semidiameter). The standard altitude `h0` is chosen per body:
/// * Sun: -0°50′ (upper limb + mean refraction, ch. 15);
/// * Moon: `0.7275 × parallax − 0°34′` (eq. 15.4);
/// * planets: -0°34′ (stellar limit, mean refraction).
///
/// The public day APIs search the true-altitude curve on the absolute UTC
/// timeline: five-minute sampling brackets each horizon crossing and a
/// 40-step bisection refines it. This matches the Worker's one-day
/// `SearchRiseSet`/`SearchHourAngle` window and keeps a moonset just after
/// midnight on the day it is actually seen. [riseSetTransitFromCoordinates]
/// is the Meeus eq. 15.2–15.4 helper kept for the published worked example.
/// At polar latitudes, where no solution exists, the APIs return `null`
/// rather than inventing a time. Implemented entirely offline through
/// `astronomia 1.1.1`.
library;

import 'dart:math' as math;

import 'package:astronomia/interpolation.dart' as interpolation;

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

const double _secondsPerDay = 86400;
const double _secondsPerDeg = 240;

double _modSeconds(double seconds) {
  final value = seconds % _secondsPerDay;
  return value < 0 ? value + _secondsPerDay : value;
}

double _siderealAt(double th0, double seconds) =>
    _modSeconds(th0 + seconds * 360.985647 / 360);

/// Refines rise/transit/set from three days of apparent equatorial positions.
///
/// This follows Meeus eq. 15.2–15.4 but brackets and bisects each horizon
/// crossing instead of applying a single hour-angle correction: the latter,
/// used by the upstream convenience helper, is insufficient for the Moon,
/// whose declination changes quickly enough to shift moonrise by ~an hour.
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

  final lat = latitudeDeg * _rad;
  final lon = -longitudeEastDeg * _rad;
  final h0 = standardAltitude * _rad;
  final ra3 = raDeg3.map((v) => v * _rad).toList();
  final dec3 = decDeg3.map((v) => v * _rad).toList();
  final cosH =
      (math.sin(h0) - math.sin(lat) * math.sin(dec3[1])) /
      (math.cos(lat) * math.cos(dec3[1]));
  if (cosH < -1 || cosH > 1) {
    return (riseSeconds: null, transitSeconds: null, setSeconds: null);
  }

  final alphaInterp = interpolation.Len3(-_secondsPerDay, _secondsPerDay, ra3);
  final decInterp = interpolation.Len3(-_secondsPerDay, _secondsPerDay, dec3);
  final th0 = apparentSiderealSecondsAt0Ut;
  final meanTransit = _modSeconds(
    (lon + ra3[1]) * _secondsPerDeg * 180 / math.pi - th0,
  );

  double refineTransit(double seconds) {
    // Meeus eq. 15.2: one correction is enough for transit because the Sun's
    // and Moon's right ascension varies smoothly near the meridian. Iterating
    // an already modulo-wrapped hour angle can jump to the opposite crossing.
    final alpha = alphaInterp.interpolateX(seconds + deltaTSec);
    final hourAngle =
        -((lon + alpha) * _secondsPerDeg * 180 / math.pi -
            _siderealAt(th0, seconds));
    return _modSeconds(seconds - hourAngle);
  }

  final transit = refineTransit(meanTransit);

  double altitudeAt(double seconds) {
    final alpha = alphaInterp.interpolateX(seconds + deltaTSec);
    final dec = decInterp.interpolateX(seconds + deltaTSec);
    final hourAngleSeconds =
        -((lon + alpha) * _secondsPerDeg * 180 / math.pi -
            _siderealAt(th0, seconds));
    final hourAngle = hourAngleSeconds / _secondsPerDeg * _rad;
    return math.asin(
      math.sin(lat) * math.sin(dec) +
          math.cos(lat) * math.cos(dec) * math.cos(hourAngle),
    );
  }

  /// Brackets a real horizon crossing by sampling five-minute steps, then
  /// bisects it. Newton iteration alone can converge to the adjacent crossing
  /// for the Moon, whose declination changes rapidly near the horizon.
  double? refineCrossing(double from, double to, {required bool rising}) {
    const step = 300.0;
    double? previousTime;
    double? previousDelta;
    double? left;
    double? right;
    for (var seconds = from; seconds <= to; seconds += step) {
      final delta = altitudeAt(seconds) - h0;
      if (previousDelta != null && previousTime != null) {
        if (rising && previousDelta <= 0 && delta > 0) {
          left = previousTime;
          right = seconds; // keep the crossing nearest the transit
        } else if (!rising && previousDelta >= 0 && delta < 0) {
          left = previousTime;
          right = seconds;
          break;
        }
      }
      previousTime = seconds;
      previousDelta = delta;
    }
    if (left == null || right == null) return null;
    var low = left;
    var high = right;
    for (var i = 0; i < 40; i++) {
      final middle = (low + high) / 2;
      final above = altitudeAt(middle) > h0;
      if (rising ? above : !above) {
        high = middle;
      } else {
        low = middle;
      }
    }
    return _modSeconds((low + high) / 2);
  }

  return (
    riseSeconds: refineCrossing(transit - 18 * 3600, transit, rising: true),
    transitSeconds: transit,
    setSeconds: refineCrossing(transit, transit + 18 * 3600, rising: false),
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

double _jdeAtJd(double jd) =>
    jd + time.deltaTSeconds(time.utcFromJd(jd)) / _secondsPerDay;

/// True (unrefracted) altitude at an arbitrary UT instant. The standard
/// altitude `h0` already contains mean refraction, so comparing true altitude
/// with `h0` on the same absolute timeline avoids modulo-day ambiguity.
double _trueAltitudeAt({
  required SkyBodyId body,
  required double jd,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  final position = _equatorialAtJde(body, _jdeAtJd(jd));
  return coordinates
      .equatorialToHorizontal(
        raDeg: position.ra / _rad,
        decDeg: position.dec / _rad,
        latitudeDeg: latitudeDeg,
        longitudeEastDeg: longitudeEastDeg,
        jd: jd,
        applyRefraction: false,
      )
      .trueAltitudeDeg;
}

typedef DayAltitudeEvents = ({
  double? riseJd,
  double? transitJd,
  double? setJd,
  double standardAltitudeDeg,
});

/// Finds rise, transit and set that actually occur in `[jd0, jdEnd)`.
///
/// `jdEnd` is explicit so callers can pass a local civil day whose UTC
/// duration may be 23, 24 or 25 hours across a daylight-saving transition.
/// Five-minute sampling brackets each crossing of `h0` and of the hour angle
/// zero, then 40 bisection steps refine rise, set and transit.

DayAltitudeEvents _dayEventsByAltitude({
  required SkyBodyId body,
  required double jd0,
  required double jdEnd,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  if (!jd0.isFinite || !jdEnd.isFinite || jdEnd <= jd0) {
    throw ArgumentError.value((jd0, jdEnd), 'jd0/jdEnd', 'Invalid day window');
  }
  const step = 5 / 1440;
  final end = jdEnd;
  final parallaxDeg = body == SkyBodyId.moon
      ? moon.moonParallaxDeg(
          moon.moonPositionAtJde(_jdeAtJd((jd0 + jdEnd) / 2)).distanceKm,
        )
      : 0.0;
  final h0 = standardAltitudeDeg(body, parallaxDeg: parallaxDeg);
  double altitudeAt(double jd) => _trueAltitudeAt(
    body: body,
    jd: jd,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
  );
  double hourAngleAt(double jd) {
    final position = _equatorialAtJde(body, _jdeAtJd(jd));
    final lstDeg = time.gmstApparentSeconds(jd) / 240 + longitudeEastDeg;
    var hourAngle = (lstDeg - position.ra / _rad) % 360;
    if (hourAngle > 180) hourAngle -= 360;
    if (hourAngle <= -180) hourAngle += 360;
    return hourAngle;
  }

  var previousJd = jd0;
  var previousDelta = altitudeAt(jd0) - h0;
  var previousHourAngle = hourAngleAt(jd0);
  double? riseLeft;
  double? riseRight;
  double? setLeft;
  double? setRight;
  double? transitLeft;
  double? transitRight;

  while (previousJd < end) {
    final candidateJd = previousJd + step;
    final jd = candidateJd < end ? candidateJd : end;
    final delta = altitudeAt(jd) - h0;
    final hourAngle = hourAngleAt(jd);
    if (previousDelta <= 0 && delta > 0 && riseLeft == null) {
      riseLeft = previousJd;
      riseRight = jd;
    }
    if (previousDelta >= 0 && delta < 0 && setLeft == null) {
      setLeft = previousJd;
      setRight = jd;
    }
    if (previousHourAngle <= 0 && hourAngle > 0 && transitLeft == null) {
      transitLeft = previousJd;
      transitRight = jd;
    }
    previousJd = jd;
    previousDelta = delta;
    previousHourAngle = hourAngle;
  }

  double? refineCrossing(double? left, double? right, {required bool rising}) {
    if (left == null || right == null) return null;
    var low = left;
    var high = right;
    for (var i = 0; i < 40; i++) {
      final middle = (low + high) / 2;
      final above = altitudeAt(middle) > h0;
      if (rising ? above : !above) {
        high = middle;
      } else {
        low = middle;
      }
    }
    return (low + high) / 2;
  }

  double? transitJd;
  if (transitLeft != null && transitRight != null) {
    var low = transitLeft;
    var high = transitRight;
    for (var i = 0; i < 40; i++) {
      final middle = (low + high) / 2;
      if (hourAngleAt(middle) > 0) {
        high = middle;
      } else {
        low = middle;
      }
    }
    transitJd = (low + high) / 2;
  }

  return (
    riseJd: refineCrossing(riseLeft, riseRight, rising: true),
    transitJd: transitJd,
    setJd: refineCrossing(setLeft, setRight, rising: false),
    standardAltitudeDeg: h0,
  );
}

/// Rise/transit/set on the UT date of [utcDate], in UTC.
///
/// [longitudeEastDeg] is positive east. `null` components mean the body does
/// not rise or set on that UTC date (circumpolar, never rises, or the crossing
/// falls on an adjacent date), not "unknown".
RiseSetTimes riseSetTransitForUtcDate({
  required DateTime utcDate,
  required SkyBodyId body,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  final midnight = DateTime.utc(utcDate.year, utcDate.month, utcDate.day);
  final events = _dayEventsByAltitude(
    body: body,
    jd0: time.jdFromUtc(midnight),
    jdEnd: time.jdFromUtc(midnight.add(const Duration(days: 1))),
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
  );
  DateTime? toUtc(double? jd) => jd == null ? null : time.utcFromJd(jd);
  return RiseSetTimes(
    riseUtc: toUtc(events.riseJd),
    transitUtc: toUtc(events.transitJd),
    setUtc: toUtc(events.setJd),
    standardAltitudeDeg: events.standardAltitudeDeg,
  );
}

/// Refined solar events within the requested UTC or caller-supplied civil day.
///
/// The same absolute-altitude search is used for the Sun and Moon. `jdEnd`
/// defaults to 24 hours after `jd0`, but a local civil day may be 23 or
/// 25 hours when daylight saving changes. Rise/set use the Sun's standard
/// upper-limb altitude of `-0°50′`.
typedef SolarDayJdTimes = ({
  double? riseJd,
  double? transitJd,
  double? setJd,
  double? transitAltitudeDeg,
});

SolarDayJdTimes solarDayJdAt({
  required double jd0,
  double? jdEnd,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  final end = jdEnd ?? jd0 + 1;
  final events = _dayEventsByAltitude(
    body: SkyBodyId.sun,
    jd0: jd0,
    jdEnd: end,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
  );
  final transit = events.transitJd;
  return (
    riseJd: events.riseJd,
    transitJd: transit,
    setJd: events.setJd,
    transitAltitudeDeg: transit == null
        ? null
        : _trueAltitudeAt(
            body: SkyBodyId.sun,
            jd: transit,
            latitudeDeg: latitudeDeg,
            longitudeEastDeg: longitudeEastDeg,
          ),
  );
}

/// Seconds of day for lunar rise/transit/set within the requested UT day;
/// `null` means no crossing belongs to that day.
typedef LunarDaySeconds = ({
  double? riseSeconds,
  double? transitSeconds,
  double? setSeconds,
});

/// Lunar rise, transit and set within the day window beginning at [jd0].
///
/// Uses the same absolute-day altitude crossing search as
/// [riseSetTransitForUtcDate], with Meeus eq. 15.4's parallax-dependent
/// standard altitude. `jdEnd` may describe a 23/24/25-hour local civil day.
/// Returned seconds are measured from [jd0] and are not wrapped at midnight.
LunarDaySeconds lunarDaySecondsAt({
  required double jd0,
  double? jdEnd,
  required double latitudeDeg,
  required double longitudeEastDeg,
}) {
  final events = _dayEventsByAltitude(
    body: SkyBodyId.moon,
    jd0: jd0,
    jdEnd: jdEnd ?? jd0 + 1,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
  );
  double? seconds(double? jd) =>
      jd == null ? null : (jd - jd0) * _secondsPerDay;
  return (
    riseSeconds: seconds(events.riseJd),
    transitSeconds: seconds(events.transitJd),
    setSeconds: seconds(events.setJd),
  );
}
