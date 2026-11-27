/// تحويلات زمنية فلكية صريحة. كل المدخلات والمخرجات هنا إما UTC أو محلية
/// بشكل معلن، حتى لا نخلط بين التوقيت الصيفي والتوقيت العالمي.
library;

import 'package:astronomia/deltat.dart' as deltat;
import 'package:astronomia/julian.dart' as julian;

class AstroTime {
  AstroTime._();

  static const double _unixEpochJd = 2440587.5;
  static const double _msPerDay = 86400000.0;
  static const double _secondsPerDay = 86400.0;

  /// من التاريخ الفلكي (JD، توقيت عالمي) إلى UTC.
  static DateTime utcFromJd(double jd) => DateTime.fromMillisecondsSinceEpoch(
    ((jd - _unixEpochJd) * _msPerDay).round(),
    isUtc: true,
  );

  /// من UTC إلى التاريخ الفلكي (JD، توقيت عالمي).
  static double jdFromUtc(DateTime time) =>
      _unixEpochJd + time.toUtc().millisecondsSinceEpoch / _msPerDay;

  /// من التاريخ الديناميكي (JDE) إلى UTC بطرح ΔT التقريبي.
  /// ΔT غير قابل للتنبؤ بدقة بعد 2010؛ لذلك تُعرض النتائج كتقريب فلكي.
  static DateTime utcFromJde(double jde, {required DateTime nearUtc}) =>
      utcFromJd(jde - deltaTSeconds(nearUtc) / _secondsPerDay);

  /// JD عند 0h UT لليوم الذي يتوافق مع ظهير المستخدم المحلي.
  /// اختيار الظهير يمنع انزلاق اليوم عند اختلاف التوقيت المحلي عن UTC.
  static double jdAt0hUtcForLocalDate(DateTime localDate) {
    final localNoon = DateTime(
      localDate.year,
      localDate.month,
      localDate.day,
      12,
    );
    final utc = localNoon.toUtc();
    return julian.calendarGregorianToJD(
      utc.year,
      utc.month,
      utc.day.toDouble(),
    );
  }

  /// السنة العشرية المستخدمة في خوارزميات أطوار القمر (Meeus، الفصل 49).
  static double decimalYear(DateTime time) {
    final utc = time.toUtc();
    final dayOfYear = julian.dayOfYear(utc.year, utc.month, utc.day);
    final daysInYear = julian.isLeapYearGregorian(utc.year) ? 366.0 : 365.0;
    final dayFraction =
        (utc.hour * 3600 + utc.minute * 60 + utc.second) / 86400.0;
    return utc.year + (dayOfYear - 1 + dayFraction) / daysInYear;
  }

  /// ΔT = TD − UT بالثواني، بصيغ Meeus الموثّقة حسب العصر.
  static double deltaTSeconds(DateTime time) {
    final utc = time.toUtc();
    final year = decimalYear(utc);
    final jd = jdFromUtc(utc);

    if (year < 948) return deltat.polyBefore948(year);
    if (year < 1600) return deltat.poly948to1600(year);
    if (year >= 1620 && year < 1800) return deltat.interp10A(jd);
    if (year >= 1800 && year < 1900) return deltat.poly1800to1899(jd);
    if (year >= 1900 && year < 1997) return deltat.poly1900to1997(jd);
    if (year >= 1997 && year <= 2010) return deltat.interp10A(jd);
    return deltat.polyAfter2000(year);
  }
}
