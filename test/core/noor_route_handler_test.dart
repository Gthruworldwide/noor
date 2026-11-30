import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/core/index/presentation/global_index_screen.dart';
import 'package:noor/core/index/domain/noor_route_handler.dart';
import 'package:noor/features/hadith/hadith_screen.dart';
import 'package:noor/features/quran/quran_screen.dart';
import 'package:noor/features/settings/about_screen.dart';
import 'package:noor/features/settings/settings_screen.dart';
import 'package:noor/features/settings/sources_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NoorRouteHandler.resolve', () {
    test('noor://quran:<surah> opens SurahReaderPage', () {
      final r = NoorRouteHandler.resolve('noor://quran:1');
      expect(r, isA<SurahReaderPage>());
      expect((r as SurahReaderPage).surahNumber, 1);
    });

    test('noor://quran:<surah>:<ayah> passes ayah', () {
      final r = NoorRouteHandler.resolve('noor://quran:2:255');
      expect(r, isA<SurahReaderPage>());
      final page = r as SurahReaderPage;
      expect(page.surahNumber, 2);
      expect(page.jumpToAyah, 255);
    });

    test('noor://quran opens QuranScreen', () {
      expect(NoorRouteHandler.resolve('noor://quran'), isA<QuranScreen>());
    });

    test('noor://hadith opens HadithScreen', () {
      expect(NoorRouteHandler.resolve('noor://hadith'), isA<HadithScreen>());
      expect(
        NoorRouteHandler.resolve('noor://hadith:bukhari'),
        isA<HadithScreen>(),
      );
    });

    test('noor://settings opens SettingsScreen', () {
      expect(
        NoorRouteHandler.resolve('noor://settings'),
        isA<SettingsScreen>(),
      );
    });

    test('noor://index opens GlobalIndexScreen', () {
      expect(
        NoorRouteHandler.resolve('noor://index'),
        isA<GlobalIndexScreen>(),
      );
    });

    test('noor://about opens AboutScreen', () {
      expect(NoorRouteHandler.resolve('noor://about'), isA<AboutScreen>());
    });

    test('noor://sources opens AppSourcesScreen', () {
      expect(
        NoorRouteHandler.resolve('noor://sources'),
        isA<AppSourcesScreen>(),
      );
    });

    test('normalizeTarget strips noor:// scheme', () {
      expect(NoorRouteHandler.normalizeTarget('noor://quran:1'), 'quran:1');
      expect(
        NoorRouteHandler.normalizeTarget('noor://hadith:bukhari'),
        'hadith:bukhari',
      );
    });

    test('unknown target returns null', () {
      expect(NoorRouteHandler.resolve('noor://nope'), isNull);
      expect(NoorRouteHandler.resolve(''), isNull);
    });
  });

  testWidgets('actual navigation from index via noor://index', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => NoorRouteHandler.open(context, 'noor://index'),
            child: const Text('open-index'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open-index'));
    await tester.pumpAndSettle();
    expect(find.byType(GlobalIndexScreen), findsOneWidget);
  });
}
