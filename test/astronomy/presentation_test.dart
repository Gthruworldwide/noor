import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/presentation/astronomy_hub_screen.dart';
import 'package:noor/astronomy/presentation/birth_sky_screen.dart';
import 'package:noor/astronomy/presentation/dashboard_screen.dart';
import 'package:noor/astronomy/services/astronomy_location.dart';
import 'package:noor/astronomy/services/astronomy_notification_scheduler.dart';

AstronomyRepository _repository() => AstronomyRepository(
      calculator: SkyCalculator(),
      store: InMemoryAstroStore(),
    );

AstronomyNotificationScheduler _scheduler() => AstronomyNotificationScheduler();

Widget _app(Widget child) => MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: child,
        ),
      ),
    );

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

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
      expect(find.text('القبة السماوية الحية'), findsOneWidget);
      // new layout: SkyDome hero at top, then secondary sections in order:
      expect(find.text('أحداث السنة'), findsOneWidget);
      expect(tester.element(find.text('الفلك وأسرار السماء')), isA<Element>());
      final direction = Directionality.of(
        tester.element(find.text('الفلك وأسرار السماء')),
      );
      expect(direction, TextDirection.rtl);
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
    });
  });
}
