/// حسابات فلكية محلية تعتمد على الواجهة الموحّدة `SkyEngine`.
/// لا يوجد أي اتصال بالشبكة هنا، ولا استيراد مباشر لـ `astronomia`،
/// ولا أي تفسير غير علمي للنتائج.
library;

import '../../features/astronomy/engine/sky_engine.dart';
import '../models/sky_models.dart';
import 'astro_time.dart';

const double _maxConjunctionSeparationDeg = 5.0;

/// الأجرام السبعة الكوكبية التي تعرضها شاشة سماء اليوم.
///
/// [`index`] هو ترتيب الكواكب في سلسلة VSOP87B (عطارد…نبتون) كما في
/// الواجهة القديمة؛ يُحتفظ به توافقًا مع مستهلكي الواجهة العامة، ولا يُستخدم
/// لحساب أي رقم.
const List<({int index, String id, String nameAr})> kPlanetDefinitions = [
  (index: 0, id: 'mercury', nameAr: 'عطارد'),
  (index: 1, id: 'venus', nameAr: 'الزهرة'),
  (index: 2, id: 'mars', nameAr: 'المريخ'),
  (index: 3, id: 'jupiter', nameAr: 'المشتري'),
  (index: 4, id: 'saturn', nameAr: 'زحل'),
  (index: 5, id: 'uranus', nameAr: 'أورانوس'),
  (index: 6, id: 'neptune', nameAr: 'نبتون'),
];

/// اسم طور القمر من الاستطالة الموقّعة بين القمر والشمس.
/// المدخل بالدرجات في المدى [180، 180-]؛ موجب = القمر شرق الشمس.
String moonPhaseName(double signedElongationDeg) =>
    SkyEngine.moonPhaseName(signedElongationDeg);

class SkyCalculator {
  const SkyCalculator();

  /// مواضع الشمس والقمر والكواكب السبعة في لحظة محددة.
  /// إذا وُجد الموقع حُسب الارتفاع والسمت؛ وإلا تُعرض الإحداثيات فقط.
  List<SkyPosition> positionsAt({
    required DateTime atLocal,
    double? latitude,
    double? longitude,
  }) {
    final utc = atLocal.toUtc();
    final hasLocation = latitude != null && longitude != null;
    final positions = <SkyPosition>[];

    void add(SkyBodyId body) {
      final position = SkyEngine.bodyPosition(body, utc);
      final horizontal = hasLocation
          ? SkyEngine.horizontalPosition(
              position: position,
              utc: utc,
              latitudeDeg: latitude,
              longitudeEastDeg: longitude,
              applyRefraction: true,
            )
          : null;
      positions.add(
        SkyPosition(
          id: body.wireId,
          nameAr: body.arabicName,
          kind: switch (body) {
            SkyBodyId.sun => SkyObjectKind.sun,
            SkyBodyId.moon => SkyObjectKind.moon,
            _ => SkyObjectKind.planet,
          },
          raHours: position.raHours,
          decDeg: position.decDeg,
          altitudeDeg: horizontal?.trueAltitudeDeg,
          azimuthDeg: horizontal?.azimuthDeg,
          distanceKm: switch (body) {
            SkyBodyId.sun || SkyBodyId.moon => position.distanceKm,
            _ => null,
          },
        ),
      );
    }

    add(SkyBodyId.sun);
    add(SkyBodyId.moon);
    for (final planet in kPlanetDefinitions) {
      final body = SkyBodyId.fromWireId(planet.id);
      if (body == null) {
        throw StateError('Unknown planet id ${planet.id}');
      }
      add(body);
    }
    return positions;
  }

  /// مرحلة القمر ونسبة إضاءة قرصه في لحظة محددة.
  MoonPhaseInfo moonInfoAt(DateTime atLocal) {
    final phase = SkyEngine.moonPhase(atLocal.toUtc());
    return MoonPhaseInfo(
      nameAr: phase.nameAr,
      illuminationPercent: phase.illuminationPercent,
      phaseAngleDeg: phase.phaseAngleDeg,
      elongationDeg: phase.signedElongationDeg,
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
    final jdEnd = AstroTime.jdAtNext0hUtcForLocalDate(localDate);
    final solar = SkyEngine.solarDayJdAt(
      jd0: jd0,
      jdEnd: jdEnd,
      latitudeDeg: latitude,
      longitudeEastDeg: longitude,
    );
    final lunar = SkyEngine.lunarDaySecondsAt(
      jd0: jd0,
      jdEnd: jdEnd,
      latitudeDeg: latitude,
      longitudeEastDeg: longitude,
    );

    DateTime? toLocalJd(double? jd) =>
        jd == null ? null : AstroTime.utcFromJd(jd).toLocal();
    DateTime? toLocalSeconds(double? seconds) => seconds == null
        ? null
        : AstroTime.utcFromJd(jd0 + seconds / 86400.0).toLocal();

    final noSunrise = solar.riseJd == null && solar.setJd == null;
    final transitAltitude = solar.transitAltitudeDeg;
    return SkyTimes(
      sunrise: toLocalJd(solar.riseJd),
      solarNoon: toLocalJd(solar.transitJd),
      sunset: toLocalJd(solar.setJd),
      moonrise: toLocalSeconds(lunar.riseSeconds),
      moonSet: toLocalSeconds(lunar.setSeconds),
      polarDay: noSunrise && transitAltitude != null && transitAltitude > 0,
      polarNight: noSunrise && transitAltitude != null && transitAltitude <= 0,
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
    final utc = atLocal.toUtc();
    final result = <SkyConjunction>[];
    for (var i = 0; i < positions.length; i++) {
      for (var j = i + 1; j < positions.length; j++) {
        final first = SkyBodyId.fromWireId(positions[i].id)!;
        final second = SkyBodyId.fromWireId(positions[j].id)!;
        final separation = SkyEngine.angularSeparationDeg(first, second, utc);
        if (separation <= thresholdDeg) {
          result.add(
            SkyConjunction(
              firstId: positions[i].id,
              secondId: positions[j].id,
              labelAr: 'تقارب ${positions[i].nameAr} و${positions[j].nameAr}',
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
    final events = <SkyEvent>[];
    for (final phase in SkyEngine.moonPhaseTimes(middayLocal.year)) {
      final local = phase.utc.toLocal();
      if ((local.difference(middayLocal).inDays).abs() > 30) continue;
      final key =
          '${phase.kind.wireId}-${local.year}-${local.month}-${local.day}';
      events.add(
        SkyEvent(
          id: 'moon-phase-$key',
          category: SkyEventCategory.moonPhase,
          nameAr: 'طور القمر: ${phase.kind.arabicName}',
          startsAtLocal: local,
          visibilityConditionsAr: phase.kind == MoonPhaseEventKind.newMoon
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
