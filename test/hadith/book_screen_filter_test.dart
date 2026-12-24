/// اختبار فلترة الموسوعة الحديثية باستخدام المعرّف الرقمي للتصنيف،
/// وتحميل النصوص والأبواب باللغة المطابقة للغة التطبيق.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/hadith/models/hadith_collection_ref.dart';
import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/presentation/book_screen.dart';
import 'package:noor/hadith/presentation/hadith_card.dart';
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
  testWidgets(
    'Arabic BookScreen filters by numeric sectionId and shows the section hadiths',
    (tester) async {
      await _pumpBook(tester);

      expect(find.text('الموسوعة الحديثية'), findsOneWidget);
      expect(find.byType(FilterChip), findsWidgets);

      // اختيار تصنيف «العقيدة» (المعرّف الرقمي 3) يجب ألا يعيد قائمة فارغة.
      final creedChip = find.byKey(const ValueKey('hadith-section-3'));
      expect(creedChip, findsOneWidget);
      await tester.ensureVisible(creedChip);
      await tester.pump();
      await tester.tap(creedChip);
      await tester.pump();

      expect(find.text('3. العقيدة'), findsOneWidget);
      expect(find.byType(HadithCard), findsWidgets);
      expect(find.text('لا توجد أحاديث في هذا التصنيف'), findsNothing);
      expect(find.textContaining('1. القرآن'), findsNothing);
      expect(find.textContaining('4. الفقه'), findsNothing);

      // والتصنيف «الفقه وأصوله» (المعرّف الرقمي 4) يعمل بالطريقة نفسها.
      final fiqhChip = find.byKey(const ValueKey('hadith-section-4'));
      await tester.ensureVisible(fiqhChip);
      await tester.pump();
      await tester.tap(fiqhChip);
      await tester.pump();

      expect(find.text('4. الفقه وأصوله'), findsOneWidget);
      expect(find.byType(HadithCard), findsWidgets);
      expect(find.text('لا توجد أحاديث في هذا التصنيف'), findsNothing);
    },
  );

  testWidgets(
    'English BookScreen loads English chapter names and hadith texts',
    (tester) async {
      await _pumpBook(tester, locale: const Locale('en'));

      expect(find.text('HadeethEnc.com'), findsOneWidget);
      expect(find.text('The Creed'), findsOneWidget);
      expect(find.text('العقيدة'), findsNothing);

      final creedChip = find.byKey(const ValueKey('hadith-section-3'));
      await tester.ensureVisible(creedChip);
      await tester.pump();
      await tester.tap(creedChip);
      await tester.pump();

      expect(find.text('3. The Creed'), findsOneWidget);
      expect(find.byType(HadithCard), findsWidgets);
      expect(find.text('No hadiths in this section'), findsNothing);
    },
  );
}
