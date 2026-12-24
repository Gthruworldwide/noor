import 'package:flutter_test/flutter_test.dart';

import 'package:noor/services/reciter_catalog_service.dart';
import 'package:noor/services/search_service.dart';

ReciterCatalogEntry _entry(String id, String nameAr, String styleAr) =>
    ReciterCatalogEntry(
      id: id,
      nameAr: nameAr,
      styleAr: styleAr,
      baseUrl: 'https://example.test/$id/{SSS}.mp3',
      verseBaseUrl: 'https://example.test/$id/{SSSAAA}.mp3',
    );

void main() {
  final catalog = [
    _entry('husary', 'محمود خليل الحصري', 'مرتل'),
    _entry('minshawi', 'محمد صديق المنشاوي', 'مجوّد'),
    _entry('abdulbasit', 'عبد الباسط عبد الصمد', 'مرتل'),
  ];

  group('searchReciters', () {
    test('matches the Arabic name after normalization', () {
      final hits = searchReciters('الحصري', catalog);
      expect(hits.map((h) => h.reciterId), ['husary']);
      // القيمة المعروضة أصلية بلا تطبيع.
      expect(hits.single.nameAr, 'محمود خليل الحصري');
    });

    test('ignores diacritics in both the query and the name', () {
      final hits = searchReciters('المنشاوي', catalog);
      expect(hits.map((h) => h.reciterId), ['minshawi']);
      expect(searchReciters('مُحَمَّد صِدِّيق', catalog), isNotEmpty);
    });

    test('matches the riwaya/style field', () {
      final hits = searchReciters('مجود', catalog);
      expect(hits.map((h) => h.reciterId), ['minshawi']);
      expect(hits.single.riwaya, 'مجوّد');
    });

    test('returns every matching reciter without duplicates', () {
      final hits = searchReciters('مرتل', catalog);
      expect(hits.map((h) => h.reciterId), ['husary', 'abdulbasit']);
      expect(hits, hasLength(2));
    });

    test('empty query and no match return an empty list', () {
      expect(searchReciters('   ', catalog), isEmpty);
      expect(searchReciters('غير موجود', catalog), isEmpty);
    });

    test('nameEn is empty because the catalog does not provide it', () {
      final hits = searchReciters('الحصري', catalog);
      expect(hits.single.nameEn, '');
    });
  });
}
