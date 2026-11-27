import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/data/nasa_event_catalog.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/discovery/models/discovery_models.dart';
import 'package:noor/discovery/services/daily_discovery_engine.dart';
import 'package:noor/discovery/services/discovery_classifier.dart';
import 'package:noor/discovery/services/discovery_event_source.dart';
import 'package:noor/discovery/services/discovery_personalizer.dart';
import 'package:noor/discovery/services/discovery_time.dart';
import 'package:noor/identity/models/identity_models.dart';

SkyEvent _sky({
  required String id,
  required SkyEventCategory category,
  required String nameAr,
  String visibility = 'مرئي في أجزاء من أفريقيا ومصر',
}) => SkyEvent(
  id: id,
  category: category,
  nameAr: nameAr,
  startsAtLocal: DateTime(2027, 2, 6),
  timePrecision: SkyEventTimePrecision.sourceDateOnly,
  visibilityConditionsAr: 'سماء صافية',
  geographicVisibilityAr: visibility,
  sourceKind: SkyEventSourceKind.nasaCatalog,
  sourceName: 'NASA Science',
  sourceUrl: 'https://science.nasa.gov/eclipses/',
);

DiscoveryEvent _event({
  String id = 'e1',
  DiscoveryEventCategory category = DiscoveryEventCategory.important,
  SkyEventTimePrecision precision = SkyEventTimePrecision.exactLocal,
  DateTime? local,
  String visibility = 'مرئي في أجزاء من أفريقيا ومصر',
  String sourceUrl = 'https://science.nasa.gov/eclipses/',
}) {
  final at = local ?? DateTime(2027, 2, 6, 21, 30);
  return DiscoveryEvent(
    id: id,
    titleAr: 'كسوف شمسي حلقي',
    descriptionAr: 'وصف موثّق من المصدر',
    utcTimestamp: at.toUtc(),
    localTimestamp: at,
    category: category,
    timePrecision: precision,
    visibilityRegionAr: visibility,
    visibilityConditionsAr: 'سماء صافية',
    sourceName: 'NASA Science',
    sourceUrl: sourceUrl,
    verifiedAtUtc: DateTime.utc(2026, 11, 27),
    scientificConfidence: DiscoveryConfidence.high,
  );
}

