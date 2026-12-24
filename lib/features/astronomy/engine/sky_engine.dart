/// The single app-facing astronomy facade.
///
/// Screens, domain/data code and tests call only the static methods and the
/// model types exported here. Meeus series come from the pinned public
/// `astronomia 1.1.1` modules (`package:astronomia/<module>.dart`, never
/// `src/`); IAU-boundary, Sirius-criterion, Sothic and aspect-search support
/// comes from the pure-Dart `maadelat` package. Coptic conversion is delegated
/// to `kiahk` by `coptic.dart`. No method performs I/O, reads the clock, calls
/// a network service or returns interpretive text.
///
/// Conventions: angles are degrees, longitudes passed in are positive east,
/// positions are geocentric apparent referred to the true equinox of date, and
/// event instants are UTC unless the name says `local`. Tolerances and frames
/// are collected in `docs/ASTRONOMY.md`.
///
/// Example:
/// ```dart
/// final sun = SkyEngine.bodyPosition(SkyBodyId.sun, DateTime.utc(2027, 3, 10));
/// final separation = SkyEngine.angularSeparationDeg(
///   SkyBodyId.sun,
///   SkyBodyId.moon,
///   DateTime.utc(2027, 3, 10),
/// );
/// final orion = SkyEngine.iauConstellation(raDeg: 83, decDeg: 7);
/// ```
library;

import 'dart:math' as math;

import 'package:astronomia/angle.dart' as angle;
import 'package:maadelat/maadelat.dart' as sky;

import 'aspects.dart' as aspects;
import 'coptic.dart' as coptic;
import 'coordinates.dart' as coordinates;
import 'moon.dart' as moon;
import 'planets.dart' as planets;
import 'rise_set.dart' as rise_set;
import 'models.dart';
import 'seasons.dart' as seasons;
import 'sun.dart' as sun;
import 'time.dart' as time;

export 'models.dart';

export 'coptic.dart'
    show CopticDate, egyptianCivilFromGregorian, gregorianFromEgyptianCivil;

export 'package:maadelat/maadelat.dart'
    show
        AspectFinding,
        AspectKind,
        ConstellationCatalog,
        HeliacalCriterion,
        HeliacalEstimate,
        IauConstellationCatalog;

const double _deg = 180 / math.pi;
const double _rad = math.pi / 180;

/// App-facing entry point for every local astronomical calculation.
abstract final class SkyEngine {
  // ---------------------------------------------------------------- time ---

  /// UTC → Julian Day (Meeus ch. 7, eq. 7.1–7.3); double precision ≈20 µs.
  /// Example: `SkyEngine.julianDay(DateTime.utc(2000, 1, 1, 12)) == 2451545.0`.
  static double julianDay(DateTime utc) => time.jdFromUtc(utc);

  /// Julian Day → UTC with microsecond precision (inverse of [julianDay]).
  static DateTime utcFromJulianDay(double jd) => time.utcFromJd(jd);

  /// UT → Julian Ephemeris Day: `JDE = JD + ΔT/86400` (Meeus ch. 10).
  static double julianEphemerisDay(DateTime utc) => time.jdeFromUtc(utc);

  /// JDE → UTC by iterating ΔT; post-2050 values remain uncertain estimates.
  static DateTime utcFromJulianEphemerisDay(double jde) => time.utcFromJde(jde);

  /// Julian Day of the exact local midnight that begins [localDate], in UT.
  ///
  /// Using local midnight (rather than the UTC date containing local noon)
  /// lets callers define a true local civil-day window, including timezones
  /// far from UTC and daylight-saving transitions.
  static double julianDayAt0hForLocalDate(DateTime localDate) {
    final localMidnight = DateTime(
      localDate.year,
      localDate.month,
      localDate.day,
    );
    return julianDay(localMidnight.toUtc());
  }

  /// ΔT = TT − UT in seconds (Espenak–Meeus, NASA ΔT polynomials).
  /// Supported range −1999…+3000; values after 2050 are extrapolations.
  static double deltaTSeconds(DateTime utc) => time.deltaTSeconds(utc);

  /// Decimal year `y = year + (month − 0.5)/12` used by the phase polynomials.
  static double decimalYear(DateTime utc) => time.decimalYear(utc);

  /// Fraction of the calendar year elapsed since 1 January 00:00 UTC.
  ///
  /// This is the convention used by the legacy `AstroTime.decimalYear` API;
  /// it starts at exactly `year` on 1 January. Unlike [decimalYear], it uses
  /// the real day count so it stays correct across leap years.
  static double fractionalYearSinceStartUtc(DateTime utc) {
    final u = utc.toUtc();
    final start = DateTime.utc(u.year);
    final end = DateTime.utc(u.year + 1);
    return u.year +
        u.difference(start).inMicroseconds /
            end.difference(start).inMicroseconds;
  }

  // ------------------------------------------------------------ positions ---

