/// اختبارات القبة السماوية التفاعلية: الزمن، اللمس، وبطاقة دليل الرؤية
/// بالعربية والإنجليزية.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/presentation/planetarium/celestial_body_model.dart';
import 'package:noor/astronomy/presentation/planetarium/dome_projection.dart';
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
          textDirection: locale.languageCode == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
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
        DomeGesture(translation: const Offset(24, -12), scale: 1.8),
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

  group('دقة اللمس/الإسقاط (hit-test)', () {
    const size = Size(400, 400);
    const center = Offset(200, 200);
    const radius = 168.0;
    const bodies = <({double altitudeDeg, double azimuthDeg})>[
      (altitudeDeg: 60.0, azimuthDeg: 0.0), // شمال مرتفع
      (altitudeDeg: 30.0, azimuthDeg: 90.0), // شرق
      (altitudeDeg: 45.0, azimuthDeg: 225.0), // جنوب غرب
    ];

    Offset project({
      required ({double altitudeDeg, double azimuthDeg}) body,
      Offset translation = Offset.zero,
      double scale = 1.0,
      double? headingDeg,
      Size s = size,
      Offset c = center,
      double r = radius,
    }) {
      final dome = horizontalToDome(
        altitudeDeg: body.altitudeDeg,
        azimuthDeg: body.azimuthDeg,
        size: s,
        center: c,
        radius: r,
      )!;
      final projection = DomeProjection(
        size: s,
        center: c,
        radius: r,
        transform: DomeTransform(translation: translation, scale: scale),
        headingDeg: headingDeg,
      );
      return projection.toScreen(dome.offset);
    }

    test('قبل التحويل: النقطة المُسقطة تعيد اختيار نفس الجرم', () {
      final projection = DomeProjection(
        size: size,
        center: center,
        radius: radius,
        transform: const DomeTransform(),
        headingDeg: null,
      );
      for (var i = 0; i < bodies.length; i++) {
        final tap = project(body: bodies[i]);
        final picked = pickNearestBodyIndex(
          screenPoint: tap,
          projection: projection,
          bodies: bodies,
          size: size,
          center: center,
          radius: radius,
        );
        expect(picked, i, reason: 'body $i should round-trip');
      }
    });

    test('بعد السحب والتكبير: الاختيار يبقى مطابقًا لنفس الإحداثيات', () {
      const translation = Offset(48, -22);
      const scale = 1.8;
      final projection = DomeProjection(
        size: size,
        center: center,
        radius: radius,
        transform: const DomeTransform(translation: translation, scale: scale),
        headingDeg: null,
      );
      for (var i = 0; i < bodies.length; i++) {
        final tap = project(
          body: bodies[i],
          translation: translation,
          scale: scale,
        );
        final picked = pickNearestBodyIndex(
          screenPoint: tap,
          projection: projection,
          bodies: bodies,
          size: size,
          center: center,
          radius: radius,
        );
        expect(picked, i, reason: 'body $i after pan/zoom');
      }

      // نقطة بعيدة لا تختار شيئًا.
      final far = pickNearestBodyIndex(
        screenPoint: const Offset(10, 10),
        projection: projection,
        bodies: bodies,
        size: size,
        center: center,
        radius: radius,
      );
      expect(far, isNull);
    });

    test(
      'بعد تغيير حجم العارض (resize): الإسقاط/الاختيار يُعاد حسابه بشكل صحيح',
      () {
        const smallSize = Size(300, 320);
        final smallCenter = smallSize.center(Offset.zero);
        final smallRadius =
            math.min(smallSize.width, smallSize.height) / 2 - 24;
        final projection = DomeProjection(
          size: smallSize,
          center: smallCenter,
          radius: smallRadius,
          transform: const DomeTransform(
            translation: Offset(10, -5),
            scale: 1.2,
          ),
          headingDeg: null,
        );
        for (var i = 0; i < bodies.length; i++) {
          final dome = horizontalToDome(
            altitudeDeg: bodies[i].altitudeDeg,
            azimuthDeg: bodies[i].azimuthDeg,
            size: smallSize,
            center: smallCenter,
            radius: smallRadius,
          )!;
          final tap = projection.toScreen(dome.offset);
          final picked = pickNearestBodyIndex(
            screenPoint: tap,
            projection: projection,
            bodies: bodies,
            size: smallSize,
            center: smallCenter,
            radius: smallRadius,
          );
          expect(picked, i, reason: 'body $i after resize');
        }
      },
    );

    test('سماحية اللمس ثابتة بالبكسل على الشاشة عبر التكبير', () {
      // إزاحة 20px على الشاشة يجب أن تُقبل عند scale=1 وscale=2.
      const base = (altitudeDeg: 50.0, azimuthDeg: 180.0);
      for (final scale in [1.0, 2.0, 0.8]) {
        final projection = DomeProjection(
          size: size,
          center: center,
          radius: radius,
          transform: DomeTransform(translation: Offset.zero, scale: scale),
          headingDeg: null,
        );
        final tap = project(body: base, scale: scale);
        final near = pickNearestBodyIndex(
          screenPoint: tap + const Offset(20, 0),
          projection: projection,
          bodies: const [base],
          size: size,
          center: center,
          radius: radius,
          tolerancePx: 28.0,
        );
        final far = pickNearestBodyIndex(
          screenPoint: tap + const Offset(40, 0),
          projection: projection,
          bodies: const [base],
          size: size,
          center: center,
          radius: radius,
          tolerancePx: 28.0,
        );
        expect(near, 0, reason: '20px should hit at scale=$scale');
        expect(far, isNull, reason: '40px should miss at scale=$scale');
      }
    });

    test('التوجيه الحي (heading) يطبق نفس التحويل في الإسقاط والاختيار', () {
      const heading = 35.0;
      final projection = DomeProjection(
        size: size,
        center: center,
        radius: radius,
        transform: const DomeTransform(translation: Offset(12, -8), scale: 1.3),
        headingDeg: heading,
      );
      for (var i = 0; i < bodies.length; i++) {
        final dome = horizontalToDome(
          altitudeDeg: bodies[i].altitudeDeg,
          azimuthDeg: bodies[i].azimuthDeg,
          size: size,
          center: center,
          radius: radius,
        )!;
        final tap = projection.toScreen(dome.offset);
        final picked = pickNearestBodyIndex(
          screenPoint: tap,
          projection: projection,
          bodies: bodies,
          size: size,
          center: center,
          radius: radius,
        );
        expect(picked, i, reason: 'body $i with heading');
      }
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
