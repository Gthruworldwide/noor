import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/widgets/common.dart';

Widget _harness(AppFailure failure) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: ErrorView(failure: failure, onRetry: () {}),
    ),
  );
}

void main() {
  testWidgets('offline failure shows the Wi-Fi icon', (tester) async {
    await tester.pumpWidget(_harness(const NetworkFailure()));
    expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
    expect(find.text(const NetworkFailure().message), findsOneWidget);
    expect(find.text('المصدر لا يستجيب الآن'), findsNothing);
  });

  testWidgets('unresponsive source never shows the offline icon', (
    tester,
  ) async {
    for (final failure in <AppFailure>[
      const SourceUnavailableFailure(),
      const ServerFailure(503),
      const TimeoutFailure(),
      const ParseFailure(),
    ]) {
      await tester.pumpWidget(_harness(failure));
      await tester.pump();
      expect(find.byIcon(Icons.wifi_off_rounded), findsNothing);
      expect(find.text('المصدر لا يستجيب الآن'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
    }
  });
}
