import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/core/navigation/noor_link_bus.dart';
import 'package:noor/features/shell.dart';
import 'package:noor/widgets/persistent_mini_player.dart';

void main() {
  final bus = NoorLinkBus();

  setUp(bus.reset);

  test('switchTab stores a SwitchTabIntent targeting the requested tab', () {
    bus.switchTab(2);
    final intent = bus.pending;
    expect(intent, isA<SwitchTabIntent>());
    expect((intent as SwitchTabIntent).index, 2);
    expect(intent.targetTab, AppTab.hadith);
  });

  test('switchTab clamps out-of-range indices', () {
    bus.switchTab(99);
    final intent = bus.pending as SwitchTabIntent;
    expect(intent.targetTab, AppTab.home);
  });

  test('openQuranAyah stores an OpenQuranAyahIntent', () {
    bus.openQuranAyah(18, ayahNumber: 255);
    final intent = bus.pending as OpenQuranAyahIntent;
    expect(intent.surahId, 18);
    expect(intent.ayahNumber, 255);
    expect(intent.targetTab, AppTab.quran);
  });

  test('openHadith stores an OpenHadithIntent', () {
    bus.openHadith('bukhari1');
    final intent = bus.pending as OpenHadithIntent;
    expect(intent.hadithId, 'bukhari1');
    expect(intent.targetTab, AppTab.hadith);
  });

  test('openAthkarCategory stores an OpenAthkarCategoryIntent', () {
    bus.openAthkarCategory('morning_evening');
    final intent = bus.pending as OpenAthkarCategoryIntent;
    expect(intent.categoryId, 'morning_evening');
    expect(intent.targetTab, AppTab.hadith);
  });

  test('playSurahAudio stores a PlaySurahAudioIntent', () {
    bus.playSurahAudio(18, reciterId: 'husary');
    final intent = bus.pending as PlaySurahAudioIntent;
    expect(intent.surahId, 18);
    expect(intent.reciterId, 'husary');
    expect(intent.targetTab, AppTab.audio);
  });

  test('openPrayerAndAstro stores an OpenPrayerAstronomyIntent', () {
    bus.openPrayerAndAstro(subTabIndex: 1);
    final intent = bus.pending as OpenPrayerAstronomyIntent;
    expect(intent.subTabIndex, 1);
    expect(intent.targetTab, AppTab.prayerUniverse);
  });

  test('consume<T> returns and clears the pending intent', () {
    bus.openQuranAyah(1);
    final consumed = bus.consume<OpenQuranAyahIntent>();
    expect(consumed, isNotNull);
    expect(bus.pending, isNull);
  });

  test('consume of a different type keeps the pending intent', () {
    bus.openHadith('bukhari1');
    expect(bus.consume<OpenQuranAyahIntent>(), isNull);
    expect(bus.pending, isA<OpenHadithIntent>());
  });

  group('integrated shell and bus links', () {
    setUp(() {
      NoorLinkBus.instance.reset();
    });

    Future<void> pumpShell(WidgetTester tester, {required Size size}) async {
      tester.view.physicalSize = size;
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
    }

    testWidgets('phone size (390x844): NavigationBar with five tabs and the mini player above it', (
      tester,
    ) async {
      await pumpShell(tester, size: const Size(390, 844));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(find.byType(PersistentMiniPlayer), findsOneWidget);
      final navRect = tester.getRect(find.byType(NavigationBar));
      final miniRect = tester.getRect(find.byType(PersistentMiniPlayer));
      expect(miniRect.bottom, lessThanOrEqualTo(navRect.top));
    });

    testWidgets('desktop size (1366x768): NavigationRail with five tabs', (tester) async {
      await pumpShell(tester, size: const Size(1366, 768));
      expect(find.byType(NavigationRail), findsOneWidget);
      for (final label in const [
        'الرئيسية',
        'القرآن',
        'الحديث والأذكار',
        'الصوتيات',
        'المواقيت والكون',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.byType(PersistentMiniPlayer), findsOneWidget);
    });

    testWidgets('bus links switch to the target tab', (tester) async {
      await pumpShell(tester, size: const Size(390, 844));

      NoorLinkBus.instance.openHadith('3377');
      await tester.pump();
      expect(find.text('hadith-tab'), findsOneWidget);

      NoorLinkBus.instance.openQuranAyah(1);
      await tester.pump();
      expect(find.text('quran-tab'), findsOneWidget);

      NoorLinkBus.instance.openAthkarCategory('morning');
      await tester.pump();
      expect(find.text('hadith-tab'), findsOneWidget);

      NoorLinkBus.instance.playSurahAudio(18);
      await tester.pump();
      expect(find.text('audio-tab'), findsOneWidget);

      NoorLinkBus.instance.openPrayerAndAstro();
      await tester.pump();
      expect(find.text('prayer-tab'), findsOneWidget);

      NoorLinkBus.instance.switchTab(1);
      await tester.pump();
      expect(find.text('quran-tab'), findsOneWidget);
    });
  });
}