  /// Apparent geocentric position of [body] at [utc], true equinox of date.
  ///
  /// Delegates to Meeus ch. 25 (Sun), ch. 47 (Moon) and ch. 32–33 (planets).
  /// Accuracy is about 1″ for the Sun, 10″ in lunar longitude and <1″ for the
  /// five classical planets over 1900–2100.
  static GeocentricPosition bodyPosition(SkyBodyId body, DateTime utc) =>
      switch (body) {
        SkyBodyId.sun => sun.sunPositionAtUtc(utc),
        SkyBodyId.moon => moon.moonPositionAtUtc(utc),
        _ => planets.planetPositionAtUtc(body, utc),
      };

  /// Topocentric altitude/azimuth for a known position, site and instant.
  ///
  /// Equatorial → horizontal uses apparent sidereal time (Meeus ch. 12–13);
  /// azimuth is a compass bearing (north 0°, east 90°). Refraction follows
  /// Saemundsson eq. 16.6 for 10 °C / 1010 hPa and is never a weather claim.
  static HorizontalPosition horizontalPosition({
    required GeocentricPosition position,
    required DateTime utc,
    required double latitudeDeg,
    required double longitudeEastDeg,
    bool applyRefraction = true,
  }) => coordinates.equatorialToHorizontal(
    raDeg: position.raDeg,
    decDeg: position.decDeg,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
    jd: julianDay(utc),
    applyRefraction: applyRefraction,
  );

  /// True angular separation between two bodies in degrees.
  ///
  /// Uses the haversine form of the spherical cosine rule on apparent
  /// equatorial coordinates (`angle.sepHav`, Meeus ch. 17): stable at small
  /// angles and accurate to <1′ against an independent ephemeris.
  static double angularSeparationDeg(
    SkyBodyId first,
    SkyBodyId second,
    DateTime utc,
  ) {
    final a = bodyPosition(first, utc);
    final b = bodyPosition(second, utc);
    return angle.sepHav(
          a.raDeg * _rad,
          a.decDeg * _rad,
          b.raDeg * _rad,
          b.decDeg * _rad,
        ) *
        _deg;
  }

  /// Sun–body angular separation in degrees (Meeus ch. 36 definition).
  static double elongationDeg(SkyBodyId body, DateTime utc) =>
      angularSeparationDeg(SkyBodyId.sun, body, utc);

  /// Signed ecliptic-longitude difference `λ(first) − λ(second)` in (−180, 180].
  ///
  /// This is the configuration used by the educational aspects; it is not a
  /// three-dimensional separation and carries no astrological meaning.
  static double signedLongitudeDifferenceDeg(
    SkyBodyId first,
    SkyBodyId second,
    DateTime utc,
  ) {
    final raw =
        bodyPosition(first, utc).eclipticLongitudeDeg -
        bodyPosition(second, utc).eclipticLongitudeDeg;
    final wrapped = ((raw + 180) % 360 + 360) % 360 - 180;
    return wrapped == -0.0 ? 0.0 : wrapped;
  }

  /// Searches conjunction, quadrature, opposition and greatest elongation on
  /// a local calendar date; [kinds] optionally narrows the result.
  ///
  /// The detector lives in `maadelat` (bisection/ternary search on injected
  /// ephemeris providers). Orbs are fixed presentation windows, and the result
  /// contains no interpretation. Example:
  /// `SkyEngine.searchAspects(DateTime(2027, 3, 10))`.
  static List<SkyAspect> searchAspects(
    DateTime localDate, {
    Set<SkyAspectKind>? kinds,
  }) {
    final all = aspects.aspectsOnLocalDate(localDate);
    if (kinds == null) return all;
    return List<SkyAspect>.unmodifiable(
      all.where((aspect) => kinds.contains(aspect.kind)),
    );
  }

  // ------------------------------------------------------------------ moon ---

  /// Illumination, phase angle, signed elongation and approximate Moon age.
  /// Meeus ch. 47–48; the age is an educational approximation.
  static MoonPhaseState moonPhase(DateTime utc) => moon.moonPhaseAtUtc(utc);

  /// The four principal Moon phases whose UTC instant falls in [year].
  /// Meeus ch. 49 Table 49.A; ~seconds to a minute, ΔT uncertain after 2050.
  static List<MoonPhaseEvent> moonPhaseTimes(int year) =>
      moon.moonPhaseEventsInYear(year);

  /// Descriptive Arabic phase label from signed elongation, eight sectors.
  static String moonPhaseName(double signedElongationDeg) =>
      moon.phaseName(signedElongationDeg);

  // --------------------------------------------------------------- seasons ---

  /// Equinoxes and solstices in [year], sorted by JDE (Meeus ch. 27).
  /// Throws outside −1000…+3000 rather than extrapolating a guess.
  static List<SeasonEvent> equinoxesAndSolstices(int year) =>
      seasons.seasonEventsInYear(year);

