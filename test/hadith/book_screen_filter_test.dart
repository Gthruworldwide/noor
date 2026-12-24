/// اختبار فلترة الموسوعة الحديثية باستخدام المعرّف الرقمي للتصنيف،
/// وتحميل النصوص والأبواب باللغة المطابقة للغة التطبيق.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/hadith/models/hadith_chapter.dart';
import 'package:noor/hadith/models/hadith_collection_ref.dart';
import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/presentation/book_screen.dart';
import 'package:noor/hadith/presentation/hadith_card.dart';
import 'package:noor/hadith/services/hadith_service.dart';
import 'package:noor/l10n/app_localizations.dart';

const _hadeethEncRef = HadithCollectionRef(
  id: 'hadeethenc',
  sourceId: 'hadeethenc',
  titleAr: 'الموسوعة الحديثية',
  titleEn: 'HadeethEnc.com',
  hadithCount: 3582,
  chapterCount: 8,
  languages: {HadithLanguage.arabic, HadithLanguage.english},
  arAsset: 'assets/data/hadith/ar/hadeethenc.json',
  enAsset: 'assets/data/hadith/en/hadeethenc.json',
);

/// التصنيفات الرقمية في أرشيف HadeethEnc العربي.
const _arabicSections = <(int, String)>[
  (1, 'القرآن الكريم وعلومه'),
  (2, 'الحديث وعلومه'),
  (3, 'العقيدة'),
  (4, 'الفقه وأصوله'),
  (5, 'الفضائل والآداب'),
  (6, 'الدعوة والحسبة'),
  (7, 'السيرة والتاريخ'),
  (8, 'غير مصنّف'),
];

/// التصنيفات الرقمية في أرشيف HadeethEnc الإنجليزي.
const _englishSections = <(int, String)>[
  (1, "The Noble Qur'an and Qur'anic Sciences"),
  (2, 'The Hadith and Hadith Sciences'),
  (3, 'The Creed'),
  (4, 'Jurisprudence and Juristic Principles'),
  (5, 'Virtues and Manners'),
  (6, 'Da‘wah and Hisbah'),
  (7, 'Seerah and History'),
];

Future<void> _pumpBook(
  WidgetTester tester, {
  Locale locale = const Locale('ar'),
}) async {
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // التحميل يقرأ أرشيف HadeethEnc الحقيقي من الأصول، لذلك نحتاج زمنًا حقيقيًا.
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: const BookScreen(book: _hadeethEncRef),
      ),
    );
    for (var i = 0; i < 150; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      if (find.byType(FilterChip).evaluate().isNotEmpty) break;
    }
  });
}

void main() {
  test('filterBySection matches numeric chapter id and null keeps all', () {
    final service = HadithService();
    const chapters = [
      HadithChapter(number: 1, title: 'القرآن الكريم وعلومه', hadiths: []),
      HadithChapter(number: 3, title: 'العقيدة', hadiths: []),
      HadithChapter(number: 4, title: 'الفقه وأصوله', hadiths: []),
    ];

    expect(service.filterBySection(chapters, sectionId: null), chapters);
    final creed = service.filterBySection(chapters, sectionId: 3);
    expect(creed, hasLength(1));
    expect(creed.single.number, 3);
    expect(creed.single.title, 'العقيدة');
    expect(service.filterBySection(chapters, sectionId: 99), isEmpty);
  });

  testWidgets(
    'Arabic BookScreen filters every numeric section and shows Arabic hadiths',
    (tester) async {
      await _pumpBook(tester);

      expect(find.text('الموسوعة الحديثية'), findsOneWidget);
      expect(find.byType(FilterChip), findsWidgets);

      for (final (id, title) in _arabicSections) {
        final chip = find.byKey(ValueKey('hadith-section-$id'));
        expect(chip, findsOneWidget, reason: 'chip $id');
        await tester.ensureVisible(chip);
        await tester.pump();
        await tester.tap(chip);
        await tester.pump();

        // عنوان الباب المختار يظهر، وأحاديثه تُعرض بالعربية، ولا قائمة فارغة.
        expect(find.text('$id. $title'), findsOneWidget, reason: 'heading $id');
        expect(find.byType(HadithCard), findsWidgets, reason: 'cards $id');
        expect(
          find.text('لا توجد أحاديث في هذا التصنيف'),
          findsNothing,
          reason: 'empty $id',
        );
        for (final (otherId, otherTitle) in _arabicSections) {
          if (otherId == id) continue;
          expect(
            find.text('$otherId. $otherTitle'),
            findsNothing,
            reason: 'section $id must not show $otherId',
          );
        }
        final firstCard = tester.widget<HadithCard>(
          find.byType(HadithCard).first,
        );
        expect(firstCard.hadith.language, HadithLanguage.arabic);
        expect(
          RegExp(r'[\u0600-\u06FF]').hasMatch(firstCard.hadith.text),
          isTrue,
          reason: 'Arabic hadith text in section $id',
        );
      }

      // العودة إلى «الكل» تعرض كل الأبواب من جديد.
      final allChip = find.byKey(const ValueKey('hadith-section-all'));
      await tester.ensureVisible(allChip);
      await tester.pump();
      await tester.tap(allChip);
      await tester.pump();
      expect(find.text('1. القرآن الكريم وعلومه'), findsOneWidget);
    },
  );

  testWidgets(
    'English BookScreen loads English chapter names and hadith texts for every section',
    (tester) async {
      await _pumpBook(tester, locale: const Locale('en'));

      expect(find.text('HadeethEnc.com'), findsOneWidget);
      expect(find.text('العقيدة'), findsNothing);

      for (final (id, title) in _englishSections) {
        final chip = find.byKey(ValueKey('hadith-section-$id'));
        expect(chip, findsOneWidget, reason: 'chip $id');
        await tester.ensureVisible(chip);
        await tester.pump();
        await tester.tap(chip);
        await tester.pump();

        expect(find.text('$id. $title'), findsOneWidget, reason: 'heading $id');
        expect(find.byType(HadithCard), findsWidgets, reason: 'cards $id');
        expect(
          find.text('No hadiths in this section'),
          findsNothing,
          reason: 'empty $id',
        );
        final firstCard = tester.widget<HadithCard>(
          find.byType(HadithCard).first,
        );
        expect(firstCard.hadith.language, HadithLanguage.english);
        expect(
          RegExp(r'[A-Za-z]').hasMatch(firstCard.hadith.text),
          isTrue,
          reason: 'English hadith text in section $id',
        );
      }

      expect(find.text('العقيدة'), findsNothing);
    },
  );
}
