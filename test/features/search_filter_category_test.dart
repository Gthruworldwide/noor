import 'package:flutter_test/flutter_test.dart';

import 'package:noor/features/search/search_filter_category.dart';

void main() {
  test('search filters keep their order and Arabic labels', () {
    expect(SearchFilterCategory.values, [
      SearchFilterCategory.all,
      SearchFilterCategory.ayahs,
      SearchFilterCategory.hadiths,
      SearchFilterCategory.reciters,
    ]);
    expect(SearchFilterCategory.all.label, 'الكل');
    expect(SearchFilterCategory.ayahs.label, 'الآيات');
    expect(SearchFilterCategory.hadiths.label, 'الأحاديث');
    expect(SearchFilterCategory.reciters.label, 'القراء');
  });
}
