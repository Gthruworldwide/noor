import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/data/education_content.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/core/theme.dart';
import 'package:noor/discovery/models/discovery_models.dart';
import 'package:noor/discovery/presentation/daily_discovery_screen.dart';
import 'package:noor/discovery/services/daily_discovery_engine.dart';
import 'package:noor/discovery/services/daily_discovery_service.dart';
import 'package:noor/discovery/services/discovery_event_source.dart';
import 'package:noor/discovery/services/discovery_personalizer.dart';
import 'package:noor/discovery/services/prayer_summary.dart';
import 'package:noor/identity/models/identity_models.dart';
import 'package:noor/identity/presentation/identity_card_screen.dart';
import 'package:noor/identity/repositories/identity_repository.dart';
import 'package:noor/services/prayer_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDiscoveryService extends DailyDiscoveryService {
  _FakeDiscoveryService(this.feed)
    : super(
        repository: AstronomyRepository(
          calculator: const SkyCalculator(),
          store: InMemoryAstroStore(),
        ),
        identityRepository: IdentityRepository(),
        eventSource: DiscoveryEventSource(),
        engine: const DailyDiscoveryEngine(),
        prayerProvider: PrayerSummaryProvider(prayerService: PrayerService()),
      );

  final DiscoveryFeed feed;

  @override
  Future<DiscoveryFeed> load({
    DateTime? now,
    String? timeZoneName,
    int days = 30,
  }) async => feed;
}

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: AppTheme.build(Brightness.dark),
  builder: (context, widget) => Directionality(
    textDirection: TextDirection.rtl,
    child: widget ?? const SizedBox.shrink(),
  ),
  home: child,
);

