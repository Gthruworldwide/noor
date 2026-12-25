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

    test('year timeline rise/set uses the exact local civil-day calculation', () {
      const latitude = 40.7128;
      const longitude = -74.0060;
      final localDate = DateTime(2026, 3, 8);
      final expected = const SkyCalculator().timesForDate(
        localDate: localDate,
        latitude: latitude,
        longitude: longitude,
      );
      final events = const YearEventBuilder().buildMonth(
        year: localDate.year,
        month: localDate.month,
        latitude: latitude,
        longitude: longitude,
      );

      DateTime? timelineTime(String name) {
        final matches = events.where(
          (event) =>
              event.category == SkyEventCategory.riseSet &&
              event.nameAr == name &&
              event.startsAtLocal.year == localDate.year &&
              event.startsAtLocal.month == localDate.month &&
              event.startsAtLocal.day == localDate.day,
        );
        return matches.isEmpty ? null : matches.first.startsAtLocal;
      }

      expect(expected.sunrise, isNotNull);
      expect(expected.sunset, isNotNull);
      expect(timelineTime('شروق الشمس'), expected.sunrise);
      expect(timelineTime('غروب الشمس'), expected.sunset);
      expect(timelineTime('طلوع القمر'), expected.moonrise);
      expect(timelineTime('غروب القمر'), expected.moonSet);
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
  });
}
