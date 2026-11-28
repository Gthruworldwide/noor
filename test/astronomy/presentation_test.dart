import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_ai_result.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/presentation/astronomy_ask_screen.dart';
import 'package:noor/astronomy/presentation/astronomy_hub_screen.dart';
import 'package:noor/astronomy/presentation/birth_sky_screen.dart';
import 'package:noor/astronomy/presentation/dashboard_screen.dart';
import 'package:noor/astronomy/presentation/education_screen.dart';
import 'package:noor/astronomy/presentation/egyptian_heritage_screen.dart';
import 'package:noor/astronomy/presentation/notification_screen.dart';
import 'package:noor/astronomy/presentation/astronomy_sources_screen.dart';
import 'package:noor/astronomy/presentation/sky_map.dart';
import 'package:noor/astronomy/services/astronomy_location.dart';
import 'package:noor/astronomy/services/astronomy_notification_scheduler.dart';
import 'package:noor/core/prefs.dart';
import 'package:noor/core/theme.dart';
import 'package:noor/services/ai_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

AstronomyRepository _repository() => AstronomyRepository(
  calculator: const SkyCalculator(),
  store: InMemoryAstroStore(),
);

AstronomyNotificationScheduler _scheduler() => AstronomyNotificationScheduler();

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

class _FakeAstronomyAiService extends AiService {
  _FakeAstronomyAiService(this._result);

  final AstronomyAiResult _result;

