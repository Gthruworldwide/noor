/// Sirius (Sopdet) heliacal-rising criteria for Memphis/Cairo latitudes.
///
/// This is an **educational estimate**, not a promise of visibility. It uses
/// documented `arcus visionis` thresholds and delegates all Meeus algorithms
/// to the public `astronomia` modules (`solar`, `precess`, `coord`, `sidereal`,
/// `deltat`, `julian`). No threshold is widened to make a date appear.
///
/// References:
/// * Rita Gautschy, University of Basel, "The star Sirius in ancient Egypt
///   and Babylonia", https://www.gautschy.ch/~rita/archast/sirius/siriuseng.htm
///   (mean `arcus visionis` ≈ 10° in ancient Lower Egypt; read 2026-11-28).
/// * IMCCE/Paris Observatory, "Heliacal rising of Sirius (Sôthis)",
///   https://promenade.imcce.fr/en/pages6/724.html (Sirius first visibility
///   often with Sun near −7° and Sirius at +2°…+3°; read 2026-11-28).
/// * SIMBAD/Hipparcos astrometry for Sirius A,
///   https://simbad.u-strasbg.fr/simbad/sim-id?Ident=Sirius
///
/// Equations: proper motion plus precession uses Meeus ch. 21 as implemented
/// by `precess.position`; horizontal altitude uses `coord.eqToHz` with apparent
/// sidereal time. The visibility test is the documented criterion
/// `h_sun ≤ −arcus` and `h_Sirius ≥ starAltitudeMin`, while Sirius is still
/// east of the meridian (negative hour angle).
///
/// Accuracy: the astronomical coordinates are the documented `astronomia`
/// accuracy; the historical criterion itself is uncertain because ancient
/// ΔT, atmospheric transparency and the star's proper motion are not known to
/// observer precision. Results are therefore labelled as estimates.
///
/// Example:
/// ```dart
/// final rising = siriusHeliacalRising(
///   year: 2026,
///   latitudeDeg: cairoLatitudeDeg,
///   criterion: HeliacalCriterion.gautschyLowerEgypt,
/// );
/// print(rising?.dateUtc.toIso8601String());
/// ```
library;

import 'dart:math' as math;

import 'package:astronomia/coord.dart' as coord;
import 'package:astronomia/deltat.dart' as deltat;
import 'package:astronomia/julian.dart' as julian;
import 'package:astronomia/precess.dart' as precess;
import 'package:astronomia/sidereal.dart' as sidereal;
import 'package:astronomia/solar.dart' as solar;

import 'civil_calendar.dart' show modelEstimateNoteAr;

const double _deg = 180 / math.pi;
const double _rad = math.pi / 180;
const double _masToRad = math.pi / (180 * 3600 * 1000);

/// Traditional latitude of Memphis, Egypt, in degrees north.
const double memphisLatitudeDeg = 29.8489;

/// Latitude used by the app's explicit Cairo fallback, in degrees north.
const double cairoLatitudeDeg = 30.0444;

/// Longitude used by the app's explicit Cairo fallback, degrees east.
const double cairoLongitudeEastDeg = 31.2357;

/// J2000 right ascension of Sirius A in hours (06h 45m 08.917s).
const double siriusRaJ2000Hours = 6.7524760;

/// J2000 declination of Sirius A in degrees (−16° 42′ 58.02″).
const double siriusDecJ2000Deg = -16.7161161;

/// SIMBAD `pmra` for Sirius A, mas/year; SIMBAD reports µα·cosδ.
const double siriusPmRaCosDecMasPerYear = -546.01;

/// SIMBAD `pmdec` for Sirius A, mas/year.
const double siriusPmDecMasPerYear = -1221.48;

/// A documented first-visibility threshold pair.
class HeliacalCriterion {
  /// Creates a documented visibility-threshold pair.
  const HeliacalCriterion({
    required this.id,
    required this.arabicName,
    required this.sunAltitudeMaxDeg,
    required this.starAltitudeMinDeg,
    required this.sourceName,
    required this.sourceUrl,
  });

  /// Stable identifier of the criterion.
  final String id;

  /// Arabic name shown with results.
  final String arabicName;

  /// Latest (least negative) solar altitude allowed, in degrees.
  final double sunAltitudeMaxDeg;

  /// Lowest Sirius altitude allowed, in degrees.
  final double starAltitudeMinDeg;

  /// Short name of the published source.
  final String sourceName;

  /// HTTPS URL of the published source.
  final String sourceUrl;

  /// Gautschy's mean `arcus visionis` ≈ 10° for ancient Lower Egypt, combined
  /// with IMCCE's conservative Sirius altitude of +2°.
  static const HeliacalCriterion gautschyLowerEgypt = HeliacalCriterion(
    id: 'gautschyLowerEgypt',
    arabicName: 'معايير غوتشكي لمصر السفلى',
    sunAltitudeMaxDeg: -10,
    starAltitudeMinDeg: 2,
    sourceName: 'Gautschy / University of Basel; IMCCE',
    sourceUrl: 'https://promenade.imcce.fr/en/pages6/724.html',
  );

