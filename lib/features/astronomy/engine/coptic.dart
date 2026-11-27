/// Deterministic Gregorian ↔ Coptic civil-calendar conversion.
///
/// Reference: the Coptic civil calendar has 12 months of 30 days followed by
/// 5 epagomenal days (6 in a leap year), with leap years `year % 4 == 0`
/// (the Alexandrian rule, no century exception). The epoch used here is
/// Coptic 1 Thout 1 = Julian 284-08-29 = JD 1825029.5, verified against
/// Coptic 1742-01-01 = Gregorian 2025-09-11. This is a civil calendar
/// calculation, not a liturgical computus.
///
/// Accuracy: exact integer-day conversion for AD 284 onwards. The three
/// seasons آخت/بِرِت/شِمُو are the traditional civil seasons; their link to the
/// Nile flood is historical interpretation and is labelled as such in content.
library;

import 'package:astronomia/julian.dart' as julian;

/// Julian Day of Coptic 1 Thout 1 (year 1, month 1, day 1), at 0h.
const double copticEpochJd = 1825029.5;

/// Approximate Sothic cycle in civil years (Sirius heliacal rising returning
/// to the same civil date). Historical approximation, labelled `تفسير تاريخي`.
const int sothicCycleYears = 1460;

class CopticDate {
  const CopticDate({
    required this.year,
    required this.month,
    required this.day,
  });

  final int year;
  final int month;
  final int day;

  bool get isEpagomenal => month == 13;

  /// Egyptian civil seasons: 4 months each, then the epagomenal days.
  String get seasonAr {
    if (month <= 4) return 'آخت';
    if (month <= 8) return 'بِرِت';
    if (month <= 12) return 'شِمُو';
    return 'الأيام النسيئة';
  }

  @override
  String toString() => '$year-$month-$day';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'year': year,
    'month': month,
    'day': day,
    'seasonAr': seasonAr,
    'isEpagomenal': isEpagomenal,
  };
}

/// Gregorian (UTC calendar fields) → Coptic civil date.
CopticDate copticFromGregorian(DateTime date) {
  final jd = julian.calendarGregorianToJD(
    date.year,
    date.month,
    date.day +
        (date.hour +
                date.minute / 60 +
                date.second / 3600 +
                date.microsecond / 3600000000) /
            24,
  );
  return copticFromJd(jd);
}

/// Coptic civil date → Gregorian UTC date at 0h.
DateTime gregorianFromCoptic(CopticDate date) {
  if (date.month < 1 || date.month > 13) {
    throw ArgumentError.value(
      date.month,
      'month',
      'Coptic month must be 1..13',
    );
  }
  final maxDay = date.month == 13 ? (isCopticLeapYear(date.year) ? 6 : 5) : 30;
  if (date.day < 1 || date.day > maxDay) {
    throw ArgumentError.value(date.day, 'day', 'Out of range for Coptic month');
  }
  final jd =
      copticYearStartJd(date.year) + (date.month - 1) * 30 + (date.day - 1);
  final calendar = julian.jdToCalendar(jd);
  return DateTime.utc(calendar.year, calendar.month, calendar.day.floor());
}

/// JD at 0h of Coptic New Year (1 Thout) for [year].
double copticYearStartJd(int year) {
  if (year < 1) {
    throw ArgumentError.value(year, 'year', 'Coptic year must be >= 1');
  }
  // Leap years are 4, 8, ...; count those already completed before [year].
  final completedLeaps = (year - 1) ~/ 4;
  return copticEpochJd + (year - 1) * 365 + completedLeaps;
}

/// Coptic (Alexandrian) leap years are those divisible by 4.
bool isCopticLeapYear(int year) => year % 4 == 0;

/// Julian Day Number → Coptic civil date.
CopticDate copticFromJd(double jd) {
  var year = 1 + ((jd - copticEpochJd) / 365.2422).floor();
  while (copticYearStartJd(year + 1) <= jd) {
    year++;
  }
  while (copticYearStartJd(year) > jd) {
    year--;
  }
  final dayOfYear = (jd - copticYearStartJd(year)).floor();
  final month = (dayOfYear ~/ 30) + 1;
  final day = dayOfYear - (month - 1) * 30 + 1;
  return CopticDate(year: year, month: month, day: day);
}

/// Position in the ~1460-year Sothic cycle for a Coptic civil year, in [0, 1).
double sothicCycleProgress(int copticYear) =>
    (copticYear % sothicCycleYears) / sothicCycleYears;