/// يوسّع مساحة الاختبار كي تُبنى كل أقسام القائمة الطويلة، فتُختبر النصوص
/// وضوابط السلامة فعليًا بدل افتراض أنها موجودة خارج الشاشة.
void _showWholeList(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 7000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

DiscoveryFeed _feed() {
  final event = DiscoveryEvent(
    id: 'solar-total-2027-08-02',
    titleAr: 'كسوف شمسي كلي',
    descriptionAr: 'يمر القمر بين الشمس والأرض وفق وصف ناسا.',
    utcTimestamp: DateTime.utc(2027, 8, 2),
    localTimestamp: DateTime(2027, 8, 2),
    category: DiscoveryEventCategory.exceptional,
    timePrecision: SkyEventTimePrecision.sourceDateOnly,
    visibilityRegionAr: 'مرئي في مصر وشمال أفريقيا',
    visibilityConditionsAr: 'المشاهدة الآمنة فقط',
    sourceName: 'NASA Science',
    sourceUrl: 'https://science.nasa.gov/eclipses/',
    verifiedAtUtc: DateTime.utc(2026, 11, 27),
    scientificConfidence: DiscoveryConfidence.high,
  );
  final view = DiscoveryEventView(
    event: event,
    locallyVisible: true,
    matchesInterests: true,
  );
  final topic = EducationContent.topicById('eclipses')!;
  return DiscoveryFeed(
    generatedAtLocal: DateTime(2027, 8, 2, 9),
    timeZoneName: 'Africa/Cairo',
    prayer: const PrayerSummary(
      locationLabelAr: 'القاهرة (تقريب معلن)',
      nextPrayerAr: 'الصلاة القادمة: الظهر',
      nextPrayerAtLocal: null,
      timesAr: ['الظهر: 12:03'],
    ),
    primary: view,
    events: [view],
    exceptionalEvents: [view],
    locallyVisibleEvents: [view],
    learning: DiscoveryLearningPlan(
      scientificClaims: [topic.claims.first],
      topics: [topic],
      historicalClaims: [],
      islamicFocus: ['راجع آخر موضع محفوظ في المصحف؛ لا تُنشأ آيات من الهوية.'],
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('بطاقة الهوية', () {
    testWidgets('تعرض الاختيارات بلا درجة أو ترتيب', (tester) async {
      _showWholeList(tester);
      final repository = IdentityRepository();
      await repository.reset();
      await tester.pumpWidget(_app(IdentityCardScreen(repository: repository)));
      await tester.pumpAndSettle();
      expect(find.text('بطاقة هوية نور'), findsOneWidget);
      expect(find.textContaining('لا درجة'), findsOneWidget);
      expect(find.text('لم تختر أي مسار بعد.'), findsOneWidget);
      expect(find.text('لم تختر مستوى بعد'), findsOneWidget);
      expect(find.textContaining('حظك'), findsNothing);
      expect(find.textContaining('درجة التدين'), findsNothing);
      final direction = Directionality.of(
        tester.element(find.text('بطاقة هوية نور')),
      );
      expect(direction, TextDirection.rtl);
      final buttonSize = tester.getSize(find.byType(FilledButton).first);
      expect(buttonSize.height, greaterThanOrEqualTo(48));
    });

    testWidgets('تختار منطقة الرصد صراحةً وتُحفظ محليًا', (tester) async {
      _showWholeList(tester);
      final repository = IdentityRepository();
      await repository.reset();
      await tester.pumpWidget(_app(IdentityCardScreen(repository: repository)));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('تعديل الهوية والإشعارات'));
      await tester.tap(find.text('تعديل الهوية والإشعارات'));
      await tester.pumpAndSettle();
      expect(find.text('منطقة الرصد (اختيارية)'), findsOneWidget);

      final dropdown = find.byType(DropdownButtonFormField<ObservationRegion>);
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('مصر').last);
      await tester.pumpAndSettle();

      final save = find.text('حفظ الهوية');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        (await repository.load()).observationRegion,
        ObservationRegion.egypt,
      );
    });
  });

  group('اكتشاف اليوم', () {
    testWidgets('يعرض الأسئلة الخمسة ويبقي الحدث الاستثنائي ظاهرًا', (
      tester,
    ) async {
      _showWholeList(tester);
      await tester.pumpWidget(
        _app(
          DailyDiscoveryScreen(
            service: _FakeDiscoveryService(_feed()),
            identityRepository: IdentityRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('اكتشاف اليوم'), findsOneWidget);
      expect(find.text('١) حدث اليوم المهم'), findsOneWidget);
      expect(find.text('٢) لماذا يهم علميًا؟'), findsOneWidget);
      expect(find.text('٣) هل يمكن رصده من موقعي؟'), findsOneWidget);
      expect(find.text('٤) ماذا أتعلم عنه؟'), findsOneWidget);
      expect(find.text('٥) معلومات تاريخية ذات صلة'), findsOneWidget);
      expect(find.text('كسوف شمسي كلي'), findsWidgets);
      expect(
        find.text('الأحداث الاستثنائية العالمية (تبقى ظاهرة دائمًا)'),
        findsOneWidget,
      );
      expect(find.textContaining('المصدر: NASA Science'), findsWidgets);
      expect(find.textContaining('حظك'), findsNothing);
      expect(find.textContaining('شخصيتك'), findsNothing);
      final direction = Directionality.of(
        tester.element(find.text('اكتشاف اليوم')),
      );
      expect(direction, TextDirection.rtl);
    });

    testWidgets('يقول صراحة إن الرؤية غير مؤكدة عند غياب مطابقة المصدر', (
      tester,
    ) async {
      _showWholeList(tester);
      final feed = _feed();
      final view = DiscoveryEventView(
        event: feed.primary!.event,
        locallyVisible: false,
        matchesInterests: false,
      );
      final updated = DiscoveryFeed(
        generatedAtLocal: feed.generatedAtLocal,
        timeZoneName: feed.timeZoneName,
        prayer: feed.prayer,
        primary: view,
        events: [view],
        exceptionalEvents: [view],
        locallyVisibleEvents: const [],
        learning: feed.learning,
      );
      await tester.pumpWidget(
        _app(
          DailyDiscoveryScreen(
            service: _FakeDiscoveryService(updated),
            identityRepository: IdentityRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('لا نُعلن رؤية محلية'), findsOneWidget);
    });
  });
}