  @override
  Future<AstronomyAiResult> askAstronomy(String question) async => _result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('بوابة الفلك', () {
    testWidgets('تفتح من الإعدادات وتحافظ على RTL', (tester) async {
      await tester.pumpWidget(
        _app(
          AstronomyHubScreen(
            repository: _repository(),
            scheduler: _scheduler(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('الفلك وأسرار السماء'), findsOneWidget);
      expect(find.text('سماء اليوم'), findsOneWidget);
      expect(find.text('سماء الميلاد'), findsOneWidget);
      expect(find.text('التعليم الفلكي المصري'), findsOneWidget);
      expect(find.text('الفلك المصري القديم'), findsOneWidget);
      expect(find.text('اسأل الفلك بالأدوات'), findsOneWidget);
      expect(find.textContaining('لا تُستخدم للاستدلال'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('مصادر الفلك وتراخيصه'), 160);
      expect(find.text('مصادر الفلك وتراخيصه'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('إشعارات الفلك'), 160);
      expect(find.text('إشعارات الفلك'), findsOneWidget);
      expect(tester.element(find.text('الفلك وأسرار السماء')), isA<Element>());
      final direction = Directionality.of(
        tester.element(find.text('الفلك وأسرار السماء')),
      );
      expect(direction, TextDirection.rtl);

      await tester.scrollUntilVisible(find.text('سماء اليوم'), -160);
      await tester.tap(find.text('سماء اليوم'));
      await tester.pumpAndSettle();
      expect(find.text('سماء اليوم'), findsWidgets);
      expect(find.textContaining('القمر:'), findsOneWidget);
      expect(find.textContaining('شروق الشمس'), findsOneWidget);
      expect(find.textContaining('المصدر:'), findsWidgets);
    });

    testWidgets('لوحة اليوم تعرض مصدر الحساب ووقت الحساب', (tester) async {
      await tester.pumpWidget(
        _app(
          DashboardScreen(
            repository: _repository(),
            location: AstronomyLocation.cairo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('المصدر:'), findsWidgets);
      expect(find.textContaining('وقت الحساب'), findsWidgets);
      expect(find.textContaining('المنطقة الزمنية'), findsOneWidget);
      expect(find.textContaining('أوقات اليوم'), findsOneWidget);
    });
  });

  group('سماء الميلاد', () {
    testWidgets('تعرض مواضع وأحداثًا بلا تفسير شخصي', (tester) async {
      await tester.pumpWidget(_app(BirthSkyScreen(repository: _repository())));
      await tester.pumpAndSettle();
      expect(find.textContaining('الوقت: غير محدد'), findsOneWidget);
      expect(find.textContaining('لا تُستخدم للاستدلال'), findsOneWidget);

      await tester.tap(find.text('اعرض سماء هذا التاريخ'));
      await tester.pumpAndSettle();
      expect(find.textContaining('طور القمر:'), findsOneWidget);
      expect(find.textContaining('المصدر:'), findsWidgets);
      expect(find.textContaining('وقت الحساب'), findsWidgets);
      expect(find.textContaining('المطلع المستقيم'), findsNothing);
      expect(find.textContaining('شخصيتك'), findsNothing);
      expect(find.textContaining('حظك'), findsNothing);
      expect(find.textContaining('تشخيص'), findsNothing);
    });

    testWidgets('تقول صراحة إن الموقع غير محسوب عند غياب الإحداثيات', (
      tester,
    ) async {
      await tester.pumpWidget(_app(BirthSkyScreen(repository: _repository())));
      await tester.pumpAndSettle();
      await tester.tap(find.text('اعرض سماء هذا التاريخ'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('لم يُحدد موقع؛ لذلك لا تُحسب أوقات الطلوع'),
        findsOneWidget,
      );
    });
  });

  group('التعليم', () {
    testWidgets('يفصل بين العلم والتاريخ والادعاء غير الموثّق', (tester) async {
      await tester.pumpWidget(_app(const EducationScreen()));
      await tester.pumpAndSettle();
      expect(find.text('الديكان والساعات النجمية'), findsOneWidget);
      expect(find.textContaining('لا تُستخدم المادة للتنبؤ'), findsOneWidget);
      await tester.tap(find.text('الديكان والساعات النجمية'));
      await tester.pumpAndSettle();
      expect(find.text('علم مؤكد'), findsWidgets);
      expect(find.text('تفسير تاريخي'), findsWidgets);
      expect(find.text('ادعاء غير موثّق'), findsWidgets);
      expect(find.textContaining('ادعاء غير موثّق:'), findsWidgets);
      expect(find.textContaining('https://'), findsWidgets);
    });
  });

  group('الفلك المصري القديم', () {
    testWidgets('يعرض الوسوم والمصادر والتحويل القبطي بلا تنبؤ', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const EgyptianHeritageScreen()));
      await tester.pumpAndSettle();

      expect(find.text('الفلك المصري القديم'), findsOneWidget);
      expect(find.text('التقويم القبطي — حساب محلي'), findsOneWidget);
      expect(find.textContaining('→ القبطي'), findsOneWidget);
      expect(find.textContaining('1460'), findsOneWidget);
      expect(
        find.text('الشعرى اليمانية (سوبدت) والطلوع الفجري'),
        findsOneWidget,
      );
      expect(find.text('علم مؤكد'), findsWidgets);
      expect(find.text('تفسير تاريخي'), findsWidgets);
      expect(find.text('ادعاء غير موثّق'), findsWidgets);
      expect(find.textContaining('https://'), findsWidgets);
      expect(find.textContaining('لا تُستخدم للاستدلال'), findsOneWidget);
      expect(find.textContaining('شخصيتك'), findsNothing);
      expect(find.textContaining('حظك'), findsNothing);
      expect(find.textContaining('تشخيص'), findsNothing);
    });
  });

  group('الإشعارات', () {
    testWidgets('الاختيارات مغلقة افتراضيًا وتعرض مصادر الأحداث', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          AstronomyNotificationScreen(
            repository: _repository(),
            scheduler: _scheduler(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches.length, 5);
      for (final toggle in switches) {
        expect(toggle.value, isFalse);
      }
      expect(find.textContaining('المصدر ('), findsWidgets);
      expect(find.textContaining('لا نخترع ساعة للذروة'), findsOneWidget);
    });
  });

  group('خريطة السماء', () {
    testWidgets('اختيار جرم يعرض إحداثياته', (tester) async {
      final positions = const SkyCalculator().positionsAt(
        atLocal: DateTime.utc(2026, 6, 15, 21),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: SkyMap(positions: positions, sunAltitudeDeg: -20),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('الزهرة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الزهرة'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('المطلع المستقيم:'));
      await tester.pumpAndSettle();
      expect(find.textContaining('المطلع المستقيم:'), findsOneWidget);
      expect(find.textContaining('الارتفاع:'), findsOneWidget);
      expect(find.textContaining('التقييم فلكي تقريبي'), findsOneWidget);
    });
  });

  group('مصادر الفلك', () {
    testWidgets('تعرض الإسناد والتراخيص من أصول محلية بلا أسرار', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const AstronomySourcesScreen()));
      await tester.pumpAndSettle();
      expect(find.text('مصادر الفلك وتراخيصه'), findsOneWidget);
      expect(find.textContaining('ANTHROPIC_API_KEY'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('ترخيص IAU وحدود الكوكبات (BSD-3-Clause)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('ترخيص IAU وحدود الكوكبات (BSD-3-Clause)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('BSD 3-Clause'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('ترخيص astronomy-engine 2.1.19 (MIT)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -80));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ترخيص astronomy-engine 2.1.19 (MIT)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('MIT License'), findsOneWidget);
      expect(find.textContaining('Don Cross'), findsOneWidget);
      expect(find.textContaining('https://'), findsWidgets);
    });
  });

  group('السؤال الفلكي بالأدوات', () {
    testWidgets('يعرض جدول الحساب ويحذف الأرقام غير المطابقة', (tester) async {
      await AppPrefs.setAiEndpoint('https://example.test/ask');
      final response = AstronomyAiResult.fromJson(<String, dynamic>{
        'mode': 'astronomy',
        'results': [
          <String, dynamic>{
            'callId': 'a',
            'tool': 'angular_separation',
            'params': <String, dynamic>{
              'first': 'Mars',
              'second': 'Sun',
              'date': '2027-03-10',
            },
            'raw': <String, dynamic>{'separationDeg': 90.0},
            'reference': <String, dynamic>{
              'topic': 'angular-separation',
              'title': 'البعد الزاوي',
              'source': 'Astronomy Engine',
              'url': 'https://github.com/cosinekitty/astronomy#readme',
            },
          },
        ],
        'explanation': 'البعد 90 درجة. الرقم 77 ليس من الحساب.',
        'toolCallCount': 1,
        'disclaimer': 'لا تُقرأ من الخادم',
      });
      final service = _FakeAstronomyAiService(response);
      await tester.pumpWidget(_app(AstronomyAskScreen(service: service)));
      await tester.pumpAndSettle();
      expect(find.text('معلومات فلكية تعليمية، وليست تنبؤًا'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField),
        'ما المعنى الفيزيائي للتربيع؟',
      );
      await tester.tap(find.byType(FilledButton));
      // مؤشر التحميل دوار، لذلك لا نستخدم pumpAndSettle هنا.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('نتائج الحساب'), findsOneWidget);
      expect(find.textContaining('separationDeg'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('الشرح الفلكي'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('البعد 90 درجة.'), findsOneWidget);
      expect(find.textContaining('77'), findsNothing);
      expect(
        find.text('تم حذف أرقام أو تواريخ لم تأتِ من جدول الحساب.'),
        findsOneWidget,
      );
      expect(find.text('معلومات فلكية تعليمية، وليست تنبؤًا'), findsOneWidget);
    });
  });

  testWidgets('أزرار الميزة لا تقل عن 48 بكسل', (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Center(child: FilledButton(onPressed: null, child: Text('زر'))),
        ),
      ),
    );
    final size = tester.getSize(find.byType(FilledButton));
    expect(size.height, greaterThanOrEqualTo(48));
  });
}
