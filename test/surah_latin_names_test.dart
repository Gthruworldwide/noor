import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/latin_proper_names.dart';
import 'package:noor/core/models.dart';
import 'package:noor/core/proper_names.dart';
import 'package:noor/core/surah_names_latin.dart';

void main() {
  test('all 114 Latin surah names are source names, not meanings', () {
    expect(kSurahLatinNames, hasLength(114));
    expect(kSurahLatinCount, 114);
    expect(kSurahNamesSource, 'https://api.quran.com/api/v4/chapters');
    expect(kSurahNamesField, 'name_simple');
    expect(kSurahNamesGeneratedAt, isNotEmpty);

    for (var n = 1; n <= 114; n++) {
      final name = surahNameEn(n);
      expect(name, isNotEmpty, reason: 'surah $n has no Latin name');
      expect(name, isNot(contains('The ')), reason: 'surah $n: $name');
      expect(name, isNot(startsWith('The ')), reason: 'surah $n: $name');
    }
    expect(surahNameEn(0), isEmpty);
    expect(surahNameEn(115), isEmpty);

    expect(surahNameEn(1), 'Al-Fatihah');
    expect(surahNameEn(2), 'Al-Baqarah');
    expect(surahNameEn(3), "Ali 'Imran"); // source spelling, not hand-edited
    expect(kSurahLatinNames.any((n) => n == 'The Cow'), isFalse);
  });

  test('generated JSON asset matches the compiled Latin catalog', () {
    final asset = File(kSurahNamesAsset);
    expect(asset.existsSync(), isTrue);
    final json = jsonDecode(asset.readAsStringSync()) as Map<String, dynamic>;
    expect(json['source'], kSurahNamesSource);
    expect(json['field'], kSurahNamesField);
    expect(json['generatedAtUtc'], kSurahNamesGeneratedAt);
    expect(json['count'], 114);
    expect(json['totalAyahs'], 6236);
    final rows = json['surahs'] as List<dynamic>;
    expect(rows, hasLength(114));
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i] as Map<String, dynamic>;
      expect(row['number'], i + 1);
      expect(row['englishName'], kSurahLatinNames[i]);
      expect((row['name'] as String).isNotEmpty, isTrue);
      expect(row['ayahCount'], greaterThan(0));
      expect(row['source'], kSurahNamesSource);
      expect(row['generatedAtUtc'], kSurahNamesGeneratedAt);
    }
    expect(rows[1]['englishName'], 'Al-Baqarah');
  });

  test('Surah parsing never reads the source meaning field', () {
    final surah = Surah.fromJson({
      'number': 2,
      'name': 'سُورَةُ ٱلْبَقَرَةِ',
      'englishName': 'Al-Baqara',
      'englishNameTranslation': 'The Cow',
      'numberOfAyahs': 286,
      'revelationType': 'Medinan',
    });
    expect(surah.englishName, 'Al-Baqarah');
    expect(surah.englishName, isNot('Al-Baqara'));
    expect(surah.englishName, isNot('The Cow'));

    final restored = Surah.fromMap(surah.toMap());
    expect(restored.englishName, 'Al-Baqarah');
  });

  test('proper-name lists are source-backed and contain no meanings', () {
    expect(kReciterLatinNames, isNotEmpty);
    expect(kHadithLatinNames, isNotEmpty);
    expect(
      kReciterLatinNames.any((n) => n.toLowerCase() == 'the reciter'),
      isFalse,
    );
    expect(kHadithLatinNames.any((n) => n == 'The Cow'), isFalse);
    expect(kHadithLatinNames.contains('Sahih al Bukhari'), isTrue);
    expect(hadithLatinName('Sahih al Bukhari'), 'Sahih al Bukhari');
    expect(hadithLatinName('sahih al bukhari'), 'Sahih al Bukhari');

    final attached = latinProperNames();
    expect(attached, contains('Al-Baqarah'));
    expect(attached, contains('Sahih al Bukhari'));
    expect(attached.any((n) => n == 'The Cow'), isFalse);
    expect(kSurahLatinNames.every(attached.contains), isTrue);
  });
}
