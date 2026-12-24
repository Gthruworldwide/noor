import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/core/prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPrefs.clearRecentSearches();
  });

  test('keeps the newest 5 unique queries', () async {
    for (final query in [
      'الفاتحة',
      'الكهف',
      'يس',
      'الرحمن',
      'الملك',
      'الواقعة',
    ]) {
      await AppPrefs.addRecentSearch(query);
    }
    final recent = await AppPrefs.recentSearches();
    expect(recent, ['الواقعة', 'الملك', 'الرحمن', 'يس', 'الكهف']);
    expect(recent, hasLength(5));
  });

  test('moves a repeated query to the front without duplicates', () async {
    await AppPrefs.addRecentSearch('الفاتحة');
    await AppPrefs.addRecentSearch('الكهف');
    await AppPrefs.addRecentSearch('الفاتحة');
    expect(await AppPrefs.recentSearches(), ['الفاتحة', 'الكهف']);
  });

  test('ignores short queries and clears on demand', () async {
    await AppPrefs.addRecentSearch('ا');
    expect(await AppPrefs.recentSearches(), isEmpty);

    await AppPrefs.addRecentSearch('  يس  ');
    expect(await AppPrefs.recentSearches(), ['يس']);

    await AppPrefs.clearRecentSearches();
    expect(await AppPrefs.recentSearches(), isEmpty);
  });
}
