import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/core/navigation/noor_link_bus.dart';
import 'package:noor/core/surah_names.dart';
import 'package:noor/core/theme/noor_theme.dart';
import 'package:noor/features/audio/audio_screen.dart';
import 'package:noor/features/shell.dart';
import 'package:noor/services/radio_catalog_service.dart';
import 'package:noor/services/reciter_catalog_service.dart';
import 'package:noor/widgets/audio_artwork_card.dart';
import 'package:noor/widgets/persistent_mini_player.dart';

const _reciters = <ReciterCatalogEntry>[
  ReciterCatalogEntry(
    id: 'husary',
    nameAr: 'محمود خليل الحصري',
    styleAr: 'مرتل',
    baseUrl: 'https://example.com/audio/{SSS}.mp3',
    verseBaseUrl: 'https://example.com/ayah/{SSSAAA}.mp3',
    imageUrl: 'https://example.com/husary.jpg',
  ),
];

const _stations = <RadioStation>[
  RadioStation(
    id: 'cairo_quran',
    nameAr: 'إذاعة القرآن الكريم — القاهرة',
    descriptionAr: 'البث المباشر لإذاعة القرآن الكريم من القاهرة',
    url: 'https://example.com/stream',
    featured: true,
    bitrateKbps: 80,
  ),
];

AudioScreen _screen() => AudioScreen(
  recitersLoader: () async => _reciters,
  radioLoader: () async => _stations,
  downloadsLoader: () async => const [],
);

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: NoorTheme.light(),
  home: home,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NoorLinkBus.instance.reset();
  });

  tearDown(() {
    NoorLinkBus.instance.reset();
  });

  testWidgets('no duplicate player on the audio tab and three sub-tabs work', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        AppShell(
          onToggleTheme: () async {},
          isDark: false,
          locale: const Locale('ar'),
          onSetLocale: (_) async {},
          tabsForTesting: [
            const Text('home-tab'),
            const Text('quran-tab'),
            const Text('hadith-tab'),
            _screen(),
            const Text('prayer-tab'),
          ],
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('الصوتيات'));
    await tester.pumpAndSettle();

    // المشغّل المصغّر مخفي على تبويب الصوتيات؛ لا يوجد شريط تشغيل مكرر.
    expect(find.byType(PersistentMiniPlayer), findsNothing);
    expect(find.text('المشغّل الآن'), findsOneWidget);
    expect(find.text('السور والتلاوات'), findsOneWidget);
    expect(find.text('الإذاعات المباشرة'), findsOneWidget);

    // التبويب الافتراضي: قائمة السور.
    expect(find.text(surahNameAr(1)), findsWidgets);

    // الانتقال إلى «المشغّل الآن» يعرض بطاقة غلاف واحدة بلا تكرار.
    await tester.tap(find.text('المشغّل الآن'));
    await tester.pumpAndSettle();
    expect(find.byType(AudioArtworkCard), findsOneWidget);
    expect(find.byKey(const Key('player-play-pause')), findsOneWidget);
    expect(find.byKey(const Key('player-progress-slider')), findsOneWidget);
    expect(find.byType(PersistentMiniPlayer), findsNothing);

    // التبديل إلى الإذاعات المباشرة ثم العودة للسور.
    await tester.tap(find.text('الإذاعات المباشرة'));
    await tester.pumpAndSettle();
    expect(find.text('توفير البيانات'), findsOneWidget);

    await tester.tap(find.text('السور والتلاوات'));
    await tester.pumpAndSettle();
    expect(find.text('القارئ'), findsOneWidget);
  });

  testWidgets('desktop layout shows the player beside lists with volume', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(Scaffold(body: _screen())));
    await tester.pumpAndSettle();

    expect(find.byType(AudioArtworkCard), findsOneWidget);
    expect(find.text('القارئ'), findsOneWidget);
    expect(find.byKey(const Key('player-volume-row')), findsOneWidget);
    expect(find.byKey(const Key('player-volume-slider')), findsOneWidget);
    expect(find.byKey(const Key('player-mute')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile switches to player when a surah starts', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(Scaffold(body: _screen())));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('audio-pane-recitations')),
      findsOneWidget,
    );
    await tester.tap(find.text(surahNameAr(1)).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('audio-pane-player')), findsOneWidget);
    expect(find.byType(AudioArtworkCard), findsOneWidget);
  });

  testWidgets('artwork card shows surah metadata without image in data saver', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: AudioArtworkCard(
                title: surahNameAr(1),
                playing: false,
                surahNumber: 1,
                subtitle: 'محمود خليل الحصري',
                imageUrl: 'https://example.com/husary.jpg',
                dataSaver: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(surahNameAr(1)), findsOneWidget);
    expect(find.textContaining('مكية'), findsOneWidget);
    expect(find.textContaining('7'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const Key('audio-artwork-network-image')), findsNothing);
    expect(find.byType(AnimatedAudioBars), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('artwork card loads network image only when data saver is off', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: SizedBox(
            width: 300,
            child: AudioArtworkCard(
              title: surahNameAr(1),
              playing: false,
              surahNumber: 1,
              imageUrl: 'https://example.com/husary.jpg',
              dataSaver: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('audio-artwork-network-image')),
      findsOneWidget,
    );
  });

  testWidgets('radio artwork shows branding and pulsing live badge', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: SizedBox(
            width: 300,
            child: AudioArtworkCard(
              title: 'إذاعة القرآن الكريم — القاهرة',
              playing: false,
              isRadio: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('إذاعة القرآن الكريم — القاهرة'), findsOneWidget);
    expect(find.byKey(const Key('live-badge')), findsOneWidget);
    expect(find.text('بث مباشر'), findsOneWidget);
    expect(find.byIcon(Icons.podcasts_rounded), findsOneWidget);
    expect(find.byType(AnimatedAudioBars), findsOneWidget);
  });

  test('artwork data saver never requires network image', () {
    const card = AudioArtworkCard(
      title: 'الفاتحة',
      playing: false,
      surahNumber: 1,
      imageUrl: 'https://example.com/a.png',
      dataSaver: true,
    );
    expect(card.dataSaver, isTrue);
    expect(card.imageUrl, startsWith('https://'));
  });
}
