/// مستودع الميزة الفلكية: يجمع الحساب المحلي، أحداث ناسا الموثّقة،
/// والتخزين المؤقت، ويتحقق اختياريًا من المواضع عبر JPL Horizons.
/// لا يوجد أي مسار ينشئ حدثًا أو موضعًا غير موجود في مصدره.
library;

import 'dart:convert';

import '../../features/astronomy/engine/engine.dart' as engine;
import '../domain/sky_calculator.dart';
import '../models/sky_models.dart';
import 'astro_store.dart';
import 'horizons_client.dart';
import 'nasa_event_catalog.dart';
import 'year_event_builder.dart';

const Map<String, String> kHorizonsCommandIds = {
  'sun': '10',
  'moon': '301',
  'mercury': '199',
  'venus': '299',
  'mars': '499',
  'jupiter': '599',
  'saturn': '699',
  'uranus': '799',
  'neptune': '899',
};

class AstronomyRepository {
  AstronomyRepository({
    required this.calculator,
    required this.store,
    this.horizons,
  });

  final SkyCalculator calculator;
  final AstroStore store;
  final HorizonsClient? horizons;

  static const String _snapshotPrefix = 'astro_snapshot_v1';

  String snapshotKey({
    required DateTime localDate,
    required DateTime observingAtLocal,
    required double latitude,
    required double longitude,
  }) {
    final date = DateTime(
      localDate.year,
      localDate.month,
      localDate.day,
    ).toIso8601String().substring(0, 10);
    final observingHour =
        '${observingAtLocal.year}-${observingAtLocal.month}-${observingAtLocal.day}T${observingAtLocal.hour}';
    return '$_snapshotPrefix:$date:$observingHour:'
        '${latitude.toStringAsFixed(3)}:${longitude.toStringAsFixed(3)}:'
        '${DateTime.now().timeZoneName}';
  }

  /// لقطة اليوم مع stale-while-revalidate صريح: القديم يُعرض ويُحدَّث عند الطلب.
  Future<DailySkySnapshot> snapshotForDay({
    required DateTime localDate,
    required DateTime observingAtLocal,
    required double latitude,
    required double longitude,
    bool forceRefresh = false,
  }) async {
    final key = snapshotKey(
      localDate: localDate,
      observingAtLocal: observingAtLocal,
      latitude: latitude,
      longitude: longitude,
    );
    if (!forceRefresh) {
      final cached = await store.read(key);
      if (cached != null && cached.isNotEmpty) {
        try {
          final decoded = jsonDecode(cached);
          if (decoded is Map<String, dynamic>) {
            return DailySkySnapshot.fromJson(decoded);
          }
        } on Object {
          // قيمة تالفة: نحسب من جديد ولا نعرض بيانات مزعومة.
        }
      }
    }

    final fresh = calculator.snapshot(
      localDate: localDate,
      observingAtLocal: observingAtLocal,
      latitude: latitude,
      longitude: longitude,
    );
    await store.write(key, jsonEncode(fresh.toJson()));
    return fresh;
  }

  /// أحداث الفترة: كتالوج ناسا + أطوار القمر المحسوبة محليًا.
  Future<List<SkyEvent>> eventsInRange({
    required DateTime from,
    required DateTime to,
  }) async {
    final fromDay = DateTime(from.year, from.month, from.day);
    final toDay = DateTime(to.year, to.month, to.day);
    final catalog = NasaEventCatalog.inRange(from: fromDay, to: toDay);
    final phases = <SkyEvent>[];
    // نفحص الأطوار حول طرفي الفترة لتغطية طور يقع في منتصفها.
    for (final day in <DateTime>[fromDay, toDay]) {
      phases.addAll(
        calculator
            .moonPhaseEvents(localDate: day)
            .where(
              (e) =>
                  !e.startsAtLocal.isBefore(fromDay) &&
                  !e.startsAtLocal.isAfter(
                    DateTime(toDay.year, toDay.month, toDay.day, 23, 59, 59),
                  ),
            ),
      );
    }
    final seen = <String>{};
    final all = <SkyEvent>[
      ...catalog,
      ...phases,
    ].where((e) => e.hasVerifiedSource).where((e) => seen.add(e.id)).toList();
    all.sort((a, b) => a.startsAtLocal.compareTo(b.startsAtLocal));
    return all;
  }

  static const int minYear = 1900;
  static const int maxYear = 2100;
  static const String _monthPrefix = 'astro_year_v1';

  String monthCacheKey({
    required int year,
    required int month,
    required double latitude,
    required double longitude,
  }) =>
      '$_monthPrefix:$year-$month:'
      '${latitude.toStringAsFixed(3)}:${longitude.toStringAsFixed(3)}';

