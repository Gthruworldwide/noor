import 'package:flutter_test/flutter_test.dart';

import 'package:noor/core/surah_names.dart';
import 'package:noor/services/compound_recitation_parser.dart';
import 'package:noor/services/reciter_catalog_service.dart';

ReciterCatalogEntry _reciter(String id, String name, [String style = 'مرتل']) =>
    ReciterCatalogEntry(
      id: id,
      nameAr: name,
      styleAr: style,
      baseUrl: 'https://example.test/$id/{SSS}.mp3',
      verseBaseUrl: 'https://example.test/$id/{SSSAAA}.mp3',
    );

void main() {
  final reciters = [
    _reciter('husary', 'محمود خليل الحصري'),
    _reciter('minshawi', 'محمد صديق المنشاوي', 'مجوّد'),
    _reciter('abdulbasit', 'عبد الباسط عبد الصمد'),
  ];

  group('parseCompoundRecitationQuery', () {
    test('parses «سورة … بصوت …» with filler words', () {
      final match = parseCompoundRecitationQuery(
        rawQuery: 'سورة الكهف بصوت الشيخ الحصري',
        surahs: kSurahCatalog,
        reciters: reciters,
      );
      expect(match, isNotNull);
      expect(match!.surahId, 18);
      expect(match.surahNameAr, kSurahCatalog[17].name);
      expect(match.reciterId, 'husary');
      expect(match.reciterNameAr, 'محمود خليل الحصري');
      expect(match.riwaya, 'مرتل');
    });

    test('matches without the word «سورة» and keeps the riwaya', () {
      final match = parseCompoundRecitationQuery(
        rawQuery: 'الكهف المنشاوي',
        surahs: kSurahCatalog,
        reciters: reciters,
      );
      expect(match?.surahId, 18);
      expect(match?.reciterId, 'minshawi');
      expect(match?.riwaya, 'مجوّد');
    });

    test('prefers the longest surah name', () {
      const surahs = [
        SurahMeta(
          number: 3,
          name: 'عمران',
          ayahCount: 200,
          revelationType: 'Medinan',
        ),
        SurahMeta(
          number: 99,
          name: 'آل عمران',
          ayahCount: 200,
          revelationType: 'Medinan',
        ),
      ];
      final match = parseCompoundRecitationQuery(
        rawQuery: 'آل عمران الحصري',
        surahs: surahs,
        reciters: reciters,
      );
      expect(match?.surahId, 99);
    });

    test('returns null without a surah or a matching reciter', () {
      expect(
        parseCompoundRecitationQuery(
          rawQuery: 'الكهف',
          surahs: kSurahCatalog,
          reciters: reciters,
        ),
        isNull,
      );
      expect(
        parseCompoundRecitationQuery(
          rawQuery: 'سورة الكهف بصوت قارئ غير معروف',
          surahs: kSurahCatalog,
          reciters: reciters,
        ),
        isNull,
      );
      expect(
        parseCompoundRecitationQuery(
          rawQuery: '   ',
          surahs: kSurahCatalog,
          reciters: reciters,
        ),
        isNull,
      );
    });

    test('normalizes diacritics and ta marbuta', () {
      final match = parseCompoundRecitationQuery(
        rawQuery: 'سُورَةُ الكَهْفِ بِصَوْتِ الحُصَرِيّ',
        surahs: kSurahCatalog,
        reciters: reciters,
      );
      expect(match?.surahId, 18);
      expect(match?.reciterId, 'husary');
    });

    test('parses surah + reciter regardless of word order', () {
      const sampleSurahs = [
        SurahMeta(
          number: 18,
          name: 'سورة الكهف',
          ayahCount: 110,
          revelationType: 'Meccan',
        ),
        SurahMeta(
          number: 12,
          name: 'سورة يوسف',
          ayahCount: 111,
          revelationType: 'Meccan',
        ),
        SurahMeta(
          number: 3,
          name: 'سورة آل عمران',
          ayahCount: 200,
          revelationType: 'Medinan',
        ),
      ];
      final sampleReciters = [
        _reciter('minshawi_murattal', 'محمد صديق المنشاوي', 'حفص عن عاصم'),
        _reciter('husary_murattal', 'محمود خليل الحصري', 'حفص عن عاصم'),
      ];

      final m1 = parseCompoundRecitationQuery(
        rawQuery: 'الكهف المنشاوي',
        surahs: sampleSurahs,
        reciters: sampleReciters,
      );
      expect(m1?.surahId, 18);
      expect(m1?.reciterId, 'minshawi_murattal');

      final m2 = parseCompoundRecitationQuery(
        rawQuery: 'سورة يوسف بصوت الشيخ الحصري',
        surahs: sampleSurahs,
        reciters: sampleReciters,
      );
      expect(m2?.surahId, 12);
      expect(m2?.reciterId, 'husary_murattal');

      // ترتيب معكوس: القارئ قبل السورة.
      final m3 = parseCompoundRecitationQuery(
        rawQuery: 'الحصري الكهف',
        surahs: sampleSurahs,
        reciters: sampleReciters,
      );
      expect(m3?.surahId, 18);
      expect(m3?.reciterId, 'husary_murattal');
    });

    test('returns null for single-entity queries', () {
      final single = parseCompoundRecitationQuery(
        rawQuery: 'سورة الكهف',
        surahs: kSurahCatalog,
        reciters: reciters,
      );
      expect(single, isNull);
    });
  });
}
