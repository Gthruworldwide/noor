/// تسميات التقويم المدنية المستخدمة في بطاقة سماء الميلاد.
/// التحويل القبطي من المحرك المُثبَّت، والتحويل الهجري هنا تقويمي حسابي تقريبي
/// وفق السنة المدنية الجدولية؛ ليس موافقةً للرؤية ولا بديلًا عن التقويم الرسمي.
library;

import '../../../features/astronomy/engine/sky_engine.dart';
import '../sky_event_card.dart';
import 'sky_numbers.dart';

class SkyHijriDate {
  const SkyHijriDate({
    required this.year,
    required this.month,
    required this.day,
  });

  final int year;
  final int month;
  final int day;

  @override
  String toString() => '$year-$month-$day';

  /// تقويم هجري جدولي: ٣٠ سنة فيها ١١ سنة كبيسة، بمتوسط ١٠٦٣١ يومًا.
  /// يُوسم دائمًا في الواجهة بأنه تقريبي؛ لا يُستخدم للحكم على رؤية الهلال.
  static SkyHijriDate fromGregorian(DateTime gregorian) {
    final days = _jdn(gregorian.year, gregorian.month, gregorian.day) - 1948440;
    var year = 1 + (days * 30 ~/ 10631);
    while (_daysBeforeYear(year + 1) <= days) {
      year++;
    }
    while (_daysBeforeYear(year) > days) {
      year--;
    }
    var remaining = days - _daysBeforeYear(year);
    var month = 1;
    while (month < 12 && remaining >= _monthLength(year, month)) {
      remaining -= _monthLength(year, month);
      month++;
    }
    return SkyHijriDate(year: year, month: month, day: remaining + 1);
  }

  static int _jdn(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        (153 * m + 2) ~/ 5 +
        365 * y +
        y ~/ 4 -
        y ~/ 100 +
        y ~/ 400 -
        32045;
  }

  /// عدد السنوات الكبيسة في أول [count] سنة من دورة الثلاثين.
  static int _leaps(int count) => (11 * count + 14) ~/ 30;

  static int _daysBeforeYear(int year) {
    final cycles = (year - 1) ~/ 30;
    final inCycle = (year - 1) % 30;
    return cycles * 10631 + inCycle * 354 + _leaps(inCycle);
  }

  static bool _isLeapYear(int year) {
    final n = (year - 1) % 30;
    return _leaps(n + 1) > _leaps(n);
  }

  static int _monthLength(int year, int month) {
    if (month.isOdd) return 30;
    return month == 12 && _isLeapYear(year) ? 30 : 29;
  }
}

class SkyCivilDateLabels {
  SkyCivilDateLabels._();

  static String gregorian(DateTime local) => skyEventDateAr(local);

  static String hijriApproximate(DateTime local) {
    final hijri = SkyHijriDate.fromGregorian(local);
    return SkyNumerals.digits('$hijri.year/$hijri.month/$hijri.day');
  }

  static String coptic(DateTime local) {
    final date = DateTime.utc(local.year, local.month, local.day);
    final coptic = SkyEngine.copticFromGregorian(date);
    return SkyNumerals.digits('$coptic');
  }
}
