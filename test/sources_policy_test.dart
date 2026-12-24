import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/features/settings/sources_screen.dart';

Map<String, dynamic> _quranEncMetadata() {
  final raw = File('assets/data/quran/quranenc_english_saheeh.meta.json')
      .readAsStringSync(encoding: utf8);
  return jsonDecode(raw) as Map<String, dynamic>;
}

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
    final metadata = _quranEncMetadata();
    final version = metadata['version'] as String;
    await tester.pumpWidget(_app(const AppSourcesScreen()));
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;

    await tester.scrollUntilVisible(
      find.text('QuranEnc.com'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('QuranEnc.com'), findsOneWidget);
    expect(find.textContaining('الإصدار $version'), findsOneWidget);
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
    expect(find.textContaining('رسالة الإذن الأصلية'), findsWidgets);
    expect(find.textContaining('QuranEnc'), findsWidgets);
    expect(find.textContaining('THIRD_PARTY_NOTICES.md'), findsOneWidget);
  });
}