  /// IMCCE's stated Cairo/Paris-Observatory pair: Sun ≈ −7°, Sirius +2.5°.
  static const HeliacalCriterion imcceCairo = HeliacalCriterion(
    id: 'imcceCairo',
    arabicName: 'معايير معهد الميكانيكا السماوية والحساب الفلكي',
    sunAltitudeMaxDeg: -7,
    starAltitudeMinDeg: 2.5,
    sourceName: 'IMCCE / Paris Observatory',
    sourceUrl: 'https://promenade.imcce.fr/en/pages6/724.html',
  );

  /// Plain-data representation of the criterion and its source.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'arabicName': arabicName,
    'sunAltitudeMaxDeg': sunAltitudeMaxDeg,
    'starAltitudeMinDeg': starAltitudeMinDeg,
    'sourceName': sourceName,
    'sourceUrl': sourceUrl,
  };
}

/// Apparent equatorial place of Sirius A at a Julian epoch.
///
/// [epoch] is a Julian year such as `2026.61`, not a Julian Day. Proper motion
/// is applied before the Meeus ch. 21 precession matrix, as in
/// `precess.position`. Example: `siriusEquatorialAtEpoch(epoch: 2000.0)`.
({double raDeg, double raRad, double decDeg, double decRad})
siriusEquatorialAtEpoch({required double epoch}) {
  final raRad0 = siriusRaJ2000Hours * 15 * _rad;
  final decRad0 = siriusDecJ2000Deg * _rad;
  // SIMBAD pmRA is µα·cosδ, so divide by cosδ to obtain dα/dt.
  final mAlpha = siriusPmRaCosDecMasPerYear / math.cos(decRad0) * _masToRad;
  final mDelta = siriusPmDecMasPerYear * _masToRad;
  final moved = precess.position(
    raRad0,
    decRad0,
    2000.0,
    epoch,
    mAlpha,
    mDelta,
  );
  return (
    raDeg: (moved.ra * _deg) % 360,
    raRad: moved.ra,
    decDeg: moved.dec * _deg,
    decRad: moved.dec,
  );
}

/// One deterministic heliacal-rising estimate.
class HeliacalEstimate {
  /// Creates an estimate from the criterion and its computed geometry.
  const HeliacalEstimate({
    required this.dateUtc,
    required this.julianDay,
    required this.firstMatchingMinuteUtc,
    required this.criterion,
    required this.sunAltitudeDeg,
    required this.starAltitudeDeg,
    required this.siriusRaDeg,
    required this.siriusDecDeg,
    required this.epoch,
    required this.arcusVisionisDeg,
  });

  /// UTC calendar day on which the criterion was first met.
  final DateTime dateUtc;

  /// Julian Day of [firstMatchingMinuteUtc].
  final double julianDay;

  /// Minute of the first UTC day on which the criterion is met.
  final DateTime firstMatchingMinuteUtc;

  /// Criterion used for the search.
  final HeliacalCriterion criterion;

  /// Solar altitude at the first matching minute, in degrees.
  final double sunAltitudeDeg;

  /// Sirius altitude at the first matching minute, in degrees.
  final double starAltitudeDeg;

  /// Computed Sirius right ascension, in degrees.
  final double siriusRaDeg;

  /// Computed Sirius declination, in degrees.
  final double siriusDecDeg;

  /// Julian epoch used for the Sirius place.
  final double epoch;

  /// Effective `arcus visionis` used for this run, in degrees.
  final double arcusVisionisDeg;

  /// Required historical-estimate label plus the chosen criterion.
  String get noteAr =>
      '$modelEstimateNoteAr بمعايير ${criterion.arabicName} (قوس الرؤية '
      '$arcusVisionisDeg°)؛ لا وعد برؤية ليلة بعينها.';

  /// Plain-data representation including the required estimate caveat.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'dateUtc': dateUtc.toIso8601String(),
    'julianDay': julianDay,
    'firstMatchingMinuteUtc': firstMatchingMinuteUtc.toIso8601String(),
    'criterion': criterion.toJson(),
    'sunAltitudeDeg': sunAltitudeDeg,
    'starAltitudeDeg': starAltitudeDeg,
    'siriusRaDeg': siriusRaDeg,
    'siriusDecDeg': siriusDecDeg,
    'epoch': epoch,
    'arcusVisionisDeg': arcusVisionisDeg,
    'noteAr': noteAr,
  };
}

