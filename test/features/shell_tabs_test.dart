import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/widgets/persistent_mini_player.dart';
import 'package:noor/features/shell.dart';

void main() {
  test('surahOfMediaItem parses recitation, hifz and radio ids', () {
    expect(
      surahOfMediaItem(const MediaItem(id: 'husary_18', title: 'الكهف')),
      18,
    );
    expect(
      surahOfMediaItem(const MediaItem(id: 'hifz_2_255_0', title: 'حفظ')),
      2,
    );
    expect(
      surahOfMediaItem(const MediaItem(id: 'radio_cairo', title: 'إذاعة')),
      isNull,
    );
    expect(surahOfMediaItem(null), isNull);
  });

  testWidgets('the five bottom tabs switch the selected index', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AppShell(
          onToggleTheme: () async {},
          isDark: false,
          locale: const Locale('ar'),
          onSetLocale: (_) async {},
          tabsForTesting: const [
            Text('home-tab'),
            Text('quran-tab'),
            Text('hadith-tab'),
            Text('audio-tab'),
            Text('prayer-tab'),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(NavigationDestination), findsNWidgets(5));
    NavigationBar bar() =>
        tester.widget<NavigationBar>(find.byType(NavigationBar));
    IndexedStack stack() =>
        tester.widget<IndexedStack>(find.byType(IndexedStack));

    expect(bar().selectedIndex, 0);
    expect(stack().index, 0);
    expect(find.text('home-tab'), findsOneWidget);

    for (final (index, label) in [
      (1, 'القرآن'),
      (2, 'الحديث والأذكار'),
      (3, 'الصوتيات'),
      (4, 'المواقيت والكون'),
    ]) {
      await tester.tap(find.text(label));
      await tester.pump();
      expect(bar().selectedIndex, index, reason: label);
      expect(stack().index, index, reason: label);
    }

    // العودة إلى الرئيسية.
    await tester.tap(find.text('الرئيسية'));
    await tester.pump();
    expect(bar().selectedIndex, 0);
    expect(stack().index, 0);
  });

  testWidgets('navigation switches at the documented responsive widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> pumpAt(double width) async {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: AppShell(
            onToggleTheme: () async {},
            isDark: false,
            locale: const Locale('ar'),
            onSetLocale: (_) async {},
            tabsForTesting: const [
              Text('home-tab'),
              Text('quran-tab'),
              Text('hadith-tab'),
              Text('audio-tab'),
              Text('prayer-tab'),
            ],
          ),
        ),
      );
      await tester.pump();
    }

    await pumpAt(799);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await pumpAt(800);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isFalse,
    );

    await pumpAt(1149);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isFalse,
    );

    await pumpAt(1150);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isTrue,
    );
  });

  testWidgets('the mini player is hidden only on the audio tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AppShell(
          onToggleTheme: () async {},
          isDark: false,
          locale: const Locale('ar'),
          onSetLocale: (_) async {},
          tabsForTesting: const [
            Text('home-tab'),
            Text('quran-tab'),
            Text('hadith-tab'),
            Text('audio-tab'),
            Text('prayer-tab'),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(PersistentMiniPlayer), findsOneWidget);

    await tester.tap(find.text('الصوتيات'));
    await tester.pump();
    expect(find.byType(PersistentMiniPlayer), findsNothing);

    await tester.tap(find.text('الرئيسية'));
    await tester.pump();
    expect(find.byType(PersistentMiniPlayer), findsOneWidget);
  });
}
