import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/features/settings/sources_screen.dart';

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

void main() {
  testWidgets('sources screen lists QuranEnc, HadeethEnc and IslamHouse', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const AppSourcesScreen()));
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;

    await tester.scrollUntilVisible(
      find.text('QuranEnc.com'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('QuranEnc.com'), findsOneWidget);
    expect(find.textContaining('الإصدار 1.1.2'), findsOneWidget);
    expect(find.textContaining('https://quranenc.com'), findsOneWidget);
    expect(find.textContaining('english_saheeh'), findsOneWidget);
    expect(
      find.textContaining('https://quranenc.com/en/home#devs_api'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('HadeethEnc.com'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('HadeethEnc.com'), findsOneWidget);
    expect(find.textContaining('https://hadeethenc.com'), findsOneWidget);
    expect(
      find.textContaining('https://hadeethenc.com/en/home#downloads'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('IslamHouse.com'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('IslamHouse.com'), findsOneWidget);
    expect(find.textContaining('https://islamhouse.com'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('https://dev.islamiccontent.org'),
      200,
      scrollable: scrollable,
    );
    expect(
      find.textContaining('https://dev.islamiccontent.org'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.textContaining('https://github.com/IslamHouse-API/'),
      200,
      scrollable: scrollable,
    );
    expect(
      find.textContaining('https://github.com/IslamHouse-API/'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('شروط استخدام المحتوى ونسبته'),
      200,
      scrollable: scrollable,
    );
    expect(find.textContaining('admin@islamhouse.com'), findsWidgets);
    expect(find.textContaining('QuranEnc'), findsWidgets);
    expect(find.textContaining('THIRD_PARTY_NOTICES.md'), findsOneWidget);
  });
}
