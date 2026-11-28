/// Gregorian ↔ Coptic compatibility types for the NOOR astronomy facade.
///
/// The conversion itself is delegated to the pinned public `kiahk 0.1.6`
/// package; this file only maps its positional date types onto the named,
/// immutable model used by the app and adds the documented historical season
/// and epagomenal labels. No civil-calendar arithmetic is reimplemented here.
///
/// Reference: https://pub.dev/packages/kiahk (MIT, version 0.1.6, read
/// 2026-11-28). Season and epagomenal names are historical labels recorded in
/// `docs/ASTRONOMY.md`; they are not astronomical predictions.
///
/// This library is a compatibility export; new code should use
/// `sky_engine.dart`.
library;

import 'package:kiahk/kiahk.dart' as kiahk;
import 'package:maadelat/maadelat.dart' as maadelat;

/// The three four-month civil seasons, followed by the epagomenal days.
const List<String> egyptianCivilSeasonsAr = <String>['آخت', 'بِرِت', 'شِمُو'];

/// Traditional names of the five (or six) epagomenal days.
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
  /// Creates a validated Coptic civil date.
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

  /// Arabic month name from the pinned `kiahk` name table.
  String get monthNameAr => month >= 1 && month <= 13
      ? kiahk.CopticCalendar.monthName(month, 'ar')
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

/// Gregorian calendar fields → Coptic civil date, using `kiahk` only.
///
/// The time of day is intentionally discarded: `kiahk` converts calendar
/// dates, not instants. Example: `copticFromGregorian(DateTime.utc(2025, 9, 11))`.
CopticDate copticFromGregorian(DateTime date) {
  final converted = kiahk.GregorianDate.fromDateTime(date).toCoptic();
  return CopticDate(
    year: converted.year,
    month: converted.month,
    day: converted.day,
  );
}

/// Alias used by callers that prefer the historical-calendar name.
CopticDate egyptianCivilFromGregorian(DateTime date) =>
    copticFromGregorian(date);

/// Coptic civil date → Gregorian UTC date at 0h, using `kiahk` only.
///
/// Invalid dates throw a `kiahk` validation exception instead of clamping.
DateTime gregorianFromCoptic(CopticDate date) => kiahk.CopticDate(
  date.year,
  date.month,
  date.day,
).toGregorian().toDateTime();

/// Alias used by callers that prefer the historical-calendar name.
DateTime gregorianFromEgyptianCivil(CopticDate date) =>
    gregorianFromCoptic(date);

/// Whether [year] has six epagomenal days under `kiahk`'s Julian-style rule.
///
/// The Coptic leap day falls in the year before a Julian leap year, so the
/// leap Coptic year satisfies `year % 4 == 3`.
bool isCopticLeapYear(int year) => year % 4 == 3;

/// Conventional mean Sothic-cycle length in civil years, from `maadelat`.
///
/// It is a disputed historical model, not a constant of nature.
int get sothicCycleYears => maadelat.sothicCycleYears;

/// Fractional position of a civil year in the documented `maadelat` cycle.
double sothicCycleProgress(int civilYear) =>
    maadelat.sothicCycleProgress(civilYear);
