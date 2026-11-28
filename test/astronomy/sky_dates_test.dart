import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/presentation/design/sky_dates.dart';
import 'package:noor/astronomy/presentation/design/sky_numbers.dart';

void main() {
  setUp(() => SkyNumerals.arabicIndic.value = true);

  test('التحويل الهجري الجدولي معلوم وواضح التقريب', () {
    expect(
      SkyHijriDate.fromGregorian(DateTime(2022, 7, 30)).toString(),
      '1444-1-1',
    );
    expect(
      SkyHijriDate.fromGregorian(DateTime(2025, 6, 27)).toString(),
      '1447-1-1',
    );
    expect(
      SkyHijriDate.fromGregorian(DateTime(2026, 6, 17)).toString(),
      '1448-1-1',
    );
  });

  test('تسميات البطاقة تتبع إعداد الأرقام', () {
    final date = DateTime(2026, 11, 28);
    expect(SkyCivilDateLabels.gregorian(date), '٢٠٢٦/١١/٢٨');
    expect(SkyCivilDateLabels.hijriApproximate(date), contains('١٤٤٨'));

    SkyNumerals.arabicIndic.value = false;
    expect(SkyCivilDateLabels.gregorian(date), '2026/11/28');
    expect(SkyCivilDateLabels.hijriApproximate(date), contains('1448'));
  });
}