  /// Mean naked-eye planetary phenomena in [year] (Meeus ch. 36).
  /// These are educational mean events, not definitive observation times.
  static List<PlanetaryPhenomenon> planetaryPhenomena(int year) =>
      planets.planetaryPhenomenaInYear(year);

  // ----------------------------------------------------------- rise / set ----

  /// Rise, transit and set of [body] on the UT date of [utcDate].
  ///
  /// Meeus ch. 15 three-day interpolation; `null` means the event does not
  /// occur there (circumpolar/never rises), not «unknown». Accuracy ≈1 minute
  /// at mid-latitudes. Example:
  /// `SkyEngine.riseSetTransit(body: SkyBodyId.sun, utcDate: DateTime.utc(2026, 6, 15), latitudeDeg: 30.04, longitudeEastDeg: 31.24)`.
  static RiseSetTimes riseSetTransit({
    required SkyBodyId body,
    required DateTime utcDate,
    required double latitudeDeg,
    required double longitudeEastDeg,
  }) => rise_set.riseSetTransitForUtcDate(
    utcDate: utcDate,
    body: body,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
  );

  /// Solar rise/culmination/set within [jd0, jdEnd), in UT.
  ///
  /// The optional [jdEnd] defaults to 24 hours after [jd0]. Pass the next
  /// local midnight converted to UT to cover a true local civil day, including
  /// 23/25-hour daylight-saving days. The Sun's standard altitude is −0°50′.
  static rise_set.SolarDayJdTimes solarDayJdAt({
    required double jd0,
    double? jdEnd,
    required double latitudeDeg,
    required double longitudeEastDeg,
  }) => rise_set.solarDayJdAt(
    jd0: jd0,
    jdEnd: jdEnd,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
  );

  /// Lunar rise/transit/set inside [jd0, jdEnd), as seconds since [jd0].
  ///
  /// [jdEnd] defaults to 24 hours after [jd0]; pass a local-day end instant
  /// converted to UT when calculating local civil dates.
  static rise_set.LunarDaySeconds lunarDaySecondsAt({
    required double jd0,
    double? jdEnd,
    required double latitudeDeg,
    required double longitudeEastDeg,
  }) => rise_set.lunarDaySecondsAt(
    jd0: jd0,
    jdEnd: jdEnd,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
  );

  // --------------------------------------------------------- constellations --

  /// Embedded 88-constellation IAU catalog from `maadelat`.
  /// No zodiac signs and no astrological interpretation are available here.
  static sky.ConstellationCatalog iauCatalog() =>
      sky.ConstellationCatalog.standard();

  /// Three-letter IAU abbreviation at equatorial coordinates, or `null`.
  /// Example: `SkyEngine.iauConstellation(raDeg: 83, decDeg: 7) == 'Ori'`.
  static String? iauConstellation({
    required double raDeg,
    required double decDeg,
    sky.ConstellationCatalog? catalog,
  }) => (catalog ?? iauCatalog()).abbreviationAt(raDeg: raDeg, decDeg: decDeg);

  /// Arabic IAU name at equatorial coordinates, or `null`.
  static String? iauConstellationNameAr({
    required double raDeg,
    required double decDeg,
    sky.ConstellationCatalog? catalog,
  }) => (catalog ?? iauCatalog()).arabicNameAt(raDeg: raDeg, decDeg: decDeg);

  // -------------------------------------------------------------- heritage ---

  /// Gregorian → Coptic/Egyptian civil date, delegated to `kiahk`.
  static coptic.CopticDate copticFromGregorian(DateTime date) =>
      coptic.copticFromGregorian(date);

  /// Coptic/Egyptian civil date → Gregorian at 0h UTC. Throws on invalid dates.
  static DateTime gregorianFromCoptic(coptic.CopticDate date) =>
      coptic.gregorianFromCoptic(date);

  /// Conventional mean Sothic-cycle length in civil years (a disputed model).
  static int get sothicCycleYears => sky.sothicCycleYears;

  /// Fractional position of a civil year in `maadelat`'s documented cycle.
  static double sothicCycleProgress(int civilYear) =>
      sky.sothicCycleProgress(civilYear);

  /// Documented Sirius/Sopdet first-visibility estimate for the Nile valley.
  ///
  /// Uses SIMBAD proper motion + Meeus ch. 21 precession through `astronomia`
  /// and a published `arcus visionis` criterion (Gautschy/IMCCE). This is an
  /// educational estimate, not a promise of visibility on a given night.
  static sky.HeliacalEstimate? siriusHeliacalRising({
    required int year,
    required double latitudeDeg,
    double longitudeEastDeg = sky.cairoLongitudeEastDeg,
    sky.HeliacalCriterion criterion = sky.HeliacalCriterion.gautschyLowerEgypt,
    double arcusVisionisDeg = 10,
  }) => sky.siriusHeliacalRising(
    year: year,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
    criterion: criterion,
    arcusVisionisDeg: arcusVisionisDeg,
  );
}
