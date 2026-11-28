/// Deterministic Gregorian ↔ Coptic ↔ ancient Egyptian civil-calendar support.
///
/// Reference: the Alexandrian civil calendar has 12 months of 30 days followed
/// by 5 epagomenal days (6 in a leap year), with leap years `year % 4 == 0`
/// and no century exception. The epoch used here is Coptic 1 Thout 1 =
/// Julian 284-08-29 = JD 1825029.5; it was verified against Coptic 1742-01-01
/// = Gregorian 2025-09-11. Primary references:
/// * https://www.ucl.ac.uk/museums-static/digitalegypt/calendar/index.html
/// * https://en.wikipedia.org/wiki/Coptic_calendar
///
/// Equation: `JD = epoch + 365*(y-1) + floor((y-1)/4) + 30*(m-1) + (d-1)`.
/// Accuracy: exact integer-day conversion for AD 284 onward. The seasons and
/// epagomenal-day names are historical labels, not astronomical predictions.
///
/// Example:
/// ```dart
/// final c = copticFromGregorian(DateTime.utc(2025, 9, 11));
/// print(c.year); // 1742
/// print(gregorianFromCoptic(c)); // 2025-09-11 00:00:00.000Z
/// ```
library;

import 'package:astronomia/julian.dart' as julian;

/// Julian Day of Coptic 1 Thout 1 (year 1, month 1, day 1) at 0h UT.
const double copticEpochJd = 1825029.5;

/// Approximate Sothic cycle in civil years.
///
/// This is a historical classification (`تفسير تاريخي` in the app), not an
/// observation made by the package.
const int sothicCycleYears = 1460;

/// The 12 civil months plus the intercalary month used for epagomenal days.
const List<String> copticMonthNamesAr = <String>[
  'ثوت',
  'بابي',
  'هاتور',
  'كيهك',
  'طوبة',
  'أمشير',
  'برمهات',
  'برمودة',
  'بشنس',
  'بؤونة',
  'أبيب',
  'مسري',
  'الأيام النسيئة',
];

/// The three four-month civil seasons, followed by the epagomenal days.
const List<String> egyptianCivilSeasonsAr = <String>['آخت', 'بِرِت', 'شِمُو'];

/// Traditional names of the five (or six) epagomenal days.
///
/// These are later traditional labels recorded by UCL Digital Egypt; they are
/// included for education and never used to infer an observation.
const List<String> epagomenalDayNamesAr = <String>[
  'أوزيريس',
  'حورس',
  'ست',
  'إيزيس',
  'نفتيس',
  'ميلاد الشمس',
];

/// One civil date in the Coptic/ancient Egyptian civil calendar.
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

  /// Civil season: آخت (months 1–4), بِرِت (5–8), شِمُو (9–12).
  String get seasonAr {
    if (month >= 1 && month <= 4) return egyptianCivilSeasonsAr[0];
    if (month >= 5 && month <= 8) return egyptianCivilSeasonsAr[1];
    if (month >= 9 && month <= 12) return egyptianCivilSeasonsAr[2];
    return 'الأيام النسيئة';
  }

  /// Traditional name of an epagomenal day, or `null` for ordinary months.
  String? get epagomenalNameAr =>
      isEpagomenal && day >= 1 && day <= epagomenalDayNamesAr.length
      ? epagomenalDayNamesAr[day - 1]
      : null;

  String get monthNameAr => month >= 1 && month <= copticMonthNamesAr.length
      ? copticMonthNamesAr[month - 1]
      : 'غير معروف';

  @override
  String toString() => '$year-$month-$day';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'year': year,
    'month': month,
    'day': day,
    'monthNameAr': monthNameAr,
    'seasonAr': seasonAr,
    'isEpagomenal': isEpagomenal,
    'epagomenalNameAr': epagomenalNameAr,
  };
}

/// Gregorian UTC calendar fields → Coptic civil date.
///
/// The time of day is retained as a fraction of a day so that a JD conversion
/// never shifts the civil day. Example: `copticFromGregorian(DateTime.utc(2025, 9, 11))`.
CopticDate copticFromGregorian(DateTime date) {
  final fraction =
      (date.hour +
          date.minute / 60 +
          date.second / 3600 +
          date.microsecond / 3600000000) /
      24.0;
  final jd = julian.calendarGregorianToJD(
    date.year,
    date.month,
    date.day + fraction,
  );
  return copticFromJd(jd);
}

/// Alias used by callers that prefer the historical-calendar name.
CopticDate egyptianCivilFromGregorian(DateTime date) =>
    copticFromGregorian(date);

/// Coptic civil date → Gregorian UTC date at 0h.
///
/// Throws [ArgumentError] for an impossible month/day instead of clamping.
/// Example: `gregorianFromCoptic(const CopticDate(year: 1742, month: 1, day: 1))`.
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
  if (date.year < 1) {
    throw ArgumentError.value(date.year, 'year', 'Coptic year must be >= 1');
  }
  final jd =
      copticYearStartJd(date.year) + (date.month - 1) * 30 + (date.day - 1);
  final calendar = julian.jdToCalendar(jd);
  return DateTime.utc(calendar.year, calendar.month, calendar.day.floor());
}

/// Alias used by callers that prefer the historical-calendar name.
DateTime gregorianFromEgyptianCivil(CopticDate date) =>
    gregorianFromCoptic(date);

/// JD at 0h UT of Coptic New Year (1 Thout) for [year].
///
/// Uses the epoch equation documented at the top of this library.
double copticYearStartJd(int year) {
  if (year < 1) {
    throw ArgumentError.value(year, 'year', 'Coptic year must be >= 1');
  }
  final completedLeaps = (year - 1) ~/ 4;
  return copticEpochJd + (year - 1) * 365 + completedLeaps;
}

/// Coptic (Alexandrian) leap years are exactly those divisible by 4.
bool isCopticLeapYear(int year) => year % 4 == 0;

/// Julian Day Number → Coptic civil date.
///
/// The initial estimate uses the mean year length and is then corrected by the
/// exact integer-year equation; the result is deterministic for every JD
/// after the epoch.
CopticDate copticFromJd(double jd) {
  if (jd < copticEpochJd) {
    throw ArgumentError.value(jd, 'jd', 'Before the Coptic epoch');
  }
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
