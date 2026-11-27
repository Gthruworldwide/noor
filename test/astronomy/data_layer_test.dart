import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/data/horizons_client.dart';
import 'package:noor/astronomy/data/nasa_event_catalog.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/features/astronomy/engine/engine.dart' as engine;

Matcher inRange(double min, double max) =>
    allOf(greaterThanOrEqualTo(min), lessThanOrEqualTo(max));

http.Client _fakeHttp(String body, {int statusCode = 200}) =>
    MockClient((_) async => http.Response(body, statusCode));

const _horizonsSample = '''
API VERSION: 1.3
Target body name: Mars (499)
 Date__(UT)__HR:MN     R.A.___(ICRF)___DEC
******************************************
\$\$SOE
 2026-Nov-27 21:00     153.24700  13.42698
 2026-Nov-27 21:01     153.24726  13.42690
\$\$EOE
******************************************
''';

void main() {
  group('NasaEventCatalog', () {
    test('كل الأحداث موثّقة ب HTTPS وبتوقيت لا يخترع ساعة', () {
      final events = NasaEventCatalog.all();
      expect(events.length, greaterThanOrEqualTo(12));
      for (final e in events) {
        expect(e.hasVerifiedSource, isTrue, reason: e.id);
        expect(e.sourceUrl, startsWith('https://'));
        expect(e.visibilityConditionsAr, isNotEmpty);
        expect(e.geographicVisibilityAr, isNotEmpty);
        expect(
          e.timePrecision,
          isNot(SkyEventTimePrecision.exactLocal),
          reason: 'المصدر لم يعطِ وقتًا بالساعة: ${e.id}',
        );
        expect(e.startsAtLocal.hour, 0);
      }
    });

    test('يحتوي على تواريخ ناسا المعلنة للكسوف والزخات', () {
      final ids = NasaEventCatalog.all().map((e) => e.id).toSet();
      expect(ids, contains('solar-total-2027-08-02'));
      expect(ids, contains('lunar-penumbral-2027-02-20'));
      expect(ids, contains('geminids-2026'));
      expect(ids, contains('quadrantids-2027'));
    });

    test('تصفية الفترة تحترم الحدود', () {
      final events = NasaEventCatalog.inRange(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      );
      expect(events.map((e) => e.id), contains('geminids-2026'));
      expect(events.map((e) => e.id), isNot(contains('leonids-2026')));
    });
  });

  group('HorizonsClient', () {
    test('يقرأ أول صف RA/DEC من جدول Horizons', () {
      final position = HorizonsClient.parse(
        body: _horizonsSample,
        objectId: '499',
        nameAr: 'المريخ',
        queriedAtUtc: DateTime.utc(2026, 11, 27, 21),
        sourceUrl: 'https://ssd.jpl.nasa.gov/api/horizons.api',
      );
      expect(position, isNotNull);
      expect(position!.raDeg, closeTo(153.247, 1e-3));
      expect(position.decDeg, closeTo(13.42698, 1e-5));
      expect(position.sourceName, HorizonsClient.sourceName);
    });

    test('يرفض الجدول التالف أو القيم الخارجة من المدى', () {
      expect(
        HorizonsClient.parse(
          body: 'no ephemeris here',
          objectId: '499',
          nameAr: 'المريخ',
          queriedAtUtc: DateTime.utc(2026),
          sourceUrl: 'https://ssd.jpl.nasa.gov/api/horizons.api',
        ),
        isNull,
      );
      expect(
        HorizonsClient.parse(
          body: _horizonsSample.replaceFirst('153.24700', '999.0'),
          objectId: '499',
          nameAr: 'المريخ',
          queriedAtUtc: DateTime.utc(2026),
          sourceUrl: 'https://ssd.jpl.nasa.gov/api/horizons.api',
        ),
        isNull,
      );
    });

    test('لا يخترع موضعًا عند فشل HTTP', () async {
      final client = HorizonsClient(
        client: _fakeHttp(_horizonsSample, statusCode: 503),
      );
      final result = await client.position(
        commandId: '499',
        nameAr: 'المريخ',
        atUtc: DateTime.utc(2026, 11, 27, 21),
      );
      expect(result, isNull);
    });
  });

  group('AstronomyRepository', () {
    late InMemoryAstroStore store;
    late AstronomyRepository repository;

    setUp(() {
      store = InMemoryAstroStore();
      repository = AstronomyRepository(
        calculator: const SkyCalculator(),
        store: store,
      );
    });

    test('يخزّن اللقطة ويعيدها من الذاكرة عند الطلب التالي', () async {
      final args = (
        localDate: DateTime(2026, 11, 27),
        observingAtLocal: DateTime(2026, 11, 27, 21),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final first = await repository.snapshotForDay(
        localDate: args.localDate,
        observingAtLocal: args.observingAtLocal,
        latitude: args.latitude,
        longitude: args.longitude,
      );
      final second = await repository.snapshotForDay(
        localDate: args.localDate,
        observingAtLocal: args.observingAtLocal,
        latitude: args.latitude,
        longitude: args.longitude,
      );
      expect(second.calculatedAtUtc, first.calculatedAtUtc);
      expect(
        store.read(
          repository.snapshotKey(
            localDate: args.localDate,
            observingAtLocal: args.observingAtLocal,
            latitude: args.latitude,
            longitude: args.longitude,
          ),
        ),
        isNotNull,
      );
    });

    test('التحديث القسري يعيد حساب اللقطة', () async {
      final first = await repository.snapshotForDay(
        localDate: DateTime(2026, 11, 27),
        observingAtLocal: DateTime(2026, 11, 27, 21),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final refreshed = await repository.snapshotForDay(
        localDate: DateTime(2026, 11, 27),
        observingAtLocal: DateTime(2026, 11, 27, 21),
        latitude: 30.0444,
        longitude: 31.2357,
        forceRefresh: true,
      );
      expect(refreshed.calculatedAtUtc, isA<DateTime>());
      expect(refreshed.positions.length, first.positions.length);
    });

    test('الأحداث تجمع ناسا وأطوار القمر مرتبة وموثّقة', () async {
      final events = await repository.eventsInRange(
        from: DateTime(2026, 12, 1),
        to: DateTime(2027, 1, 10),
      );
      expect(events, isNotEmpty);
      for (final e in events) {
        expect(e.hasVerifiedSource, isTrue);
      }
      for (var i = 1; i < events.length; i++) {
        expect(
          !events[i].startsAtLocal.isBefore(events[i - 1].startsAtLocal),
          isTrue,
        );
      }
      expect(events.map((e) => e.id), contains('geminids-2026'));
      expect(
        events.where((e) => e.category == SkyEventCategory.moonPhase),
        isNotEmpty,
      );
    });

    test('سماء الميلاد تعرض مواضع وتنبيهًا بلا تفسير شخصي', () async {
      final result = await repository.birthSky(
        BirthSkyInput(
          localDate: DateTime(1990, 7, 15, 21),
          latitude: 30.0444,
          longitude: 31.2357,
          cityNameAr: 'القاهرة',
        ),
      );
      expect(result.positions.length, 9);
      expect(result.moon.illuminationPercent, inRange(0, 100));
      expect(result.disclaimerAr, kAstronomyDisclaimer);
      expect(result.calculatedAtUtc.isUtc, isTrue);
      for (final e in result.eventsOnDate) {
        expect(e.hasVerifiedSource, isTrue);
      }
    });

    test('سماء الميلاد تُظهر الأوضاع الهندسية المحسوبة في يومها فقط', () async {
      final newMoon = engine
          .moonPhaseEventsInYear(2027)
          .firstWhere((e) => e.kind == engine.MoonPhaseEventKind.newMoon);
      final local = newMoon.utc.toLocal();
      final result = await repository.birthSky(
        BirthSkyInput(localDate: DateTime(local.year, local.month, local.day)),
      );
      expect(
        result.aspects.any(
          (a) =>
              a.firstId == 'sun' &&
              a.secondId == 'moon' &&
              a.kindWireId == 'conjunction',
        ),
        isTrue,
      );
      for (final aspect in result.aspects) {
        expect(aspect.firstAr, isNotEmpty);
        expect(aspect.kindAr, isNotEmpty);
        expect(aspect.orbDeg, greaterThan(0));
      }
      expect(result.toJson()['aspects'], isA<List>());
    });

    test('التحقق عن بُعد يعيد null عندما لا يكون العميل مضبوطًا', () async {
      final position = await repository.verifyPosition(
        objectId: 'mars',
        atUtc: DateTime.utc(2026, 11, 27, 21),
      );
      expect(position, isNull);
    });
  });
}
