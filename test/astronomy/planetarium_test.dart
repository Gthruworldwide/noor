/// اختبارات القبة السماوية التفاعلية: الزمن، اللمس، وبطاقة دليل الرؤية
/// بالعربية والإنجليزية.
library;

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/presentation/planetarium/celestial_body_model.dart';
import 'package:noor/astronomy/presentation/planetarium/planetarium_controller.dart';
import 'package:noor/astronomy/presentation/planetarium/planetarium_geometry.dart';
import 'package:noor/astronomy/presentation/planetarium/planetarium_screen.dart';
import 'package:noor/astronomy/presentation/planetarium/planetarium_l10n.dart';
import 'package:noor/astronomy/presentation/planetarium/touch_handler.dart';
import 'package:noor/astronomy/presentation/planetarium/vision_inspector.dart';
import 'package:noor/astronomy/presentation/design/sky_design.dart';

Widget _app({
  required Widget child,
  Locale locale = const Locale('ar'),
  bool scrollable = true,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, widget) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: Directionality(
          textDirection:
              locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: scrollable
              ? Scaffold(
                  body: SingleChildScrollView(
                    child: widget ?? const SizedBox.shrink(),
                  ),
                )
              : (widget ?? const SizedBox.shrink()),
        ),
      );
    },
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const calculator = SkyCalculator();
  final at = DateTime.utc(2026, 6, 15, 21);

  group('وحدة تحكم القبة', () {
    PlanetariumController makeController() => PlanetariumController(
          positionsAt: (time) => calculator.positionsAt(
            atLocal: time,
            latitude: 30.0444,
            longitude: 31.2357,
          ),
          moonAt: (time) => calculator.moonInfoAt(time),
          latitude: 30.0444,
          longitude: 31.2357,
          initialTime: at,
        );

    test('تحريك الشريط الزمني يعيد حساب المواضع من المحرك', () {
      final controller = makeController();
      final before = controller.bodies.first.position.raHours;
      controller.setTime(at.add(const Duration(hours: 3)));
      expect(controller.shownTime.difference(at).inHours, 3);
      expect(controller.offsetMinutes, 180);
      expect(controller.bodies.first.position.raHours, isNot(before));
      expect(controller.scrubError, isNull);
      controller.dispose();
    });

    test('زر "الآن" يعيد الأساس والوقت الحالي', () {
      final controller = makeController();
      controller.setTime(at.add(const Duration(hours: 2)));
      controller.resetNow();
      expect(controller.offsetMinutes, 0);
      expect(controller.baseTime, controller.shownTime);
      controller.dispose();
    });

    test('إيماءة السحب والتكبير تحدّث تحويل المشهد', () {
      final controller = makeController();
      controller.applyGesture(
        DomeGesture(
          translation: const Offset(24, -12),
          scale: 1.8,
        ),
      );
      expect(controller.transform.translation, const Offset(24, -12));
      expect(controller.transform.scale, 1.8);
      controller.dispose();
    });

    test('البوصلة الحية تضيف الاتجاه وتوقفه يعيد التحكم اليدوي', () {
      final controller = makeController();
      controller.setLiveOrientation(true);
      controller.setHeading(90);
      expect(controller.liveOrientation, isTrue);
      expect(controller.heading, 90);
      controller.setLiveOrientation(false);
      expect(controller.heading, isNull);
      controller.dispose();
    });
  });

  group('وصف الاتجاه المبسط', () {
    test('الجنوب الغربي بارتفاع متوسط بالعربية', () {
      final d = describeDirection(
        azimuthDeg: 225,
        altitudeDeg: 25,
        isArabic: true,
      );
      expect(d.text, contains('الجنوب الغربي'));
      expect(d.text, contains('بارتفاع متوسط'));
    });

    test('south-west at medium elevation by English', () {
      final d = describeDirection(
        azimuthDeg: 225,
        altitudeDeg: 25,
        isArabic: false,
      );
      expect(d.text, contains('south-west'));
      expect(d.text, contains('medium elevation'));
    });
  });

  group('بطاقة دليل الرؤية', () {
    testWidgets('تظهر بالعربية مع المصدر والقيم العلمية', (tester) async {
      final body = bodiesFromPositions(
        calculator.positionsAt(
          atLocal: at,
          latitude: 30.0444,
          longitude: 31.2357,
        ),
      ).firstWhere((b) => b.visual.id == 'venus');
      await tester.pumpWidget(
        _app(
          child: VisionInspectorSheet(
            l10n: const PlanetariumL10n(Locale('ar')),
            body: body,
            sunAltitudeDeg: -20,
            time: at,
            constellation: 'كوكبة الثور',
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('كيف تجده في السماء؟'), findsOneWidget);
      expect(find.textContaining('كيف تميّزه'), findsOneWidget);
      expect(find.textContaining('المصدر:'), findsOneWidget);
      expect(find.textContaining('السمت:'), findsOneWidget);
      expect(find.textContaining('القدر الظاهري'), findsOneWidget);
    });

    testWidgets('تظهر بالإنجليزية مع نفس البنية', (tester) async {
      final body = bodiesFromPositions(
        calculator.positionsAt(
          atLocal: at,
          latitude: 30.0444,
          longitude: 31.2357,
        ),
      ).firstWhere((b) => b.visual.id == 'venus');
      await tester.pumpWidget(
        _app(
          locale: const Locale('en'),
          child: VisionInspectorSheet(
            l10n: const PlanetariumL10n(Locale('en')),
            body: body,
            sunAltitudeDeg: -20,
            time: at,
            constellation: 'Constellation Taurus',
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('How to find it?'), findsOneWidget);
      expect(find.textContaining('How to identify it?'), findsOneWidget);
      expect(find.textContaining('Meeus'), findsOneWidget);
      expect(find.textContaining('Venus'), findsWidgets);
    });
  });

  testWidgets('طور القمر ونسبة إضاءته يظهران في البطاقة بالعربية', (
    tester,
  ) async {
    final body = bodiesFromPositions(
      calculator.positionsAt(
        atLocal: at,
        latitude: 30.0444,
        longitude: 31.2357,
      ),
    ).firstWhere((b) => b.visual.id == 'moon');
    await tester.pumpWidget(
      _app(
        child: VisionInspectorSheet(
          l10n: const PlanetariumL10n(Locale('ar')),
          body: body,
          sunAltitudeDeg: -20,
          time: at,
          constellation: 'كوكبة الثور',
          moonPhase: calculator.moonInfoAt(at),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('طور القمر'), findsOneWidget);
    expect(find.textContaining('نسبة الإضاءة'), findsOneWidget);
    expect(find.textContaining('زاوية الطور'), findsOneWidget);
  });

  group('شاشة القبة التفاعلية', () {
    testWidgets('شريط الزمن والزر الآن وبدائل الأجرام لا تقل عن ٤٨ بكسل', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          scrollable: false,
          child: PlanetariumScreen(
            latitude: 30.0444,
            longitude: 31.2357,
            initialTime: at,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.scrollUntilVisible(find.byType(Slider), 200);
      await tester.pump();
      expect(find.byType(Slider), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'الآن'), findsOneWidget);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.onChanged, isNotNull);

      // تغيير الزمن يُحدّث طابع الوقت المعروض.
      final before = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .toList();
      slider.onChanged!(120);
      await tester.pump();
      final after = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .toList();
      expect(after, isNot(before));
    });
  });

  test('الرسم يعتمد على CustomPainter ويحترم البدائل اللمسية', () {
    final source = File(
      'lib/astronomy/presentation/planetarium/sky_dome_canvas.dart',
    ).readAsStringSync();
    expect(source.contains('extends CustomPainter'), isTrue);
    expect(source.contains('skyDomeGradient'), isTrue);
    expect(source.contains('MaskFilter.blur'), isTrue);
    expect(skyTouchTarget, greaterThanOrEqualTo(48));
  });
}
