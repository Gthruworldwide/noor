import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/core/theme.dart';
import 'package:noor/discovery/models/discovery_models.dart';
import 'package:noor/discovery/presentation/sectioned_discovery_screen.dart';
import 'package:noor/discovery/services/daily_discovery_engine.dart';
import 'package:noor/discovery/services/daily_discovery_service.dart';
import 'package:noor/discovery/services/discovery_event_source.dart';
import 'package:noor/discovery/services/discovery_section_service.dart';
import 'package:noor/discovery/services/prayer_summary.dart';
import 'package:noor/identity/models/identity_models.dart';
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
  Future<DiscoveryFeed> forIdentity({
    required NoorIdentity identity,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('الأقسام الأربعة لها تنقّل وفلاتر وإشعارات مستقلة', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = IdentityRepository();
    await repository.reset();
    final event = DiscoveryEvent(
      id: 'total-eclipse',
      titleAr: 'كسوف شمسي كلي',
      descriptionAr: 'وصف موثّق من ناسا',
      utcTimestamp: DateTime.utc(2027, 8, 2),
      localTimestamp: DateTime(2027, 8, 2),
      category: DiscoveryEventCategory.exceptional,
      timePrecision: SkyEventTimePrecision.sourceDateOnly,
      visibilityRegionAr: 'مرئي في مصر',
      visibilityConditionsAr: 'مشاهدة آمنة فقط',
      sourceName: 'NASA Science',
      sourceUrl: 'https://science.nasa.gov/eclipses/',
      verifiedAtUtc: DateTime.utc(2026, 11, 27),
      scientificConfidence: DiscoveryConfidence.high,
    );
    final feed = const DailyDiscoveryEngine().build(
      identity: const NoorIdentity(),
      events: [event],
      now: DateTime(2027, 8, 2, 9),
      timeZoneName: 'Africa/Cairo',
    );
    await tester.pumpWidget(
      _app(
        SectionedDiscoveryScreen(
          discoveryService: _FakeDiscoveryService(feed),
          identityRepository: repository,
          sectionService: const DiscoverySectionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Tab), findsNWidgets(4));
    expect(find.text('تنبيه الاكتشاف الديني'), findsOneWidget);
    await tester.tap(find.text('فلكي'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notify-astronomy')), findsOneWidget);
    expect(find.text('كسوف شمسي كلي'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('astronomy-selected')));
    await tester.pumpAndSettle();
    expect(find.text('كسوف شمسي كلي'), findsWidgets);

    await tester.tap(find.text('ديني'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notify-religious')));
    await tester.pumpAndSettle();
    final saved = await repository.load();
    expect(saved.notification.religious, isTrue);
    await repository.reset();
  });
}
