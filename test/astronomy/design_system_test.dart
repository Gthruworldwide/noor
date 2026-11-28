import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/models/education_models.dart';
import 'package:noor/astronomy/presentation/design/sky_design.dart';
import 'package:noor/astronomy/presentation/design/sky_numbers.dart';
import 'package:noor/astronomy/presentation/design/sky_palette.dart';

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('ar'),
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(body: child),
  ),
);

void main() {
  setUp(() => SkyNumerals.arabicIndic.value = true);

  test('الأرقام الهندية العربية هي الافتراض ويمكن تبديلها', () {
    expect(SkyNumerals.format(123), '١٢٣');
    SkyNumerals.arabicIndic.value = false;
    expect(SkyNumerals.format(123), '123');
  });

  testWidgets('الحالات والوسوم تحترم RTL وتبقى أزرارها ٤٨ بكسل', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      _app(
        SkyBackground(
          animate: false,
          child: ListView(
            children: [
              const SourceBadge(source: 'حسابات محلية'),
              const EvidenceTag(kind: EducationClaimKind.verifiedScience),
              const SkyEmptyView('لا توجد أحداث في هذا الشهر'),
              SkyErrorView('تعذّر الحساب', onRetry: () => retries++),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('المصدر: حسابات محلية'), findsOneWidget);
    expect(find.text('علم مؤكد'), findsOneWidget);
    expect(find.text('لا توجد أحداث في هذا الشهر'), findsOneWidget);
    expect(find.text('تعذّر الحساب'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('علم مؤكد'))),
      TextDirection.rtl,
    );

    final retry = find.widgetWithText(FilledButton, 'إعادة المحاولة');
    expect(tester.getSize(retry).height, greaterThanOrEqualTo(skyTouchTarget));
    await tester.tap(retry);
    expect(retries, 1);
  });

  testWidgets('النجوم ثابتة عندما تُوقف الحركة', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app(
          SkyBackground(
            seed: 77,
            child: const Center(child: Text('سماء ساكنة')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('سماء ساكنة'), findsOneWidget);
    final stars = tester.widgetList<SkyStars>(find.byType(SkyStars));
    expect(stars, hasLength(1));
    expect(stars.single.phase, closeTo(0.45, 0.001));
  });

  test('اللوحة الفلكية تستخدم الألوان الموحّدة وتوقف الحركة صراحة', () {
    final source = File('lib/astronomy/presentation/design/sky_design.dart')
        .readAsStringSync();
    expect(source.contains('MediaQuery.maybeDisableAnimationsOf'), isTrue);
    expect(source.contains('RepaintBoundary'), isTrue);
    expect(source.contains('extends CustomPainter'), isTrue);
    expect(SkyPalette.nightStart, const Color(0xFF081530));
    expect(SkyPalette.nightEnd, const Color(0xFF0B1B3A));
    expect(SkyPalette.moonRim, const Color(0xFFF6D98A));
  });
}
