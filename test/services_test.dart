import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/core/arabic.dart';
import 'package:noor/services/prayer_service.dart';

void main() {
  group('ArabicText', () {
    test('normalize collapses whitespace and strips harakat', () {
      expect(
        ArabicText.normalize('  الصَّلَاةِ   الجامعة  '),
        'الصلاه الجامعه',
      );
    });

    test('normalizeWithMap keeps one index per compact character', () {
      final info = ArabicText.normalizeWithMap('كَتَبَ الوَلَدُ');
      expect(info.text, ArabicText.normalize('كَتَبَ الوَلَدُ'));
      expect(info.indices.length, info.text.length);
      expect(info.indices.first, 0);
    });

    test(
      'highlightSpans maps matches back to the original diacritized text',
      () {
        final original = 'فِي المَكْتَبَةِ كَتَبَ الوَلَدُ الدَّرسَ';
        final spans = ArabicText.highlightSpans(
          original,
          'المكتبة',
          const TextStyle(fontSize: 14),
          const TextStyle(fontSize: 20),
        );
        // النص الأصلي يجب أن يعود كاملًا دون فقد أي تشكيل.
        expect(spans.map((s) => s.text ?? '').join(), original);
        final highlighted = spans
            .where((s) => s.style?.fontSize == 20)
            .map((s) => s.text ?? '')
            .join();
        expect(highlighted.isNotEmpty, isTrue);
        expect(original.contains(highlighted), isTrue);
        expect(ArabicText.normalize(highlighted), 'المكتبه');
      },
    );
  });

  group('PrayerService', () {
    test('qibla bearing from Cairo points south-east toward Mecca', () {
      final bearing = PrayerService.qiblaBearing(30.0444, 31.2357);
      expect(bearing, greaterThan(130));
      expect(bearing, lessThan(145));
    });

    test('Hanafi Asr is later than Shafi Asr', () {
      const lat = 30.0444;
      const lng = 31.2357;
      final date = DateTime(2026, 11, 27);
      final service = PrayerService();
      final shafi = service
          .timesFor(lat, lng, date, madhab: Madhab.shafi)
          .asr
          .toLocal();
      final hanafi = service
          .timesFor(lat, lng, date, madhab: Madhab.hanafi)
          .asr
          .toLocal();
      expect(hanafi.isAfter(shafi), isTrue);
    });

    test('minute adjustment shifts the displayed prayer time', () {
      const lat = 30.0444;
      const lng = 31.2357;
      final date = DateTime(2026, 11, 27);
      final service = PrayerService();
      final base = service.timesFor(lat, lng, date).fajr.toLocal();
      final shifted = service
          .timesFor(lat, lng, date, offsets: {'fajr': 5})
          .fajr
          .toLocal();
      expect(shifted.difference(base), const Duration(minutes: 5));
    });

    test('next prayer rolls over to tomorrow Fajr after Isha', () {
      const lat = 30.0444;
      const lng = 31.2357;
      final date = DateTime(2026, 11, 27);
      final service = PrayerService();
      final today = service.timesFor(lat, lng, date);
      final tomorrow = service.timesFor(
        lat,
        lng,
        date.add(const Duration(days: 1)),
      );
      final lateNight = DateTime(2026, 11, 27, 23, 30);
      final next = service.nextPrayer(today, tomorrow, now: lateNight);
      expect(next, isNotNull);
      expect(next!.key, 'fajr');
      expect(next.time.isAfter(lateNight), isTrue);
      expect(next.time.day, 28);
    });
  });
}
