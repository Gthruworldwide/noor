import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/core/models.dart';
import 'package:noor/features/search/search_screen.dart';
import 'package:noor/services/search_service.dart';

/// خدمة بحث ثابتة: لا قاعدة بيانات ولا شبكة.
class _FakeSearchService extends SearchService {
  @override
  Future<SearchResults> search(String query) async => const SearchResults(
    ayahs: [
      SearchHit(
        kind: SearchKind.ayah,
        title: 'الفاتحة',
        snippet: 'اهدنا الصراط المستقيم',
        reference: 'الآية 6',
        surahNumber: 1,
        ayahNumber: 6,
      ),
      SearchHit(
        kind: SearchKind.ayah,
        title: 'الفاتحة',
        snippet: 'صراط الذين أنعمت عليهم',
        reference: 'الآية 7',
        surahNumber: 1,
        ayahNumber: 7,
      ),
    ],
    surahs: [
      SearchHit(
        kind: SearchKind.surah,
        title: 'الفاتحة',
        snippet: 'عدد آياتها 7',
        reference: 'سورة',
        surahNumber: 1,
      ),
    ],
    hadiths: [
      SearchHit(
        kind: SearchKind.hadith,
        title: 'الموسوعة الحديثية',
        snippet: 'حديث تجريبي',
        reference: 'حديث 1',
        bookKey: 'hadeethenc',
        hadithNumber: 1,
      ),
    ],
    reciters: [
      SearchHit(
        kind: SearchKind.reciter,
        title: 'محمود خليل الحصري',
        snippet: 'مرتل',
        reference: 'قارئ',
        bookKey: 'husary',
      ),
    ],
  );
}

void main() {
  testWidgets('SearchScreen filter chips switch visible result sections', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: SearchScreen(
            initialQuery: 'الفاتحة',
            searchService: _FakeSearchService(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // الشرائح الأربع مع عدّاداتها (3 قرآن = سورة + آيتان).
    expect(find.widgetWithText(FilterChip, 'الكل (5)'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'الآيات (3)'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'الأحاديث (1)'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'القراء (1)'), findsOneWidget);

    // النقر على شريحة القراء يخفي قسم الآيات ويُبقي شريحته وحدها.
    await tester.tap(find.widgetWithText(FilterChip, 'القراء (1)'));
    await tester.pumpAndSettle();

    expect(find.textContaining('الآيات ('), findsOneWidget);
    expect(find.textContaining('القراء (1)'), findsNWidgets(2));
    expect(find.textContaining('الأحاديث ('), findsOneWidget);
  });
}
