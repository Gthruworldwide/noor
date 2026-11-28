/// يحوّل ناتج المحرك المحلي إلى أحداث سنة قابلة للعرض، مع مصدر واضح لكل حدث.
///
/// لا يُنشئ هذا الملف أي رقم أو حدث من عنده: الفصول والظواهر الكوكبية
/// وأطوار القمر وشروق/غروب الشمس والقمر تأتي من `engine/`، والكسوف والشهب
/// من لقطة `NasaEventCatalog` الثابتة فقط. كل الأحداث محلية التوقيت عند العرض.
library;

import '../../features/astronomy/engine/engine.dart' as engine;
import '../models/sky_models.dart';
import 'nasa_event_catalog.dart';

class YearEventBuilder {
  const YearEventBuilder();

  static const String _calculationNote =
      'الوقت تقريبي؛ خوارزمية ΔT بعد 2010 غير مؤكدة تمامًا.';
  static const String _notGeographic =
      'حدث تقويمي/هندسي عام، لا يخص موقع رصد بعينه.';

  /// أحداث شهر واحد، مرتبة وموحّدة المعرّفات.
  ///
  /// [latitude]/[longitude] مطلوبان لحساب الشروق والغروب؛ لا تُختلق قيم بديلة.
  List<SkyEvent> buildMonth({
    required int year,
    required int month,
    required double latitude,
    required double longitude,
  }) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Month must be 1..12');
    }
    final monthStart = DateTime(year, month);
    final monthEnd = DateTime(
      year,
      month,
      DateTime(year, month + 1, 0).day,
      23,
      59,
      59,
    );

    final events = <SkyEvent>[
      ..._moonPhases(year, monthStart, monthEnd),
      ..._seasons(year, monthStart, monthEnd),
      ..._planetaryPhenomena(year, monthStart, monthEnd),
      ..._riseSets(
        year: year,
        month: month,
        latitude: latitude,
        longitude: longitude,
      ),
      ...NasaEventCatalog.inRange(from: monthStart, to: monthEnd),
    ];

    final seen = <String>{};
    final result =
        events
            .where((event) => event.hasVerifiedSource)
            .where((event) => seen.add(event.id))
            .toList()
          ..sort((a, b) => a.startsAtLocal.compareTo(b.startsAtLocal));
    return List<SkyEvent>.unmodifiable(result);
  }

  String _key(DateTime utc) =>
      '${utc.year}-${utc.month.toString().padLeft(2, '0')}-'
      '${utc.day.toString().padLeft(2, '0')}';

  bool _inMonth(DateTime utc, DateTime start, DateTime end) {
    final local = utc.toLocal();
    return !local.isBefore(start) && !local.isAfter(end);
  }

  List<SkyEvent> _moonPhases(int year, DateTime start, DateTime end) {
    final events = <SkyEvent>[];
    for (final phase in engine.moonPhaseEventsInYear(year)) {
      if (!_inMonth(phase.utc, start, end)) continue;
      events.add(
        SkyEvent(
          id: 'year-$year-phase-${phase.kind.wireId}-${_key(phase.utc)}',
          category: SkyEventCategory.moonPhase,
          nameAr: 'طور القمر: ${phase.kind.arabicName}',
          startsAtLocal: phase.utc.toLocal(),
          visibilityConditionsAr:
              phase.kind == engine.MoonPhaseEventKind.newMoon
              ? 'اقتران مع الشمس؛ القمر لا يُرى عادةً قرب هذا التوقيت.'
              : 'القمر فوق الأفق في كثير من المواقع وقت الطور، بحسب المكان والطقس.',
          geographicVisibilityAr:
              'يُرى القمر عمومًا من أي مكان يكون فيه فوق الأفق.',
          sourceKind: SkyEventSourceKind.localCalculation,
          sourceName: kLocalCalculationSource,
          noteAr: _calculationNote,
        ),
      );
    }
    return events;
  }

  List<SkyEvent> _seasons(int year, DateTime start, DateTime end) {
    final events = <SkyEvent>[];
    for (final season in engine.seasonEventsInYear(year)) {
      if (!_inMonth(season.utc, start, end)) continue;
      events.add(
        SkyEvent(
          id: 'year-$year-season-${season.kind.wireId}',
          category: SkyEventCategory.season,
          nameAr: season.kind.arabicName,
          startsAtLocal: season.utc.toLocal(),
          visibilityConditionsAr:
              'حدث تقويمي فلكي محسوب؛ لا علاقة له برؤية بعينها.',
          geographicVisibilityAr: _notGeographic,
          sourceKind: SkyEventSourceKind.localCalculation,
          sourceName: kLocalCalculationSource,
          noteAr:
              'Meeus ch. 27؛ الدقة نحو دقيقة لعام 1951–2050، '
              'والموعد تقريبي تعليمي خارج ذلك النطاق.',
        ),
      );
    }
    return events;
  }

  List<SkyEvent> _planetaryPhenomena(int year, DateTime start, DateTime end) {
    final events = <SkyEvent>[];
    for (final phenomenon in engine.planetaryPhenomenaInYear(year)) {
      if (!_inMonth(phenomenon.utc, start, end)) continue;
      final elongation = phenomenon.elongationDeg;
      events.add(
        SkyEvent(
          id:
              'year-$year-planet-${phenomenon.body.wireId}-'
              '${phenomenon.kind.wireId}-${_key(phenomenon.utc)}',
          category: SkyEventCategory.planetPhenomenon,
          nameAr:
              '${phenomenon.body.arabicName} — ${phenomenon.kind.arabicName}',
          startsAtLocal: phenomenon.utc.toLocal(),
          visibilityConditionsAr:
              'ظاهرة متوسطة محسوبة؛ ليست توقيتًا تلسكوبيًا نهائيًا.',
          geographicVisibilityAr: _notGeographic,
          sourceKind: SkyEventSourceKind.localCalculation,
          sourceName: kLocalCalculationSource,
          noteAr: elongation == null
              ? 'Meeus ch. 36؛ الظواهر متوسطة لا توقيت رصد نهائي.'
              : 'الاستطالة المحسوبة ${elongation.toStringAsFixed(1)}°؛ '
                    'Meeus ch. 36، ظاهرة متوسطة لا توقيت رصد نهائي.',
        ),
      );
    }
    return events;
  }

  List<SkyEvent> _riseSets({
    required int year,
    required int month,
    required double latitude,
    required double longitude,
  }) {
    final events = <SkyEvent>[];
    // نحسب من UTC يوم إضافي قبل/بعد الشهر لأن التوقيت المحلي قد ينزلق.
    final utcStart = DateTime.utc(
      year,
      month,
      1,
    ).subtract(const Duration(days: 1));
    final days = DateTime(year, month + 1, 0).day + 2;
    for (var i = 0; i < days; i++) {
      final utcDate = utcStart.add(Duration(days: i));
      for (final body in const <engine.SkyBodyId>[
        engine.SkyBodyId.sun,
        engine.SkyBodyId.moon,
      ]) {
        final times = engine.riseSetTransitForUtcDate(
          utcDate: utcDate,
          body: body,
          latitudeDeg: latitude,
          longitudeEastDeg: longitude,
        );
        final names = body == engine.SkyBodyId.sun
            ? const <String, String>{'rise': 'شروق الشمس', 'set': 'غروب الشمس'}
            : const <String, String>{'rise': 'طلوع القمر', 'set': 'غروب القمر'};
        for (final entry in names.entries) {
          final utc = entry.key == 'rise' ? times.riseUtc : times.setUtc;
          if (utc == null) continue;
          final local = utc.toLocal();
          if (local.year != year || local.month != month) continue;
          events.add(
            SkyEvent(
              id: 'year-$year-riseset-${body.wireId}-${entry.key}-${_key(utc)}',
              category: SkyEventCategory.riseSet,
              nameAr: entry.value,
              startsAtLocal: local,
              visibilityConditionsAr:
                  'محسوب عند أفق الموقع؛ الطقس والإضاءة المحلية مؤثرة.',
              geographicVisibilityAr:
                  'محسوب لخط عرض ${latitude.toStringAsFixed(2)} وخط طول '
                  '${longitude.toStringAsFixed(2)} (شرقًا).',
              sourceKind: SkyEventSourceKind.localCalculation,
              sourceName: kLocalCalculationSource,
              noteAr:
                  'Meeus ch. 15؛ ارتفاع قياسي '
                  '${times.standardAltitudeDeg.toStringAsFixed(2)}°.',
            ),
          );
        }
      }
    }
    return events;
  }
}
