/// اختبارات واجهة عربية/إنجليزية: الاتجاه، غياب النصوص المثبّتة في وضع
/// الإنجليزية، وعدم الفيض على شاشة ضيقة مع تكبير النص.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/presentation/astronomy_year_screen.dart';
import 'package:noor/astronomy/presentation/dashboard_screen.dart';
import 'package:noor/astronomy/presentation/design/sky_design.dart';
import 'package:noor/astronomy/services/astronomy_location.dart';
import 'package:noor/astronomy/services/astronomy_notification_scheduler.dart';
import 'package:noor/core/theme.dart';
import 'package:noor/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

AstronomyRepository _repository() => AstronomyRepository(
  calculator: const SkyCalculator(),
  store: InMemoryAstroStore(),
);

Widget _app(Locale locale, Widget child, {double textScale = 1}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  theme: AppTheme.build(Brightness.dark),
  builder: (context, widget) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: widget ?? const SizedBox.shrink(),
  ),
  home: child,
);

class _LocalizedProbe extends StatelessWidget {
  const _LocalizedProbe();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.skyToday),
            Text(l10n.yearEvents),
            SourceBadge(source: l10n.localCalculationSourceFull),
            SkyErrorView(l10n.skyLoadFailed, onRetry: () {}),
          ],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  Future<void> showWholeList(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('localized shared UI follows Arabic RTL and English LTR', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const Locale('ar'), const _LocalizedProbe()));
    expect(
      Directionality.of(tester.element(find.byType(_LocalizedProbe))),
      TextDirection.rtl,
    );
    expect(find.text('سماء اليوم'), findsWidgets);
    expect(find.text('أحداث السنة'), findsOneWidget);
    expect(find.textContaining('المصدر:'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'إعادة المحاولة'), findsOneWidget);

    await tester.pumpWidget(_app(const Locale('en'), const _LocalizedProbe()));
    expect(
      Directionality.of(tester.element(find.byType(_LocalizedProbe))),
      TextDirection.ltr,
    );
    expect(find.text("Today's sky"), findsWidgets);
    expect(find.text('Year events'), findsOneWidget);
    expect(find.textContaining('Source:'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
    expect(find.text('سماء اليوم'), findsNothing);
    expect(find.text('أحداث السنة'), findsNothing);
    expect(find.textContaining('المصدر:'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'إعادة المحاولة'), findsNothing);
  });

  testWidgets('English dashboard keeps no fixed Arabic UI labels', (
    tester,
  ) async {
    await showWholeList(tester);
    await tester.pumpWidget(
      _app(
        const Locale('en'),
        DashboardScreen(
          repository: _repository(),
          location: AstronomyLocation.cairo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.byType(DashboardScreen))),
      TextDirection.ltr,
    );
    expect(find.text("Today's sky"), findsWidgets);
    expect(find.text('Refresh'), findsOneWidget);
    expect(find.text('Visible bodies'), findsOneWidget);
    expect(find.text('سماء اليوم'), findsNothing);
    expect(find.text('رصد محلي'), findsNothing);
    expect(find.text('الأجرام الظاهرة'), findsNothing);
    expect(find.textContaining('المنطقة الزمنية'), findsNothing);
    expect(find.textContaining('أوقات اليوم'), findsNothing);
    expect(find.textContaining('المصدر:'), findsNothing);
    expect(find.text('تحديث'), findsNothing);
  });

  testWidgets('English year screen keeps no fixed Arabic UI labels', (
    tester,
  ) async {
    await showWholeList(tester);
    await tester.pumpWidget(
      _app(
        const Locale('en'),
        AstronomyYearScreen(
          repository: _repository(),
          scheduler: AstronomyNotificationScheduler(),
          location: AstronomyLocation.cairo,
          initialDate: DateTime(2027, 3, 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.byType(AstronomyYearScreen))),
      TextDirection.ltr,
    );
    expect(find.text('Year events'), findsOneWidget);
    expect(find.text('Year 2027'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Seasons'), findsOneWidget);
    expect(find.text('أحداث السنة'), findsNothing);
    expect(find.text('سنة 2027'), findsNothing);
    expect(find.text('الحدث القادم'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'الفصول'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'ذكّرني'), findsNothing);
    expect(find.textContaining('المصدر ('), findsNothing);
  });

  testWidgets('localized dashboard does not overflow at 320dp and 1.5x text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        const Locale('ar'),
        DashboardScreen(
          repository: _repository(),
          location: AstronomyLocation.cairo,
        ),
        textScale: 1.5,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('سماء اليوم'), findsWidgets);
  });
}
