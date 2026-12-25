import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('third-party notices and data source documentation', () {
    test('THIRD_PARTY_NOTICES.md documents all sources and usage terms', () {
      final notices = File('THIRD_PARTY_NOTICES.md').readAsStringSync();
      expect(notices, contains('QuranEnc.com'));
      expect(notices, contains('HadeethEnc.com'));
      expect(notices, contains('IslamHouse.com'));
      expect(notices, contains('https://quranenc.com'));
      expect(notices, contains('https://hadeethenc.com'));
      expect(notices, contains('https://islamhouse.com'));
      expect(notices, contains('english_saheeh'));
      expect(notices, contains('admin@islamhouse.com'));
      expect(notices, contains('https://quranenc.com/en/home#devs_api'));
      expect(notices, contains('https://hadeethenc.com/en/home#downloads'));
      expect(notices, contains('https://dev.islamiccontent.org'));
      expect(
        notices,
        contains(
          'https://github.com/IslamHouse-API/'
          'multilingual-quran-hadith-islamic-content-database-api-hub',
        ),
      );
      expect(notices, contains('Excel'));
      expect(notices, contains('CSV'));
      expect(notices, contains('XML'));

      // Mandatory policy conditions from the source usage policy.
      expect(notices, contains('عدم تعديل النص الأصلي'));
      expect(notices, contains('ذكر المصدر بوضوح'));
      expect(notices, contains('حفظ بيانات النسخة'));
      expect(notices, contains('تحديث النسخة'));
      expect(notices, contains('إرسال الملاحظات إلى المصدر'));
      expect(notices, contains('مجاني'));
      expect(notices, contains('لا يشمل الإذن تلاوات القرآن'));
      expect(notices, contains('إعلانات'));
      expect(notices, contains('مصدر النص فقط'));
      expect(notices, contains('لا يعني أن المصدر راجع Noor أو اعتمده'));
      expect(notices, contains('MIT'));
    });

    test('docs/DATA_SOURCES.md documents QuranEnc metadata and rules', () {
      final docs = File('docs/DATA_SOURCES.md').readAsStringSync();
      expect(docs, contains('QuranEnc.com'));
      expect(docs, contains('quranenc_english_saheeh.json'));
      expect(docs, contains('translation_key'));
      expect(docs, contains('version'));
      expect(docs, contains('translator_name'));
      expect(docs, contains('quran_translations'));
      expect(docs, contains('https://d.quranenc.com/data/audio/'));
      expect(docs, contains('/translations/updates?key='));
      expect(docs, contains('QuranEncTranslationCard'));
      expect(docs, contains('HadeethEnc.com'));
      expect(docs, contains('sourceId'));
      expect(docs, contains('IslamHouse.com'));
      expect(docs, contains('admin@islamhouse.com'));
      expect(docs, contains('THIRD_PARTY_NOTICES.md'));
      expect(docs, contains('https://quranenc.com/en/home#devs_api'));
      expect(docs, contains('https://hadeethenc.com/en/home#downloads'));
      expect(docs, contains('https://dev.islamiccontent.org'));
      expect(
        docs,
        contains(
          'https://github.com/IslamHouse-API/'
          'multilingual-quran-hadith-islamic-content-database-api-hub',
        ),
      );
    });
  });
}
