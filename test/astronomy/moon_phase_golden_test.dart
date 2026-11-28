import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/presentation/design/sky_painters.dart';
import 'package:noor/astronomy/presentation/design/sky_palette.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const phases = <({String name, double illumination, bool waxing})>[
    (name: 'new', illumination: 0, waxing: true),
    (name: 'crescent', illumination: 25, waxing: true),
    (name: 'quarter', illumination: 50, waxing: true),
    (name: 'gibbous', illumination: 75, waxing: true),
    (name: 'full', illumination: 100, waxing: true),
  ];

  for (final phase in phases) {
    testWidgets('moon ${phase.name} is painted from illumination only', (
      tester,
    ) async {
      final key = ValueKey<String>('moon_${phase.name}');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: SkyPalette.nightStart,
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox.square(
                  dimension: 160,
                  child: CustomPaint(
                    painter: SkyMoonPainter(
                      illuminationPercent: phase.illumination,
                      waxing: phase.waxing,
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
        matchesGoldenFile('goldens/moon_${phase.name}.png'),
      );
    });
  }

  test('the terminator repaints only when geometry changes', () {
    final first = SkyMoonPainter(illuminationPercent: 25, waxing: true);
    expect(first.shouldRepaint(first), isFalse);
    expect(
      first.shouldRepaint(
        SkyMoonPainter(illuminationPercent: 25.0001, waxing: true),
      ),
      isFalse,
    );
    expect(
      first.shouldRepaint(
        SkyMoonPainter(illuminationPercent: 25, waxing: false),
      ),
      isTrue,
    );
  });
}
