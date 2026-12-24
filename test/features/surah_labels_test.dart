import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/core/models.dart';
import 'package:noor/core/surah_names.dart';
import 'package:noor/core/surah_names_en.dart';
import 'package:noor/features/quran/quran_screen.dart';
import 'package:noor/l10n/app_localizations.dart';

Surah _surah({
  int number = 1,
  int ayahCount = 7,
  String revelationType = 'Meccan',
}) => Surah(
  number: number,
  name: surahNameAr(number),
  englishName: surahNameEnSimple(number),
  ayahCount: ayahCount,
  revelationType: revelationType,
);

void main() {
  test('Quran surah title follows the app locale', () {
    expect(surahDisplayTitle(1, isEnglish: false), surahNameAr(1));
    expect(surahDisplayTitle(1, isEnglish: false), contains('سُورَةُ'));
    expect(surahDisplayTitle(1, isEnglish: true), surahNameEnDisplay(1));
  });

  test('Arabic surah subtitle is ordered for RTL: 7 آيات · مكية', () {
    expect(surahSubtitleLabel(_surah(), isEnglish: false), '7 آيات · مكية');
    expect(
      surahSubtitleLabel(
        _surah(number: 2, ayahCount: 286, revelationType: 'Medinan'),
        isEnglish: false,
      ),
      '286 آية · مدنية',
    );
    expect(
      surahSubtitleLabel(_surah(number: 112, ayahCount: 4), isEnglish: false),
      '4 آيات · مكية',
    );
  });

  test('English surah subtitle uses English verse and revelation labels', () {
    expect(surahSubtitleLabel(_surah(), isEnglish: true), '7 verses · Meccan');
    expect(
      surahSubtitleLabel(
        _surah(number: 2, ayahCount: 286, revelationType: 'Medinan'),
        isEnglish: true,
      ),
      '286 verses · Medinan',
    );
    expect(
      surahSubtitleLabel(_surah(number: 108, ayahCount: 1), isEnglish: true),
      '1 verse · Meccan',
    );
  });

  testWidgets('QuranScreen renders Arabic surah name and RTL subtitle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const Scaffold(body: QuranScreen()),
        ),
      );
      for (var i = 0; i < 80; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
        if (find.textContaining('آيات').evaluate().isNotEmpty) break;
      }
    });

    expect(find.text(surahNameAr(1)), findsOneWidget);
    expect(find.text('7 آيات · مكية'), findsOneWidget);
    final subtitle = tester.widget<Text>(find.text('7 آيات · مكية'));
    expect(subtitle.textDirection, TextDirection.rtl);
    expect(subtitle.textAlign, TextAlign.right);
  });
}
