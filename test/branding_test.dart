/// اختبارات هوية «نور»: الثيم، التباين، اللوجو حسب الثيم، وترخيص الخطوط.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/core/theme/noor_theme.dart';
import 'package:noor/features/settings/about_screen.dart';
import 'package:noor/features/settings/sources_screen.dart';

double _channelLuminance(double value) {
  final c = value / 255;
  return c <= 0.03928
      ? c / 12.92
      : math.pow((c + 0.055) / 1.055, 2.4) as double;
}

double _luminance(Color color) =>
    0.2126 * _channelLuminance(color.r * 255) +
    0.7152 * _channelLuminance(color.g * 255) +
    0.0722 * _channelLuminance(color.b * 255);

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final light = la > lb ? la : lb;
  final dark = la > lb ? lb : la;
  return (light + 0.05) / (dark + 0.05);
}

Widget _harness(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: brightness == Brightness.dark ? NoorTheme.dark() : NoorTheme.light(),
    home: child,
  );
}

void main() {
  test('أزواج النص في الثيمين لا تقل عن 4.5:1', () {
    for (final theme in [NoorTheme.light(), NoorTheme.dark()]) {
      final s = theme.colorScheme;
      final pairs = <(Color, Color)>[
        (s.onSurface, s.surface),
        (s.onPrimary, s.primary),
        (s.onSecondary, s.secondary),
        (s.onPrimaryContainer, s.primaryContainer),
        (s.onSecondaryContainer, s.secondaryContainer),
        (s.onError, s.error),
      ];
      for (final (foreground, background) in pairs) {
        expect(
          _contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: '$foreground on $background',
        );
      }
    }
  });

  testWidgets('شاشة عن التطبيق تعرض اللوجو الفاتح مع RTL', (tester) async {
    await tester.pumpWidget(_harness(const AboutScreen()));
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.byType(AboutScreen))),
      TextDirection.rtl,
    );
    final image = tester.widget<Image>(find.byType(Image, skipOffstage: false));
    expect(
      (image.image as AssetImage).assetName,
      'assets/brand/logo/noor_logo_horizontal_light.png',
    );
  });

  testWidgets('شاشة عن التطبيق تستخدم اللوجو الداكن في الوضع الليلي', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(const AboutScreen(), brightness: Brightness.dark),
    );
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(find.byType(Image, skipOffstage: false));
    expect(
      (image.image as AssetImage).assetName,
      'assets/brand/logo/noor_logo_horizontal_dark.png',
    );
  });

  testWidgets('شاشة المصادر تعرض الخطوط وترخيصها المضمّن', (tester) async {
    await tester.pumpWidget(_harness(const AppSourcesScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Tajawal'), findsOneWidget);
    expect(find.text('Amiri Quran'), findsOneWidget);
    await tester.tap(find.text('نص ترخيص الخطوط (FONTS_LICENSE.md)'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      contains('SIL Open Font License 1.1'),
    );
  });
}
