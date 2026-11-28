import 'package:test/test.dart';
import 'package:noor_sky/noor_sky.dart';

void main() {
  group('Coptic calendar', () {
    test('known Nayrouz date converts exactly', () {
      final date = copticFromGregorian(DateTime.utc(2025, 9, 11));
      expect(date.year, 1742);
      expect(date.month, 1);
      expect(date.day, 1);
      expect(date.seasonAr, 'آخت');
      expect(gregorianFromCoptic(date), DateTime.utc(2025, 9, 11));
    });

    test('round-trips four consecutive years including a leap year', () {
      for (final year in <int>[1741, 1742, 1743, 1744, 1745]) {
        final start = DateTime.utc(year + 282, 9, 11);
        final back = gregorianFromCoptic(copticFromGregorian(start));
        expect(back, start, reason: 'year $year');
      }
    });

    test('epagomenal days are labelled and leap years have six', () {
      expect(isCopticLeapYear(1744), isTrue);
      final sixth = CopticDate(year: 1744, month: 13, day: 6);
      expect(sixth.isEpagomenal, isTrue);
      expect(sixth.seasonAr, 'الأيام النسيئة');
      expect(sixth.epagomenalNameAr, 'ميلاد الشمس');
      expect(
        () => gregorianFromCoptic(
          const CopticDate(year: 1742, month: 13, day: 6),
        ),
        throwsArgumentError,
      );
    });

    test('Sothic progress stays in [0, 1)', () {
      expect(sothicCycleProgress(1460), 0);
      expect(sothicCycleProgress(1461), inInclusiveRange(0.0, 1.0));
    });
  });
}
