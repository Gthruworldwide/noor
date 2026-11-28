/// Ancient Egyptian civil calendar: twelve 30-day months and five epagomenal
/// days, with an explicitly documented, user-supplied epoch.
///
/// The civil year has exactly 365 days and **no leap day**. Every date is
/// therefore a model relative to [CivilEpoch]; no preset epoch is presented as
/// an absolute historical truth. The default factory [EgyptianCivilCalendar.censorinus]
/// records the published Censorinus correlation with `medium` confidence and
/// the article's own caveats. That anchor is a **Julian-calendar** date:
/// 20 July 139 CE Julian is 19 July 139 CE in the proleptic Gregorian calendar
/// used by Dart's [DateTime]. Convert historical dates accordingly or use
/// [EgyptianCivilCalendar.fromJd] with the documented epoch JD.
///
/// References:
/// * https://en.wikipedia.org/wiki/Egyptian_calendar (civil structure, seasons)
/// * https://en.wikipedia.org/wiki/Sothic_cycle (139 CE correlation, criticism)
/// * Meeus, *Astronomical Algorithms*, 2nd ed., ch. 7 for Gregorian ↔ JD.
///
/// Equation: `JD = epochJd + 365*(year-1) + 30*(month-1) + (day-1)`.
/// Accuracy: exact integer-day arithmetic once an epoch is fixed; confidence
/// is inherited from the epoch and shown with every returned result.
///
/// Example:
/// ```dart
/// final calendar = EgyptianCivilCalendar.censorinus();
/// final date = calendar.fromDateTime(DateTime.utc(139, 7, 20));
/// print(date.toJson());
/// ```
library;

import 'package:astronomia/julian.dart' as julian;

/// Confidence attached to a historical anchor.
enum EpochConfidence {
  /// Directly documented by a primary source with an agreed conversion.
  high,

  /// Published scholarly correlation with known interpretive uncertainty.
  medium,

  /// Traditional or disputed reconstruction; use for illustration only.
  low,
}

/// A documented anchor for civil year 1, month 1, day 1 at 0h UT.
class CivilEpoch {
  /// Creates an epoch with its provenance attached.
  const CivilEpoch({
    required this.julianDay,
    required this.sourceName,
    required this.sourceUrl,
    required this.confidence,
    required this.noteAr,
  });

  /// Julian Day of civil 1-1-1 at 0h UT.
  final double julianDay;

  /// Short name of the published source.
  final String sourceName;

  /// HTTPS URL of that source.
  final String sourceUrl;

  /// Evidence level; never silently upgraded by this package.
  final EpochConfidence confidence;

  /// Arabic caveat shown with computed results.
  final String noteAr;

  /// JSON representation of the documented anchor.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'julianDay': julianDay,
    'sourceName': sourceName,
    'sourceUrl': sourceUrl,
    'confidence': confidence.name,
    'noteAr': noteAr,
  };
}

/// The 139 CE correlation reported by Censorinus and discussed by modern
/// scholarship.
///
/// The article states that the astronomical rising dates the Egyptian new year
/// to 20 July 139 CE in the Julian calendar (JD 1772027.5) and immediately
/// lists problems with Sothic dating. Confidence is `medium`, not certain.
const CivilEpoch censorinus139Epoch = CivilEpoch(
  julianDay: 1772027.5,
  sourceName:
      'Censorinus correlation, via Sothic cycle (Wikipedia, read 2026-11-28)',
  sourceUrl: 'https://en.wikipedia.org/wiki/Sothic_cycle',
  confidence: EpochConfidence.medium,
  noteAr: 'تقدير نموذجي حسب المعاملات؛ نقطة الارتباط مبنية على رابط تاريخي منشور ومحل خلاف.',
);

/// Fixed label required on every historical estimate produced by this module.
const String modelEstimateNoteAr = 'تقدير نموذجي حسب المعاملات';

