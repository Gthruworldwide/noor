/// Sothic-cycle drift between the 365-day civil calendar and Sirius' first
/// visibility.
///
/// The arithmetic is exact for a stated drift model, but the historical cycle
/// length is disputed: 1461 civil years is the conventional mean while
/// published scholarship gives different values in different eras. Every
/// result therefore carries the required label `تقدير نموذجي حسب المعاملات`.
///
/// References:
/// * https://en.wikipedia.org/wiki/Sothic_cycle (1461 civil years = 1460
///   Julian years; Ingham 1969 on variable cycle length; read 2026-11-28).
/// * Gautschy, https://www.gautschy.ch/~rita/archast/sirius/siriuseng.htm
///   (visibility criteria; read 2026-11-28).
///
/// Equations: `progress = ((year - epochYear) mod cycleYears) / cycleYears`
/// and `driftDays = 0.25 * ((year - epochYear) mod cycleYears)`.
/// Expected accuracy: arithmetic is exact; physical interpretation is
/// `experimental` because the underlying cycle is not constant.
///
/// Example:
/// ```dart
/// final drift = sothicDriftForYear(year: 2026, latitudeDeg: 30.0444);
/// print(drift.driftDays);
/// ```
library;

import 'civil_calendar.dart';
import 'sirius.dart';

/// Conventional mean Sothic cycle length in civil years.
///
/// This is a published approximation, not a constant of nature.
const int sothicCycleYears = 1461;

/// Mean annual loss of the 365-day calendar against the ~365.25-day Sothic year.
const double sothicDriftDaysPerYear = 0.25;

/// Position in the conventional Sothic cycle, in `[0, 1)`.
///
/// [epochYear] is the civil year in which the cycle is taken to restart.
/// Example: `sothicCycleProgress(1462) == 0` with the default epoch year 1.
double sothicCycleProgress(
  int civilYear, {
  int cycleYears = sothicCycleYears,
  int epochYear = 1,
}) {
  if (cycleYears < 1) {
    throw ArgumentError.value(cycleYears, 'cycleYears', 'Must be >= 1');
  }
  final offset = (civilYear - epochYear) % cycleYears;
  return offset / cycleYears;
}

/// Fractional-day drift of the civil year relative to Sirius visibility.
///
/// The value is a model; it must not be read as an observed date.
double sothicDriftDays(
  int civilYear, {
  int epochYear = 1,
  double driftPerYearDays = sothicDriftDaysPerYear,
  int cycleYears = sothicCycleYears,
}) {
  final offset = (civilYear - epochYear) % cycleYears;
  return offset * driftPerYearDays;
}

/// One year's comparison between civil calendar and Sirius geometry.
class SothicDrift {
  /// Creates a result with its model parameters attached.
  const SothicDrift({
    required this.year,
    required this.epoch,
    required this.civilDate,
    required this.heliacal,
    required this.driftDays,
    required this.progress,
    required this.cycleYears,
  });

  /// Civil year examined.
  final int year;

  /// Epoch used for the civil conversion.
  final CivilEpoch epoch;

  /// Civil date of the modelled Sirius first visibility.
  final EgyptianCivilDate civilDate;

  /// Underlying deterministically modelled heliacal estimate.
  final HeliacalEstimate heliacal;

  /// Fractional-day drift under the documented mean model.
  final double driftDays;

  /// Position in the conventional cycle, in `[0, 1)`.
  final double progress;

  /// Cycle length used for [progress].
  final int cycleYears;

  /// Required caveat for historical model output.
  String get noteAr => modelEstimateNoteAr;

  /// Plain-data representation including all model parameters.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'year': year,
    'epoch': epoch.toJson(),
    'civilDate': civilDate.toJson(),
    'heliacal': heliacal.toJson(),
    'driftDays': driftDays,
    'progress': progress,
    'cycleYears': cycleYears,
    'noteAr': noteAr,
  };
}

/// Computes the civil date and drift of a modelled Sirius first visibility.
///
/// The heliacal estimate comes from [siriusHeliacalRising] and is never
/// presented as an observed historical fact. If no model date is found in the
/// supported window, this returns `null` rather than inventing one.
SothicDrift? sothicDriftForYear({
  required int year,
  required double latitudeDeg,
  double longitudeEastDeg = cairoLongitudeEastDeg,
  HeliacalCriterion criterion = HeliacalCriterion.gautschyLowerEgypt,
  double arcusVisionisDeg = 10,
  CivilEpoch? epoch,
  int cycleYears = sothicCycleYears,
}) {
  final heliacal = siriusHeliacalRising(
    year: year,
    latitudeDeg: latitudeDeg,
    longitudeEastDeg: longitudeEastDeg,
    criterion: criterion,
    arcusVisionisDeg: arcusVisionisDeg,
  );
  if (heliacal == null) return null;
  final selectedEpoch = epoch ?? censorinus139Epoch;
  final calendar = EgyptianCivilCalendar(epoch: selectedEpoch);
  return SothicDrift(
    year: year,
    epoch: selectedEpoch,
    civilDate: calendar.fromDateTime(heliacal.dateUtc),
    heliacal: heliacal,
    driftDays: sothicDriftDays(year, cycleYears: cycleYears),
    progress: sothicCycleProgress(year, cycleYears: cycleYears),
    cycleYears: cycleYears,
  );
}
