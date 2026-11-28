/// Deterministic Gregorian ↔ Coptic ↔ ancient Egyptian civil calendar.
///
/// The implementation lives in the publishable `noor_sky` package so the app
/// and external consumers share one audited conversion. The Alexandrian civil
/// year has 12 months of 30 days followed by 5 epagomenal days (6 in a leap
/// year), with leap years `year % 4 == 0` and no century exception.
/// Epoch: Coptic 1 Thout 1 = Julian 284-08-29 = JD 1825029.5, verified against
/// Coptic 1742-01-01 = Gregorian 2025-09-11.
///
/// Equation: `JD = epoch + 365*(y-1) + floor((y-1)/4) + 30*(m-1) + (d-1)`.
/// Accuracy: exact integer-day conversion for AD 284 onward. The seasons and
/// epagomenal-day names are historical labels, not astronomical predictions.
/// This library is a compatibility export; new code should use `sky_engine.dart`
/// or `package:noor_sky/noor_sky.dart` directly.
library;

export 'package:noor_sky/noor_sky.dart'
    show
        CopticDate,
        copticEpochJd,
        copticFromGregorian,
        copticFromJd,
        copticMonthNamesAr,
        egyptianCivilFromGregorian,
        egyptianCivilSeasonsAr,
        epagomenalDayNamesAr,
        gregorianFromCoptic,
        gregorianFromEgyptianCivil,
        isCopticLeapYear,
        sothicCycleProgress,
        sothicCycleYears;