/// Arabic names of the twelve civil months, followed by epagomenal days.
const List<String> egyptianMonthNamesAr = <String>[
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

/// Traditional English transliterations of the same twelve months.
const List<String> egyptianMonthNamesEn = <String>[
  'Thoth',
  'Phaophi',
  'Athyr',
  'Khoiak',
  'Tybi',
  'Mechir',
  'Phamenoth',
  'Pharmuthi',
  'Pachons',
  'Payni',
  'Epiphi',
  'Mesori',
  'Epagomenal days',
];

/// The three four-month seasons plus the epagomenal period.
const List<String> egyptianSeasonsAr = <String>['آخت', 'بِرِت', 'شِمُو'];

/// English season names in the same order as [egyptianSeasonsAr].
const List<String> egyptianSeasonsEn = <String>['Akhet', 'Peret', 'Shemu'];

/// Traditional names of the five epagomenal days.
const List<String> epagomenalDayNamesAr = <String>[
  'أوزيريس',
  'حورس',
  'ست',
  'إيزيس',
  'نفتيس',
];

/// One date in the 365-day civil calendar.
class EgyptianCivilDate {
  /// Creates a civil date; use the calendar factories for validated values.
  const EgyptianCivilDate({
    required this.year,
    required this.month,
    required this.day,
    required this.epoch,
  });

  /// Civil year counted from the chosen epoch.
  final int year;

  /// 1…12 for ordinary months, 13 for epagomenal days.
  final int month;

  /// 1…30 in ordinary months, 1…5 in month 13.
  final int day;

  /// Anchor used for the conversion; carried on every result.
  final CivilEpoch epoch;

  /// Whether this date is one of the five epagomenal days.
  bool get isEpagomenal => month == 13;

  /// Season in Arabic: آخت, بِرِت, شِمُو, or the epagomenal label.
  String get seasonAr {
    if (month >= 1 && month <= 4) return egyptianSeasonsAr[0];
    if (month >= 5 && month <= 8) return egyptianSeasonsAr[1];
    if (month >= 9 && month <= 12) return egyptianSeasonsAr[2];
    return egyptianMonthNamesAr[12];
  }

  /// Season in English, or `Epagomenal days`.
  String get seasonEn {
    if (month >= 1 && month <= 4) return egyptianSeasonsEn[0];
    if (month >= 5 && month <= 8) return egyptianSeasonsEn[1];
    if (month >= 9 && month <= 12) return egyptianSeasonsEn[2];
    return egyptianMonthNamesEn[12];
  }

  /// Arabic month name, or the epagomenal label.
  String get monthNameAr => egyptianMonthNamesAr[month - 1];

  /// English month name, or `Epagomenal days`.
  String get monthNameEn => egyptianMonthNamesEn[month - 1];

  /// Traditional epagomenal day name, or `null` in ordinary months.
  String? get epagomenalNameAr =>
      isEpagomenal && day >= 1 && day <= epagomenalDayNamesAr.length
      ? epagomenalDayNamesAr[day - 1]
      : null;

  /// Required caveat; this result is a model, not an observed historical date.
  String get noteAr => modelEstimateNoteAr;

  @override
  String toString() => '$year-$month-$day';

  /// Plain-data representation including the epoch provenance.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'year': year,
    'month': month,
    'day': day,
    'monthNameAr': monthNameAr,
    'monthNameEn': monthNameEn,
    'seasonAr': seasonAr,
    'seasonEn': seasonEn,
    'isEpagomenal': isEpagomenal,
    'epagomenalNameAr': epagomenalNameAr,
    'epoch': epoch.toJson(),
    'noteAr': noteAr,
  };
}

/// Conversion between UTC/Gregorian dates and the 365-day civil calendar.
class EgyptianCivilCalendar {
  /// Creates a converter bound to [epoch].
  EgyptianCivilCalendar({required this.epoch});

  /// Converter using the documented Censorinus 139 CE anchor.
  factory EgyptianCivilCalendar.censorinus() =>
      EgyptianCivilCalendar(epoch: censorinus139Epoch);

  /// The documented anchor, retained on every output.
  final CivilEpoch epoch;

  /// Julian Day at 0h UT of civil new year for [year].
  double yearStartJd(int year) {
    if (year < 1) {
      throw ArgumentError.value(year, 'year', 'Civil year must be >= 1');
    }
    return epoch.julianDay + 365 * (year - 1);
  }

  /// Converts a proleptic-Gregorian UTC DateTime to a civil date.
  ///
  /// Dart DateTime is Gregorian even for ancient years. For the Censorinus
  /// anchor, 20 July 139 CE Julian must be passed as 19 July 139 CE Gregorian;
  /// otherwise the result is shifted by one civil day.
  EgyptianCivilDate fromDateTime(DateTime utc) => fromJd(
    julian.calendarGregorianToJD(
      utc.year,
      utc.month,
      utc.day +
          (utc.hour +
                  utc.minute / 60 +
                  utc.second / 3600 +
                  utc.microsecond / 3600000000) /
              24,
    ),
  );

  /// Converts a Julian Day to a civil date.
  ///
  /// Throws for a JD before the chosen epoch instead of extrapolating.
  EgyptianCivilDate fromJd(double jd) {
    if (jd < epoch.julianDay) {
      throw ArgumentError.value(jd, 'jd', 'Before the documented epoch');
    }
    final year = 1 + ((jd - epoch.julianDay) / 365).floor();
    final dayOfYear = (jd - yearStartJd(year)).floor();
    final month = (dayOfYear ~/ 30) + 1;
    final day = dayOfYear - (month - 1) * 30 + 1;
    return EgyptianCivilDate(year: year, month: month, day: day, epoch: epoch);
  }

  /// Converts a validated civil date to a Julian Day at 0h UT.
  double toJd(EgyptianCivilDate date) {
    _validateDate(date);
    return yearStartJd(date.year) + 30 * (date.month - 1) + (date.day - 1);
  }

  /// Converts a civil date to a UTC DateTime at 0h.
  DateTime toDateTime(EgyptianCivilDate date) {
    final calendar = julian.jdToCalendar(toJd(date));
    return DateTime.utc(calendar.year, calendar.month, calendar.day.floor());
  }

  void _validateDate(EgyptianCivilDate date) {
    if (date.epoch != epoch) {
      throw ArgumentError.value(date.epoch, 'date.epoch', 'Epoch mismatch');
    }
    if (date.year < 1) {
      throw ArgumentError.value(date.year, 'date.year', 'Year must be >= 1');
    }
    if (date.month < 1 || date.month > 13) {
      throw ArgumentError.value(
        date.month,
        'date.month',
        'Month must be 1..13',
      );
    }
    final maxDay = date.month == 13 ? 5 : 30;
    if (date.day < 1 || date.day > maxDay) {
      throw ArgumentError.value(date.day, 'date.day', 'Day out of range');
    }
  }
}
