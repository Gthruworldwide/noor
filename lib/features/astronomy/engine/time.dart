/// Julian-date, dynamical-time and sidereal-time conversions for the local
/// astronomy engine. No network access and no wall-clock reads here.
///
/// References and expected accuracy:
/// * Meeus, *Astronomical Algorithms*, 2nd ed. (1998), ch. 7 "Julian Day",
///   eq. 7.1–7.3; ch. 12 "Sidereal Time", eq. 12.1–12.4. Julian dates are exact
///   to double precision (~20 μs at present epochs).
/// * Espenak & Meeus, *Five Millennium Canon of Solar Eclipses*, "Polynomial
///   Expressions for Delta T" — NASA
///   https://eclipse.gsfc.nasa.gov/SEcat5/deltatpoly.html (read 2026-11-27).
///   The polynomial reproduces tabulated ΔT within 4 s for -500…+500 and
///   within about 1 s for 1900…2000. Values after 2050 are extrapolations and
///   must be treated as uncertain (minutes), never as observed fact.
library;

import 'package:astronomia/julian.dart' as julian;
import 'package:astronomia/sidereal.dart' as sidereal;

export 'package:astronomia/julian.dart' show j2000, julianCentury;

/// Julian Day Number at 0h UT for the Gregorian date in [utc].
double jdFromUtc(DateTime utc) {
  final u = utc.toUtc();
  final fraction =
      (u.hour + u.minute / 60 + u.second / 3600 + u.microsecond / 3600000000) /
      24.0;
  return julian.calendarGregorianToJD(u.year, u.month, u.day + fraction);
}

/// Inverse of [jdFromUtc], returned in UTC with microsecond precision.
DateTime utcFromJd(double jd) {
  final calendar = julian.jdToCalendar(jd);
  final wholeDay = calendar.day.floor();
  final microseconds = ((calendar.day - wholeDay) * 86400000000).round();
  return DateTime.utc(
    calendar.year,
    calendar.month,
    wholeDay,
  ).add(Duration(microseconds: microseconds));
}

/// Julian Ephemeris Day: UT Julian date plus ΔT (Meeus ch. 10, eq. 10.1).
double jdeFromUtc(DateTime utc) {
  final jd = jdFromUtc(utc);
  return jd + deltaTSeconds(utc) / 86400.0;
}

/// Converts a JDE back to UTC by iterating the Espenak–Meeus ΔT expression.
///
/// Two iterations are enough: ΔT changes by less than 0.02 s per day in the
/// supported era, so the residual error is far below one millisecond.
DateTime utcFromJde(double jde) {
  var utc = utcFromJd(jde);
  for (var i = 0; i < 2; i++) {
    utc = utcFromJd(jde - deltaTSeconds(utc) / 86400.0);
  }
  return utc;
}

/// Decimal year used by the Espenak–Meeus ΔT polynomials:
/// `y = year + (month - 0.5) / 12` (middle of the month).
double decimalYear(DateTime utc) {
  final u = utc.toUtc();
  return u.year + (u.month - 0.5) / 12.0;
}

double _horner(double x, List<double> coefficients) {
  var result = coefficients.last;
  for (var i = coefficients.length - 2; i >= 0; i--) {
    result = result * x + coefficients[i];
  }
  return result;
}

/// ΔT = TT - UT in seconds, Espenak & Meeus multi-term expressions.
///
/// Supported range -1999…+3000. Outside that range the closest branch is
/// extended, but results are documented as extrapolations in
/// `docs/ASTRONOMY.md`.
double deltaTSeconds(DateTime utc) {
  final y = decimalYear(utc);
  late double dt;

  if (y < -500) {
    final u = (y - 1820) / 100.0;
    dt = -20 + 32 * u * u;
  } else if (y < 500) {
    dt = _horner(y / 100.0, const <double>[
      10583.6,
      -1014.41,
      33.78311,
      -5.952053,
      -0.1798452,
      0.022174192,
      0.0090316521,
    ]);
  } else if (y < 1600) {
    dt = _horner((y - 1000) / 100.0, const <double>[
      1574.2,
      -556.01,
      71.23472,
      0.319781,
      -0.8503463,
      -0.005050998,
      0.0083572073,
    ]);
  } else if (y < 1700) {
    final t = y - 1600;
    dt = 120 - 0.9808 * t - 0.01532 * t * t + t * t * t / 7129;
  } else if (y < 1800) {
    final t = y - 1700;
    dt =
        8.83 +
        0.1603 * t -
        0.0059285 * t * t +
        0.00013336 * t * t * t -
        t * t * t * t / 1174000;
  } else if (y < 1860) {
    dt = _horner(y - 1800, const <double>[
      13.72,
      -0.332447,
      0.0068612,
      0.0041116,
      -0.00037436,
      0.0000121272,
      -0.0000001699,
      0.000000000875,
    ]);
  } else if (y < 1900) {
    dt = _horner(y - 1860, const <double>[
      7.62,
      0.5737,
      -0.251754,
      0.01680668,
      -0.0004473624,
      1 / 233174,
    ]);
  } else if (y < 1920) {
    dt = _horner(y - 1900, const <double>[
      -2.79,
      1.494119,
      -0.0598939,
      0.0061966,
      -0.000197,
    ]);
  } else if (y < 1941) {
    dt = _horner(y - 1920, const <double>[
      21.20,
      0.84493,
      -0.076100,
      0.0020936,
    ]);
  } else if (y < 1961) {
    final t = y - 1950;
    dt = 29.07 + 0.407 * t - t * t / 233 + t * t * t / 2547;
  } else if (y < 1986) {
    final t = y - 1975;
    dt = 45.45 + 1.067 * t - t * t / 260 - t * t * t / 718;
  } else if (y < 2005) {
    dt = _horner(y - 2000, const <double>[
      63.86,
      0.3345,
      -0.060374,
      0.0017275,
      0.000651814,
      0.00002373599,
    ]);
  } else if (y < 2050) {
    final t = y - 2000;
    dt = 62.92 + 0.32217 * t + 0.005589 * t * t;
  } else if (y < 2150) {
    final u = (y - 1820) / 100.0;
    dt = -20 + 32 * u * u - 0.5628 * (2150 - y);
  } else {
    final u = (y - 1820) / 100.0;
    dt = -20 + 32 * u * u;
  }

  // The Canon applies a lunar-ephemeris correction outside 1955…2005.
  if (y < 1955 || y > 2005) {
    final c = -0.000012932 * (y - 1955) * (y - 1955);
    dt += c;
  }
  return dt;
}

/// Greenwich mean sidereal time at [jd] (UT), in seconds of day [0, 86400).
double gmstSeconds(double jd) => _modDay(sidereal.mean(jd));

/// Greenwich apparent sidereal time at [jd] (UT), in seconds of day.
double gmstApparentSeconds(double jd) => _modDay(sidereal.apparent(jd));

/// Local mean sidereal time in seconds, longitude positive **east**.
double lmstSeconds({required double jd, required double longitudeEastDeg}) =>
    _modDay(gmstSeconds(jd) + longitudeEastDeg * 240.0);

/// Local apparent sidereal time in seconds, longitude positive **east**.
double lmstApparentSeconds({
  required double jd,
  required double longitudeEastDeg,
}) => _modDay(gmstApparentSeconds(jd) + longitudeEastDeg * 240.0);

double _modDay(double seconds) {
  final r = seconds % 86400.0;
  return r < 0 ? r + 86400.0 : r;
}
