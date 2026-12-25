import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/presentation/design/sky_painters.dart';
import 'package:noor/astronomy/presentation/design/sky_palette.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final fontLoader = FontLoader('Tajawal')
      ..addFont(rootBundle.load('assets/fonts/Tajawal-Regular.ttf'));
    await fontLoader.load();
  });

  const monthLabels = <String>[
    'توت',
    'بابه',
    'هاتور',
    'كياك',
    'طوبة',
    'مشري',
    'برمهات',
    'برمودة',
    'بشنس',
    'بؤونة',
    'أبيب',
    'مسرى',
  ];

  testWidgets('calendar wheel golden keeps the Coptic seasons legible', (
    tester,
  ) async {
    final key = ValueKey<String>('calendar_wheel');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: SkyPalette.nightStart,
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox.square(
                dimension: 220,
                child: CustomPaint(
                  painter: SkyCalendarWheelPainter(
                    currentMonth: 1,
                    seasonIndex: 0,
                    sothicProgress: 0.25,
                    monthLabels: monthLabels,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/calendar_wheel.png'),
    );
  });

  test('calendar wheel repaints only when its documented inputs change', () {
    final first = SkyCalendarWheelPainter(
      currentMonth: 1,
      seasonIndex: 0,
      sothicProgress: 0.25,
      monthLabels: monthLabels,
    );
    expect(first.shouldRepaint(first), isFalse);
    expect(
      first.shouldRepaint(
        SkyCalendarWheelPainter(
          currentMonth: 1,
          seasonIndex: 0,
          sothicProgress: 0.25001,
          monthLabels: monthLabels,
        ),
      ),
      isFalse,
    );
    expect(
      first.shouldRepaint(
        SkyCalendarWheelPainter(
          currentMonth: 2,
          seasonIndex: 0,
          sothicProgress: 0.25,
          monthLabels: monthLabels,
        ),
      ),
      isTrue,
    );
  });
}
