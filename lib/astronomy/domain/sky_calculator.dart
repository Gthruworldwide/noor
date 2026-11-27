/// حسابات فلكية محلية تعتمد على خوارزميات Meeus عبر حزمة astronomia 1.1.1.
/// لا يوجد أي اتصال بالشبكة هنا، ولا أي تفسير غير علمي للنتائج.
library;

import 'dart:math' as math;

import 'package:astronomia/coord.dart' as coord;
import 'package:astronomia/elliptic.dart' as elliptic;
import 'package:astronomia/julian.dart' as julian;
import 'package:astronomia/moonillum.dart' as moonillum;
import 'package:astronomia/moonphase.dart' as moonphase;
import 'package:astronomia/moonposition.dart' as moonpos;
import 'package:astronomia/nutation.dart' as nutation;
import 'package:astronomia/planetposition.dart' as planetpos;
import 'package:astronomia/rise.dart' as rise;
import 'package:astronomia/sidereal.dart' as sidereal;
import 'package:astronomia/solar.dart' as solar;
import 'package:astronomia/sunrise.dart' as sunrise;

import '../models/sky_models.dart';
import 'astro_time.dart';

const double _kmPerAu = 149597870.7;
const double _maxConjunctionSeparationDeg = 5.0;

typedef _Equatorial = ({double ra, double dec});

const List<({int index, String id, String nameAr})> kPlanetDefinitions = [
  (index: planetpos.planetMercury, id: 'mercury', nameAr: 'عطارد'),
  (index: planetpos.planetVenus, id: 'venus', nameAr: 'الزهرة'),
  (index: planetpos.planetMars, id: 'mars', nameAr: 'المريخ'),
  (index: planetpos.planetJupiter, id: 'jupiter', nameAr: 'المشتري'),
  (index: planetpos.planetSaturn, id: 'saturn', nameAr: 'زحل'),
  (index: planetpos.planetUranus, id: 'uranus', nameAr: 'أورانوس'),
  (index: planetpos.planetNeptune, id: 'neptune', nameAr: 'نبتون'),
];

class _Bodies {
  final DateTime utc;
  final double jd;
  final double jde;
  final Map<String, _Equatorial> equatorial;
  final double moonDistanceKm;
  final double moonParallaxRad;
  final double sunDistanceKm;
  final double moonLongitude;
  final double sunLongitude;

  const _Bodies({
    required this.utc,
    required this.jd,
    required this.jde,
    required this.equatorial,
    required this.moonDistanceKm,
    required this.moonParallaxRad,
    required this.sunDistanceKm,
    required this.moonLongitude,
    required this.sunLongitude,
  });
}

