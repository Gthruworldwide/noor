import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/surah_names.dart';

void main() {
  test('catalog contains all 114 source-backed names and ayah counts', () {
    expect(kSurahCatalog, hasLength(114));
    expect(kSurahCatalog.fold<int>(0, (sum, s) => sum + s.ayahCount), 6236);
    expect(
      kSurahCatalogSource,
      'https://api.alquran.cloud/v1/quran/quran-uthmani',
    );
    expect(kSurahCatalogGeneratedAt, isNotEmpty);

    for (var n = 1; n <= 114; n++) {
      final name = surahNameAr(n);
      expect(name, isNotEmpty);
      expect(name, isNot('سورة $n'));
      expect(name, isNot(startsWith('سورة رقم')));
      expect(surahAyahCount(n), greaterThan(0));
    }
    expect(surahNameAr(1), kSurahCatalog.first.name);
    expect(surahNameAr(114), kSurahCatalog.last.name);
    expect(surahAyahCount(2), 286);
    expect(surahNameAr(0), 'اسم السورة غير متاح');
    expect(surahNameAr(115), 'اسم السورة غير متاح');
  });

  test(
    'generated asset records source and date without touching Quran text',
    () {
      final asset = File('assets/quran/surah_catalog.json');
      expect(asset.existsSync(), isTrue);
      final json = jsonDecode(asset.readAsStringSync()) as Map<String, dynamic>;
      expect(json['source'], kSurahCatalogSource);
      expect(json['edition'], 'quran-uthmani');
      expect(json['count'], 114);
      expect(json['totalAyahs'], 6236);
      expect(json['generatedAtUtc'], isNotEmpty);
      expect((json['surahs'] as List<dynamic>), hasLength(114));

      const raw = 'assets/quran/quran-uthmani.json';
      expect(File(raw).existsSync(), isTrue);
      final dartSource = File('lib/core/surah_names.dart').readAsStringSync();
      expect(dartSource.contains("return 'سورة \$n';"), isFalse);
    },
  );
}
