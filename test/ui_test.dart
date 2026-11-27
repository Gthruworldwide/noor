import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/core/theme.dart';
import 'package:noor/widgets/common.dart';

Widget _harness(Widget child) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.build(Brightness.light),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('Arabic locale renders RTL', (tester) async {
    await tester.pumpWidget(_harness(const LoadingView('جارٍ التحميل…')));
    final context = tester.element(find.byType(LoadingView));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(find.text('جارٍ التحميل…'), findsOneWidget);
  });

  testWidgets('ErrorView shows the failure and a 48dp retry button', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      _harness(
        ErrorView(failure: const NetworkFailure(), onRetry: () => retries++),
      ),
    );
    expect(find.text(const NetworkFailure().message), findsOneWidget);
    final retry = find.byType(FilledButton);
    expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
    await tester.tap(retry);
    expect(retries, 1);
  });

  testWidgets('EmptyView and SectionTitle render without overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        const Column(
          children: [
            SectionTitle('المواقيت'),
            EmptyView('لا توجد بيانات محفوظة بعد'),
          ],
        ),
      ),
    );
    expect(find.text('المواقيت'), findsOneWidget);
    expect(find.text('لا توجد بيانات محفوظة بعد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