/// First date in [year] whose pre-dawn geometry satisfies [criterion] at
/// [latitudeDeg] / [longitudeEastDeg]. Returns `null` if none is found.
///
/// Supported latitude range is 15°…50° north (Memphis/Cairo band); outside it
/// the function throws because a Nile-valley criterion must not be reused for
/// another climate. Supported years are 1…2100. [arcusVisionisDeg] defaults to
/// the documented mean of 10° for ancient Lower Egypt and may be adjusted in
/// the range 3…15°; it overrides the criterion's solar threshold.
///
/// Expected accuracy: limited by the published visibility criterion and by
/// ancient ΔT, not by the coordinate algorithms. The result is always labelled
/// `تقدير نموذجي حسب المعاملات`.
///
/// Example: `siriusHeliacalRising(year: 2026, latitudeDeg: cairoLatitudeDeg)`.
HeliacalEstimate? siriusHeliacalRising({
  required int year,
  required double latitudeDeg,
  double longitudeEastDeg = cairoLongitudeEastDeg,
  HeliacalCriterion criterion = HeliacalCriterion.gautschyLowerEgypt,
  double arcusVisionisDeg = 10,
}) {
  if (year < 1 || year > 2100) {
    throw ArgumentError.value(year, 'year', 'Supported range is 1..2100');
  }
  if (latitudeDeg < 15 || latitudeDeg > 50) {
    throw ArgumentError.value(
      latitudeDeg,
      'latitudeDeg',
      'Criterion is validated only for 15..50° N',
    );
  }
  if (arcusVisionisDeg < 3 || arcusVisionisDeg > 15) {
    throw ArgumentError.value(
      arcusVisionisDeg,
      'arcusVisionisDeg',
      'Documented range is 3..15 degrees',
    );
  }
  final sunAltitudeMaxDeg = -arcusVisionisDeg;

  final latRad = latitudeDeg * _rad;
  final lonRad = longitudeEastDeg * _rad;

  for (var month = 6; month <= 10; month++) {
    final days = _daysInMonth(year, month);
    for (var day = 1; day <= days; day++) {
      for (var minute = 0; minute < 24 * 60; minute += 10) {
        final utc = DateTime.utc(year, month, day, minute ~/ 60, minute % 60);
        final jd = _jdFromUtc(utc);
        final jde = jd + _deltaTSeconds(utc) / 86400;
        final siderealSeconds = sidereal.apparent(jd);
        final stRad = siderealSeconds / 86400 * 2 * math.pi;
        final sun = solar.apparentEquatorial(jde);
        final epoch = 2000.0 + (jd - 2451545.0) / 365.25;
        final star = siriusEquatorialAtEpoch(epoch: epoch);

        final sunAltitude =
            coord.eqToHz(sun.ra, sun.dec, latRad, -lonRad, stRad).alt * _deg;
        final starAltitude =
            coord.eqToHz(star.raRad, star.decRad, latRad, -lonRad, stRad).alt *
            _deg;
        final hourAngle = _wrapSigned(
          siderealSeconds / 240 + longitudeEastDeg - star.raDeg,
        );
        if (sunAltitude > sunAltitudeMaxDeg ||
            starAltitude < criterion.starAltitudeMinDeg ||
            hourAngle >= 0 ||
            hourAngle <= -150) {
          continue;
        }
        return HeliacalEstimate(
          dateUtc: DateTime.utc(year, month, day),
          julianDay: jd,
          firstMatchingMinuteUtc: utc,
          criterion: criterion,
          sunAltitudeDeg: sunAltitude,
          starAltitudeDeg: starAltitude,
          siriusRaDeg: star.raDeg,
          siriusDecDeg: star.decDeg,
          epoch: epoch,
          arcusVisionisDeg: arcusVisionisDeg,
        );
      }
    }
  }
  return null;
}

int _daysInMonth(int year, int month) {
  const leapYear = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  const commonYear = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  final isLeap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
  return (isLeap ? leapYear : commonYear)[month - 1];
}

double _jdFromUtc(DateTime utc) => julian.calendarGregorianToJD(
  utc.year,
  utc.month,
  utc.day + (utc.hour + utc.minute / 60 + utc.second / 3600) / 24,
);

double _decimalYearForDeltaT(DateTime utc) =>
    utc.year + (utc.month - 0.5) / 12.0;

/// ΔT selection only; the polynomials themselves come from
/// `package:astronomia/deltat.dart`.
double _deltaTSeconds(DateTime utc) {
  final y = _decimalYearForDeltaT(utc);
  final jd = _jdFromUtc(utc);
  if (y < 948) return deltat.polyBefore948(y);
  if (y < 1600) return deltat.poly948to1600(y);
  if (y >= 1620 && y < 1800) return deltat.interp10A(jd);
  if (y >= 1800 && y < 1900) return deltat.poly1800to1899(jd);
  if (y >= 1900 && y < 1997) return deltat.poly1900to1997(jd);
  if (y >= 1997 && y <= 2010) return deltat.interp10A(jd);
  return deltat.polyAfter2000(y);
}

double _wrapSigned(double degrees) {
  var d = degrees % 360;
  if (d > 180) d -= 360;
  if (d <= -180) d += 360;
  return d;
}