  /// أحداث شهر واحد من السنة: أطوار وفصول وظواهر كوكبية وشروق/غروب محسوبة
  /// محليًا، والكسوف والشهب من لقطة ناسا الثابتة فقط.
  ///
  /// النطاق 1900–2100 هو نطاق التحقق الموثّق في `docs/ASTRONOMY.md`؛ خارجهما
  /// يُرفض الطلب بدل عرض أرقام غير محقّقة. يُخزَّن الشهر مؤقتًا بمفتاح يشمل
  /// الإحداثيات حتى لا يُعرض توقيت موقع آخر.
  Future<List<SkyEvent>> eventsForMonth({
    required int year,
    required int month,
    required double latitude,
    required double longitude,
  }) async {
    if (year < minYear || year > maxYear) {
      throw ArgumentError.value(
        year,
        'year',
        'Supported astronomy years are $minYear..$maxYear',
      );
    }
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Month must be 1..12');
    }
    final key = monthCacheKey(
      year: year,
      month: month,
      latitude: latitude,
      longitude: longitude,
    );
    final cached = await store.read(key);
    if (cached != null && cached.isNotEmpty) {
      try {
        final decoded = jsonDecode(cached);
        if (decoded is List) {
          final events = decoded
              .whereType<Map<String, Object?>>()
              .map(SkyEvent.fromJson)
              .where((event) => event.hasVerifiedSource)
              .toList(growable: false);
          if (events.isNotEmpty) return events;
        }
      } on Object {
        // لقطة تالفة: نحسب الشهر من جديد ولا نعرض بيانات مزعومة.
      }
    }

    final events = const YearEventBuilder().buildMonth(
      year: year,
      month: month,
      latitude: latitude,
      longitude: longitude,
    );
    await store.write(
      key,
      jsonEncode(events.map((event) => event.toJson()).toList()),
    );
    return events;
  }

  /// سماء تاريخ الميلاد: مواضع وطور وأحداث موثّقة في ذلك اليوم فقط.
  /// لا توجد أي حقول للشخصية أو الحظ أو التنبؤ.
  Future<BirthSkyResult> birthSky(BirthSkyInput input) async {
    final positions = calculator.positionsAt(
      atLocal: input.localDate,
      latitude: input.latitude,
      longitude: input.longitude,
    );
    final moon = calculator.moonInfoAt(input.localDate);
    final dayStart = DateTime(
      input.localDate.year,
      input.localDate.month,
      input.localDate.day,
    );
    final events = await eventsInRange(
      from: dayStart,
      to: DateTime(dayStart.year, dayStart.month, dayStart.day, 23, 59),
    );
    final aspects = engine
        .aspectsOnLocalDate(input.localDate)
        .map((aspect) {
          return BirthSkyAspect(
            firstId: aspect.first.wireId,
            secondId: aspect.second.wireId,
            firstAr: aspect.first.arabicName,
            secondAr: aspect.second.arabicName,
            kindWireId: aspect.kind.wireId,
            kindAr: aspect.kind.arabicName,
            targetDeg: aspect.kind.targetDeg,
            measuredDeg: aspect.measuredDeg,
            orbDeg: aspect.orbDeg,
            utc: aspect.utc.toLocal(),
          );
        })
        .toList(growable: false);
    return BirthSkyResult(
      input: input,
      positions: positions,
      moon: moon,
      eventsOnDate: events,
      aspects: aspects,
      calculatedAtUtc: DateTime.now().toUtc(),
    );
  }

  /// تحقق اختياري عبر Horizons؛ يعيد null عند غياب الشبكة أو العميل.
  Future<HorizonsPosition?> verifyPosition({
    required String objectId,
    required DateTime atUtc,
  }) async {
    final client = horizons;
    if (client == null) return null;
    final commandId = kHorizonsCommandIds[objectId];
    if (commandId == null) return null;
    final nameAr = <String, String>{
      'sun': 'الشمس',
      'moon': 'القمر',
      'mercury': 'عطارد',
      'venus': 'الزهرة',
      'mars': 'المريخ',
      'jupiter': 'المشتري',
      'saturn': 'زحل',
      'uranus': 'أورانوس',
      'neptune': 'نبتون',
    }[objectId]!;
    return client.position(commandId: commandId, nameAr: nameAr, atUtc: atUtc);
  }

  /// نافذة الأحداث القادمة من «الآن»، للم لوحة اليوم والإشعارات.
  Future<List<SkyEvent>> upcomingEvents({
    required DateTime now,
    required int days,
  }) => eventsInRange(
    from: now,
    to: now.add(Duration(days: days)),
  );
}
