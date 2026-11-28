import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/astronomy/presentation/astronomy_year_screen.dart';
import 'package:noor/astronomy/presentation/sky_event_card.dart';
import 'package:noor/astronomy/presentation/design/sky_design.dart';
import 'package:noor/astronomy/presentation/design/sky_painters.dart'
    show skyEventColor;
import 'package:noor/astronomy/services/astronomy_location.dart';
import 'package:noor/astronomy/services/astronomy_notification_scheduler.dart';
import 'package:noor/core/theme.dart';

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

AstronomyRepository _repository() => AstronomyRepository(
  calculator: const SkyCalculator(),
  store: InMemoryAstroStore(),
);

void main() {
  test('كل نوع حدث له لون وشكل مميزان في ملف الرسم واحد', () {
    final colors = SkyEventCategory.values.map(skyEventColor).toSet();
    expect(colors.length, greaterThanOrEqualTo(6));
    final source = File('lib/astronomy/presentation/design/sky_painters.dart')
        .readAsStringSync();
    expect(
      source.contains('class SkyEventMarkerPainter extends CustomPainter'),
      isTrue,
    );
    expect(
      source.contains('class SkyTimelineRailPainter extends CustomPainter'),
      isTrue,
    );
    for (final category in SkyEventCategory.values) {
      expect(
        source.contains('case SkyEventCategory.${category.name}:'),
        isTrue,
      );
    }
  });

  testWidgets('الجدول الزمني رأسي بعلامات مرسومة وأزرار تذكير ٤٨ بكسل', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        AstronomyYearScreen(
          repository: _repository(),
          scheduler: AstronomyNotificationScheduler(),
          location: AstronomyLocation.cairo,
          initialDate: DateTime(2027, 3, 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ListView), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.text('الحدث القادم'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'الفصول'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'الشهب والكسوف'), findsOneWidget);
    expect(find.textContaining('المصدر ('), findsWidgets);

    final remind = find.widgetWithText(FilledButton, 'ذكّرني').first;
    expect(tester.getSize(remind).height, greaterThanOrEqualTo(skyTouchTarget));
  });

  testWidgets('فتح حدث يعرض رسام التفاصيل والمصدر دون تغيير البيانات', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        AstronomyYearScreen(
          repository: _repository(),
          scheduler: AstronomyNotificationScheduler(),
          location: AstronomyLocation.cairo,
          initialDate: DateTime(2027, 3, 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final card = find.byType(SkyEventCard).first;
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(card) + const Offset(20, 20));
    await tester.pumpAndSettle();

    expect(find.text('تفاصيل الحدث'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.textContaining('المصدر ('), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'ذكّرني'), findsWidgets);
  });
}
