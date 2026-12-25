import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/data/nasa_event_catalog.dart';
import 'package:noor/astronomy/data/year_event_builder.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/models/sky_models.dart';

AstronomyRepository _repository() => AstronomyRepository(
  calculator: const SkyCalculator(),
  store: InMemoryAstroStore(),
);

void main() {
  group('متصفح أحداث السنة', () {
    test('شهر مارس 2027 يجمع الفصول والأطوار والظواهر والشروق والغروب', () {
      final events = const YearEventBuilder().buildMonth(
        year: 2027,
        month: 3,
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final categories = events.map((e) => e.category).toSet();
      expect(categories, contains(SkyEventCategory.season));
      expect(categories, contains(SkyEventCategory.moonPhase));
      expect(categories, contains(SkyEventCategory.planetPhenomenon));
      expect(categories, contains(SkyEventCategory.riseSet));
      expect(events.any((e) => e.nameAr == 'الاعتدال الربيعي'), isTrue);
      expect(events.any((e) => e.nameAr == 'شروق الشمس'), isTrue);
    });

    test('كل حدث موثّق وفريد ومرتب زمنيًا', () {
      final events = const YearEventBuilder().buildMonth(
        year: 2027,
        month: 2,
        latitude: 30.0444,
        longitude: 31.2357,
      );
      expect(events, isNotEmpty);
      for (final event in events) {
        expect(event.hasVerifiedSource, isTrue);
        expect(event.startsAtLocal.year, 2027);
        expect(event.startsAtLocal.month, 2);
        expect(event.visibilityConditionsAr, isNotEmpty);
        expect(event.geographicVisibilityAr, isNotEmpty);
      }
      expect(events.map((e) => e.id).toSet().length, events.length);
      for (var i = 1; i < events.length; i++) {
        expect(
          !events[i].startsAtLocal.isBefore(events[i - 1].startsAtLocal),
          isTrue,
        );
      }
    });

    test('الكسوف والشهب يأتيان من اللقطة الثابتة فقط', () {
      final february = NasaEventCatalog.inRange(
        from: DateTime(2027, 2),
        to: DateTime(2027, 2, 28, 23, 59, 59),
      );
      expect(february.map((e) => e.id), contains('solar-annular-2027-02-06'));
      expect(february.map((e) => e.id), contains('lunar-penumbral-2027-02-20'));
      for (final event in february) {
        expect(event.sourceKind, SkyEventSourceKind.nasaCatalog);
        expect(event.sourceUrl.startsWith('https://'), isTrue);
      }
      expect(NasaEventCatalog.reviewedOn, '2026-11-27');
    });

    test('المستودع يخزّن الشهر بمفتاح يشمل الإحداثيات ويعيد القراءة', () async {
      final repository = _repository();
      final first = await repository.eventsForMonth(
        year: 2027,
        month: 3,
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final second = await repository.eventsForMonth(
        year: 2027,
        month: 3,
        latitude: 30.0444,
        longitude: 31.2357,
      );
      expect(second.map((e) => e.id), first.map((e) => e.id));
      expect(
        repository.monthCacheKey(
          year: 2027,
          month: 3,
          latitude: 30.0444,
          longitude: 31.2357,
        ),
        startsWith('astro_year_v1:2027-3:30.044:31.236'),
      );
      final otherPlace = await repository.eventsForMonth(
        year: 2027,
        month: 3,
        latitude: 31.2,
        longitude: 29.9,
      );
      final sunAtCairo = first.firstWhere((e) => e.nameAr == 'شروق الشمس');
      final sunAtAlexandria = otherPlace.firstWhere(
        (e) => e.nameAr == 'شروق الشمس',
      );
      expect(sunAtCairo.startsAtLocal, isNot(sunAtAlexandria.startsAtLocal));
    });

    test('السنة خارج نطاق التحقق تُرفض بدل عرض رقم غير موثّق', () async {
      final repository = _repository();
      expect(
        repository.eventsForMonth(
          year: 1899,
          month: 1,
          latitude: 30,
          longitude: 31,
        ),
        throwsArgumentError,
      );
      expect(
        repository.eventsForMonth(
          year: 2101,
          month: 1,
          latitude: 30,
          longitude: 31,
        ),
        throwsArgumentError,
      );
    });

    test('يميز بين توقيت محسوب دقيق وتواريخ/نوافذ المصدر التقريبية', () {
      final events = const YearEventBuilder().buildMonth(
        year: 2026,
        month: 8,
        latitude: 30.0444,
        longitude: 31.2357,
      );

      // الأحداث المحسوبة محليًا (أطوار/شروق/غروب/ظواهر/فصول) تحمل وقتًا دقيقًا.
      final computed = events.where(
        (e) =>
            e.category == SkyEventCategory.moonPhase ||
            e.category == SkyEventCategory.riseSet ||
            e.category == SkyEventCategory.planetPhenomenon ||
            e.category == SkyEventCategory.season,
      );
      expect(computed, isNotEmpty);
      for (final event in computed) {
        expect(
          event.timePrecision,
          SkyEventTimePrecision.exactLocal,
          reason: '${event.category} ${event.id} ${event.nameAr}',
        );
        expect(event.isExactComputed, isTrue);
        expect(event.isApproximateWindow, isFalse);
      }

      // زخات الشهب من لقطة ناسا: نافذة ليلة/ذروة تقريبية وليست لحظة محسوبة.
      final meteors = events.where(
        (e) => e.category == SkyEventCategory.meteorShower,
      );
      expect(meteors, isNotEmpty);
      for (final event in meteors) {
        expect(event.timePrecision, SkyEventTimePrecision.sourceNight);
        expect(event.isExactComputed, isFalse);
        expect(event.isApproximateWindow, isTrue);
        expect(event.sourceKind, SkyEventSourceKind.nasaCatalog);
      }

      // كسوف فبراير 2027 من اللقطة: تاريخ/ليلة مصدر بدون وقت دقيق محسوب هنا.
      final feb = const YearEventBuilder().buildMonth(
        year: 2027,
        month: 2,
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final eclipses = feb.where((e) => e.category == SkyEventCategory.eclipse);
      expect(eclipses, isNotEmpty);
      for (final event in eclipses) {
        expect(
          event.timePrecision,
          anyOf(
            SkyEventTimePrecision.sourceDateOnly,
            SkyEventTimePrecision.sourceNight,
          ),
          reason: '${event.id} must not be presented as exact computed time',
        );
        expect(event.isExactComputed, isFalse);
        expect(event.isApproximateWindow, isTrue);
        expect(event.sourceKind, SkyEventSourceKind.nasaCatalog);
      }
    });
  });
}