void main() {
  group('التصنيف', () {
    test('التصنيف ثابت ومعلن ولا يستنتج من الهوية', () {
      const classifier = DiscoveryClassifier();
      expect(
        classifier.categoryFor(
          _sky(id: 't', category: SkyEventCategory.eclipse, nameAr: 'كسوف كلي'),
        ),
        DiscoveryEventCategory.exceptional,
      );
      expect(
        classifier.categoryFor(
          _sky(
            id: 'p',
            category: SkyEventCategory.eclipse,
            nameAr: 'كسوف قمر شبه ظلّي',
          ),
        ),
        DiscoveryEventCategory.important,
      );
      expect(
        classifier.categoryFor(
          _sky(
            id: 'm',
            category: SkyEventCategory.meteorShower,
            nameAr: 'زخة التوأمان',
          ),
        ),
        DiscoveryEventCategory.recurring,
      );
    });

    test('الرؤية المحلية تتطلب ذكر المنطقة في المصدر', () {
      const classifier = DiscoveryClassifier();
      final egypt = _event();
      expect(
        classifier.isLocallyVisible(egypt, ObservationRegion.egypt),
        isTrue,
      );
      expect(
        classifier.isLocallyVisible(egypt, ObservationRegion.gulf),
        isFalse,
      );
      expect(
        classifier.isLocallyVisible(egypt, ObservationRegion.unspecified),
        isFalse,
      );
    });
  });

  group('التحويل الزمني', () {
    test('يحافظ على التوقيت المحلي عند الدقة الدقيقة', () {
      final time = DiscoveryTime('Asia/Kolkata');
      final utc = time.utcFromLocal(
        DateTime(2026, 6, 1, 21, 30),
        SkyEventTimePrecision.exactLocal,
      );
      expect(utc, DateTime.utc(2026, 6, 1, 16, 0));
      expect(time.localFromUtc(utc).hour, 21);
    });

    test('لا يخترع ساعة لحدث ذكره المصدر بالتاريخ فقط', () {
      final time = DiscoveryTime('Asia/Kolkata');
      final utc = time.utcFromLocal(
        DateTime(2026, 6, 2),
        SkyEventTimePrecision.sourceDateOnly,
      );
      expect(utc, DateTime.utc(2026, 6, 1, 18, 30));
      final event = _event(
        precision: SkyEventTimePrecision.sourceDateOnly,
        local: DateTime(2026, 6, 2),
      );
      expect(event.timeLabelAr, contains('ذكر المصدر تاريخًا دون ساعة'));
      expect(event.timeLabelAr.contains(':'), isFalse);
    });
  });

  group('تصفية الأحداث', () {
    test('الأحداث الاستثنائية تظهر بلا اهتمامات فلكية مختارة', () {
      final event = _event(category: DiscoveryEventCategory.exceptional);
      final feed = const DailyDiscoveryEngine().build(
        identity: const NoorIdentity(
          observationRegion: ObservationRegion.egypt,
        ),
        events: [event],
        now: DateTime(2027, 2, 6, 9),
        timeZoneName: 'Africa/Cairo',
      );
      expect(feed.primary, isNotNull);
      expect(feed.primary!.event.id, 'e1');
      expect(feed.exceptionalEvents, hasLength(1));
      expect(feed.locallyVisibleEvents, hasLength(1));
    });

    test('مصدر غير مشفّر أو بلا توثيق يُستبعد', () {
      final invalid = _event(id: 'bad', sourceUrl: 'http://example.test');
      final valid = _event(id: 'good');
      final feed = const DailyDiscoveryEngine().build(
        identity: const NoorIdentity(),
        events: [invalid, valid],
        now: DateTime(2027, 2, 6, 9),
        timeZoneName: 'Africa/Cairo',
      );
      expect(feed.events, hasLength(1));
      expect(feed.events.single.event.id, 'good');
    });
  });

  group('التخصيص', () {
    test('الاهتمامات المختارة تحدد المادة دون نص ديني مُولَّد', () {
      final identity = const NoorIdentity(
        knowledgeInterests: {KnowledgeInterest.quran, KnowledgeInterest.hadith},
        astronomyInterests: {AstronomyInterest.ancientEgyptianAstronomy},
      );
      final plan = const DiscoveryPersonalizer().plan(identity: identity);
      expect(plan.topics.map((topic) => topic.id), contains('decans'));
      expect(
        plan.islamicFocus,
        contains(DiscoveryPersonalizer.islamicPrompts[KnowledgeInterest.quran]),
      );
      expect(plan.scientificClaims, isNotEmpty);
    });

    test('حدث تاريخي موثّق يقبل فقط بمصدر ووقت تحقق', () {
      final historical = _event(
        id: 'hist',
        category: DiscoveryEventCategory.historicalAstronomy,
        precision: SkyEventTimePrecision.sourceDateOnly,
        local: DateTime(2026, 11, 27),
      );
      expect(historical.hasVerifiedSource, isTrue);
      final feed = const DailyDiscoveryEngine().build(
        identity: const NoorIdentity(),
        events: [historical],
        now: DateTime(2026, 11, 27, 10),
        timeZoneName: 'Africa/Cairo',
      );
      expect(
        feed.primary!.event.category,
        DiscoveryEventCategory.historicalAstronomy,
      );
    });
  });

  group('مصدر الأحداث', () {
    test('يُحوّل أحداث ناسا دون اختراع وقت الذروة', () async {
      final repository = AstronomyRepository(
        calculator: const SkyCalculator(),
        store: InMemoryAstroStore(),
      );
      final source = DiscoveryEventSource(time: DiscoveryTime('Africa/Cairo'));
      final events = await source.fromRepository(
        repository: repository,
        now: DateTime(2026, 11, 27, 10),
        timeZoneName: 'Africa/Cairo',
        days: 400,
      );
      expect(events, isNotEmpty);
      for (final event in events) {
        expect(event.hasVerifiedSource, isTrue);
        expect(event.verifiedAtUtc.isUtc, isTrue);
      }
      final geminids = events.firstWhere((e) => e.id == 'geminids-2026');
      expect(geminids.timePrecision, SkyEventTimePrecision.sourceNight);
      expect(geminids.timeLabelAr.contains(':'), isFalse);
    });

    test('حدث الكسوف المؤرخ يأخذ تصنيفًا استثنائيًا من المصدر', () {
      final source = DiscoveryEventSource(time: DiscoveryTime('Africa/Cairo'));
      final sky = NasaEventCatalog.all().firstWhere(
        (event) => event.id == 'solar-total-2027-08-02',
      );
      final converted = source.fromSkyEvent(
        sky,
        time: DiscoveryTime('Africa/Cairo'),
        calculatedAtUtc: DateTime.utc(2026, 11, 27),
      );
      expect(converted.category, DiscoveryEventCategory.exceptional);
      expect(converted.timePrecision, SkyEventTimePrecision.sourceDateOnly);
      expect(converted.scientificConfidence, DiscoveryConfidence.high);
    });
  });
}
