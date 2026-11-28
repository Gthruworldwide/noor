import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/presentation/design/sky_palette.dart';
import 'package:noor/core/theme/noor_theme.dart';

double _contrast(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('نصوص المرحلة E تحقق تباين ٤٫٥:١ على خلفية الليل', () {
    for (final background in [SkyPalette.nightStart, SkyPalette.nightEnd]) {
      for (final foreground in [
        NoorColors.sand,
        SkyPalette.starDust,
        NoorColors.goldLight,
        NoorColors.tealLight,
        SkyPalette.evidenceUnverified,
      ]) {
        expect(
          _contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: '$foreground on $background',
        );
      }
    }
  });
}