/// اسم طور القمر من الاستطالة الموقّعة بين القمر والشمس.
/// المدخل بالدرجات في المدى [180، 180-]؛ موجب = القمر شرق الشمس.
String moonPhaseName(double signedElongationDeg) {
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

class SkyCalculator {
  const SkyCalculator();

  // ---------- أدوات داخلية ----------

  static double _rad(double deg) => deg * math.pi / 180;
  static double _deg(double rad) => rad * 180 / math.pi;

  static double _clamp(double value, double min, double max) => value < min
      ? min
      : value > max
      ? max
      : value;

  /// استطالة موقّعة بالدرجات في المدى [180، 180-].
  static double _signedDegrees(double radians) {
    final d = _deg(radians) % 360;
    return d > 180 ? d - 360 : d;
  }

  static double _separationDeg(_Equatorial a, _Equatorial b) {
    final cos =
        math.sin(a.dec) * math.sin(b.dec) +
        math.cos(a.dec) * math.cos(b.dec) * math.cos(a.ra - b.ra);
    return _deg(math.acos(_clamp(cos, -1, 1)));
  }

  _Bodies _bodiesAt(DateTime localTime) {
    final utc = localTime.toUtc();
    final jd = AstroTime.jdFromUtc(utc);
    final deltaT = AstroTime.deltaTSeconds(utc);
    final jde = jd + deltaT / 86400;
    final t = julian.j2000Century(jde);
    final n = nutation.nutation(jde);
    final eps = nutation.meanObliquity(jde) + n.dEps;
    final sEps = math.sin(eps);
    final cEps = math.cos(eps);

    final sunLongitude = solar.apparentLongitude(t);
    final sun = solar.apparentEquatorial(jde);

    final moonEcliptic = moonpos.position(jde);
    final moon = coord.eclToEq(moonEcliptic.lon, moonEcliptic.lat, sEps, cEps);

    final equatorials = <String, _Equatorial>{'sun': sun, 'moon': moon};
    final earth = planetpos.Planet(planetpos.planetEarth);
    for (final planet in kPlanetDefinitions) {
      equatorials[planet.id] = elliptic.position(
        planetpos.Planet(planet.index),
        earth,
        jde,
      );
    }

    return _Bodies(
      utc: utc,
      jd: jd,
      jde: jde,
      equatorial: equatorials,
      moonDistanceKm: moonEcliptic.delta,
      moonParallaxRad: moonpos.parallax(moonEcliptic.delta),
      sunDistanceKm: solar.radius(t) * _kmPerAu,
      moonLongitude: moonEcliptic.lon,
      sunLongitude: sunLongitude,
    );
  }

  _Equatorial? _sunAtJd(double jd) => solar.apparentEquatorial(jd);

  // ---------- واجهات عامة ----------

  /// مواضع الشمس والقمر والكواكب السبعة في لحظة محددة.
  /// إذا وُجد الموقع حُسب الارتفاع والسمت؛ وإلا تُعرض الإحداثيات فقط.
  List<SkyPosition> positionsAt({
    required DateTime atLocal,
    double? latitude,
    double? longitude,
  }) {
    final bodies = _bodiesAt(atLocal);
    final siderealSeconds = sidereal.apparent(bodies.jd);
    final stRad = siderealSeconds * math.pi / 43200;
    final hasLocation = latitude != null && longitude != null;
    final latRad = hasLocation ? _rad(latitude) : 0.0;
    // حزمة astronomia تستخدم السمت غربًا من الجنوب؛ نعكس الإشارة ثم
    // نحول السمت إلى اتجاه بوصلة: الشمال 0 والشرق 90.
    final lonWestRad = hasLocation ? _rad(-longitude) : 0.0;

    final positions = <SkyPosition>[];
    final ids = <String>['sun', 'moon', ...kPlanetDefinitions.map((p) => p.id)];
    final names = <String, String>{
      'sun': 'الشمس',
      'moon': 'القمر',
      for (final p in kPlanetDefinitions) p.id: p.nameAr,
    };
    for (final id in ids) {
      final c = bodies.equatorial[id]!;
      final horizontal = hasLocation
          ? coord.eqToHz(c.ra, c.dec, latRad, lonWestRad, stRad)
          : null;
      positions.add(
        SkyPosition(
          id: id,
          nameAr: names[id]!,
          kind: id == 'sun'
              ? SkyObjectKind.sun
              : id == 'moon'
              ? SkyObjectKind.moon
              : SkyObjectKind.planet,
          raHours: (_deg(c.ra) / 15) % 24,
          decDeg: _deg(c.dec),
          altitudeDeg: horizontal == null ? null : _deg(horizontal.alt),
          azimuthDeg: horizontal == null
              ? null
              : (_deg(horizontal.az) + 180) % 360,
          distanceKm: id == 'moon'
              ? bodies.moonDistanceKm
              : id == 'sun'
              ? bodies.sunDistanceKm
              : null,
        ),
      );
    }
    return positions;
  }

  /// مرحلة القمر ونسبة إضاءة قرصه في لحظة محددة.
  MoonPhaseInfo moonInfoAt(DateTime atLocal) {
    final b = _bodiesAt(atLocal);
    final moon = b.equatorial['moon']!;
    final sun = b.equatorial['sun']!;
    final phaseAngle = moonillum.phaseAngleEq(
      moon.ra,
      moon.dec,
      b.moonDistanceKm,
      sun.ra,
      sun.dec,
      b.sunDistanceKm,
    );
    final illumination = _clamp(moonillum.illuminated(phaseAngle), 0, 1) * 100;
    final elongation = _signedDegrees(b.moonLongitude - b.sunLongitude);
    return MoonPhaseInfo(
      nameAr: moonPhaseName(elongation),
      illuminationPercent: illumination,
      phaseAngleDeg: _deg(phaseAngle),
      elongationDeg: elongation,
    );
  }

  /// أوقات شروق/غروب الشمس وطلوع/غروب القمر بالتوقيت المحلي.
  /// القيم null تعني «لا يحدث في هذا اليوم» وليس «بيانات ناقصة».
  SkyTimes timesForDate({
    required DateTime localDate,
    required double latitude,
    required double longitude,
  }) {
    final jd0 = AstroTime.jdAt0hUtcForLocalDate(localDate);
    final latRad = _rad(latitude);
    final lonWestRad = _rad(-longitude);
    final th0 = sidereal.apparent0UT(jd0);
    final deltaT = AstroTime.deltaTSeconds(AstroTime.utcFromJd(jd0));

    final solarTimes = sunrise.sunriseSunset(jd0, latRad, lonWestRad);
    DateTime? toLocalJd(double? jd) =>
        jd == null ? null : AstroTime.utcFromJd(jd).toLocal();

    double sunAltitudeAt(double jd) {
      final sun = _sunAtJd(jd);
      if (sun == null) return -90;
      return _deg(
        coord
            .eqToHz(
              sun.ra,
              sun.dec,
              latRad,
              lonWestRad,
              sidereal.apparent(jd) / 86400 * 2 * math.pi,
            )
            .alt,
      );
    }

    final noSunrise = solarTimes.rise == null && solarTimes.set == null;
    final noonAltitude = sunAltitudeAt(solarTimes.noon);

    ({double rise, double transit, double set})? lunar;
    try {
      lunar = rise.moonTimes(jd0, latRad, lonWestRad, deltaT, th0, (jde) {
        final n = nutation.nutation(jde);
        final eps = nutation.meanObliquity(jde) + n.dEps;
        final p = moonpos.position(jde);
        final eq = coord.eclToEq(p.lon, p.lat, math.sin(eps), math.cos(eps));
        return (ra: eq.ra, dec: eq.dec, parallax: moonpos.parallax(p.delta));
      });
    } on Object {
      // عند خطوط العرض القطبية قد لا يكون لطلوع القمر حل في هذا اليوم.
      lunar = null;
    }

    DateTime? toLocalSeconds(double? seconds) => seconds == null
        ? null
        : AstroTime.utcFromJd(jd0 + seconds / 86400).toLocal();

    return SkyTimes(
      sunrise: toLocalJd(solarTimes.rise),
      solarNoon: toLocalJd(solarTimes.noon),
      sunset: toLocalJd(solarTimes.set),
      moonrise: toLocalSeconds(lunar?.rise),
      moonSet: toLocalSeconds(lunar?.set),
      polarDay: noSunrise && noonAltitude > 0,
      polarNight: noSunrise && noonAltitude <= 0,
    );
  }

  /// تقارب زاوي بين الأجرام في لحظة الرصد (لا يُسمّى «اقترانًا فلكيًا» دقيقًا).
  List<SkyConjunction> conjunctionsAt({
    required DateTime atLocal,
    double? latitude,
    double? longitude,
    double thresholdDeg = _maxConjunctionSeparationDeg,
  }) {
    final positions = positionsAt(
      atLocal: atLocal,
      latitude: latitude,
      longitude: longitude,
    );
    final result = <SkyConjunction>[];
    for (var i = 0; i < positions.length; i++) {
      for (var j = i + 1; j < positions.length; j++) {
        final a = positions[i];
        final b = positions[j];
        final separation = _separationDeg(
          (ra: _rad(a.raHours * 15), dec: _rad(a.decDeg)),
          (ra: _rad(b.raHours * 15), dec: _rad(b.decDeg)),
        );
        if (separation <= thresholdDeg) {
          result.add(
            SkyConjunction(
              firstId: a.id,
              secondId: b.id,
              labelAr: 'تقارب ${a.nameAr} و${b.nameAr}',
              separationDeg: separation,
              observedAtLocal: atLocal,
            ),
          );
        }
      }
    }
    result.sort((a, b) => a.separationDeg.compareTo(b.separationDeg));
    return result;
  }

  /// أطوار القمر القريبة من يوم محدد، محسوبة محليًا بلا اختراع تواريخ.
  List<SkyEvent> moonPhaseEvents({required DateTime localDate}) {
    final middayLocal = DateTime(
      localDate.year,
      localDate.month,
      localDate.day,
      12,
    );
    final middayUtc = middayLocal.toUtc();
    final y = AstroTime.decimalYear(middayUtc);
    final records =
        <({String key, String nameAr, double Function(double) calc})>[
          (key: 'new', nameAr: 'محاق', calc: moonphase.newMoon),
          (key: 'first', nameAr: 'الربع الأول', calc: moonphase.first),
          (key: 'full', nameAr: 'بدر', calc: moonphase.full),
          (key: 'last', nameAr: 'الربع الأخير', calc: moonphase.last),
        ];

    final seen = <String>{};
    final events = <SkyEvent>[];
    for (final ySample in <double>[y - 0.06, y, y + 0.06]) {
      for (final record in records) {
        final local = AstroTime.utcFromJde(
          record.calc(ySample),
          nearUtc: middayUtc,
        ).toLocal();
        if ((local.difference(middayLocal).inDays).abs() > 30) continue;
        final dayKey =
            '${record.key}-${local.year}-${local.month}-${local.day}';
        if (!seen.add(dayKey)) continue;
        events.add(
          SkyEvent(
            id: 'moon-phase-$dayKey',
            category: SkyEventCategory.moonPhase,
            nameAr: 'طور القمر: ${record.nameAr}',
            startsAtLocal: local,
            visibilityConditionsAr: record.key == 'new'
                ? 'اقتران مع الشمس؛ القمر لا يُرى عادةً قرب هذا التوقيت.'
                : 'القمر فوق الأفق في العديد من المواقع وقت الطور، بحسب المكان والطقس.',
            geographicVisibilityAr:
                'يُرى القمر عمومًا من أي مكان يكون فيه فوق الأفق.',
            sourceKind: SkyEventSourceKind.localCalculation,
            sourceName: kLocalCalculationSource,
            noteAr: 'الوقت تقريبي؛ خوارزمية ΔT بعد 2010 غير مؤكدة تمامًا.',
          ),
        );
      }
    }
    events.sort((a, b) => a.startsAtLocal.compareTo(b.startsAtLocal));
    return events;
  }

  /// لقطة سماء اليوم كاملة، بالتوقيت المحلي، مع مصدر ووقت الحساب.
  DailySkySnapshot snapshot({
    required DateTime localDate,
    required DateTime observingAtLocal,
    required double latitude,
    required double longitude,
  }) {
    return DailySkySnapshot(
      localDate: DateTime(localDate.year, localDate.month, localDate.day),
      calculatedAtUtc: DateTime.now().toUtc(),
      latitude: latitude,
      longitude: longitude,
      timeZoneName: DateTime.now().timeZoneName,
      times: timesForDate(
        localDate: localDate,
        latitude: latitude,
        longitude: longitude,
      ),
      moon: moonInfoAt(observingAtLocal),
      positions: positionsAt(
        atLocal: observingAtLocal,
        latitude: latitude,
        longitude: longitude,
      ),
      conjunctions: conjunctionsAt(
        atLocal: observingAtLocal,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }
}
