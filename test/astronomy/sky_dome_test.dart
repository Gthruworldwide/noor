import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/presentation/design/sky_design.dart';
import 'package:noor/astronomy/presentation/sky_map.dart';

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('ar'),
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  final at = DateTime.utc(2026, 6, 15, 21);
  const calculator = SkyCalculator();

  test('أسماء الأجرام المتقاربة لا تتراكب', () {
    const canvas = Size(320, 320);
    final candidates = <({Offset point, Size size})>[
      for (var i = 0; i < 6; i++)
        (point: Offset(150 + i * 2, 150 + i * 3), size: const Size(34, 16)),
    ];
    final boxes = layoutSkyDomeLabels(
      candidates: candidates,
      canvasSize: canvas,
    );
    expect(boxes, hasLength(candidates.length));
    for (var i = 0; i < boxes.length; i++) {
      expect(boxes[i].left, greaterThanOrEqualTo(4));
      expect(boxes[i].top, greaterThanOrEqualTo(4));
      expect(boxes[i].right, lessThanOrEqualTo(canvas.width - 4));
      expect(boxes[i].bottom, lessThanOrEqualTo(canvas.height - 4));
      for (var j = i + 1; j < boxes.length; j++) {
        expect(boxes[i].overlaps(boxes[j]), isFalse);
      }
    }
  });

  testWidgets('القبة تحترم RTL وبدائل الأجرام لا تقل عن ٤٨ بكسل', (
    tester,
  ) async {
    final positions = calculator.positionsAt(
      atLocal: at,
      latitude: 30.0444,
      longitude: 31.2357,
    );
    await tester.pumpWidget(
      _app(
        SkyMap(positions: positions, sunAltitudeDeg: -20, observingAtLocal: at),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'الآن'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    final venus = find.widgetWithText(InkWell, 'الزهرة');
    expect(venus, findsOneWidget);
    expect(tester.getSize(venus).height, greaterThanOrEqualTo(skyTouchTarget));
    expect(
      Directionality.of(tester.element(find.text('خريطة السماء'))),
      TextDirection.rtl,
    );
  });

  testWidgets('شريط الوقت يعيد حساب المواضع من المحرك عند الطلب', (
    tester,
  ) async {
    final positions = calculator.positionsAt(
      atLocal: at,
      latitude: 30.0444,
      longitude: 31.2357,
    );
    var calls = 0;
    DateTime? requested;
    await tester.pumpWidget(
      _app(
        SkyMap(
          positions: positions,
          sunAltitudeDeg: -20,
          observingAtLocal: at,
          positionsAt: (time) {
            calls++;
            requested = time;
            return calculator.positionsAt(
              atLocal: time,
              latitude: 30.0444,
              longitude: 31.2357,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.onChanged, isNotNull);
    slider.onChanged!(120);
    await tester.pump();

    expect(calls, 1);
    expect(requested!.difference(at).inMinutes, 120);
    expect(find.textContaining('الوقت المعروض:'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(InkWell, 'الزهرة'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'الزهرة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('المطلع المستقيم:'), findsOneWidget);
    expect(find.textContaining('الارتفاع:'), findsOneWidget);
    expect(find.textContaining('التقييم فلكي تقريبي'), findsOneWidget);
  });

  test('الرسم يعتمد على CustomPainter ويرسم الاتجاهات العربية', () {
    final source = File('lib/astronomy/presentation/sky_map.dart')
        .readAsStringSync();
    for (final direction in ['شمال', 'شرق', 'جنوب', 'غرب']) {
      expect(source.contains("'$direction'"), isTrue);
    }
    expect(source.contains('extends CustomPainter'), isTrue);
    expect(source.contains('RepaintBoundary'), isTrue);
    expect(source.contains('skyTouchTarget'), isTrue);
  });
}
