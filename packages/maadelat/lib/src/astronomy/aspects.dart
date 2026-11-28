/// Geometric aspect detection with fixed educational display orbs.
///
/// Part of `maadelat`; the ephemeris provider is injected by the caller so no
/// Meeus series is duplicated here.
///
/// References: Meeus, *Astronomical Algorithms*, 2nd ed., ch. 25 (solar
/// longitude), ch. 32–33 (apparent planetary longitude) and ch. 36 (planetary
/// phenomena). Conjunction, quadrature and opposition are defined here in
/// geocentric **ecliptic longitude** (0°, ±90°, 180°), not in three-dimensional
/// separation; greatest elongation is a searched maximum of the supplied
/// elongation function.
///
/// Crossings use the pure-Dart [bisectRoot] and elongation maxima refine a
/// sampled bracket with [brentRoot] on a central-difference derivative (with
/// ternary search as a fallback). No ephemeris algorithm is reimplemented here;
/// accuracy is therefore limited by the injected provider.
/// The fixed orbs (conjunction 5°, quadrature 3°, opposition 5°, greatest
/// elongation 1°) are presentation windows documented in `docs/ASTRONOMY.md`,
/// not observational tolerances and not astrological aspects.
///
/// Example:
/// ```dart
/// final detector = AspectDetector(
///   bodyCount: 2,
///   longitudeAt: (i, t) => i == 0 ? 0.0 : (t.hour * 15.0),
///   elongationAt: (i, t) => (t.hour * 15.0).abs(),
///   greatestElongationBodies: const [1],
/// );
/// final found = detector.findOnLocalDate(DateTime(2026, 6, 15));
/// ```
library;

import 'dart:math' as math;

import '../numerics/root_finding.dart';

/// Fixed display windows in degrees. These are intentionally not configurable
/// by UI code; changing them requires a documented reference update.
/// Display window for conjunctions (0°), in degrees.
const double conjunctionOrbDeg = 5;

/// Display window for quadratures (±90°), in degrees.
const double quadratureOrbDeg = 3;

/// Display window for oppositions (180°), in degrees.
const double oppositionOrbDeg = 5;

/// Display window for greatest elongation, in degrees.
const double greatestElongationOrbDeg = 1;

/// Longitude provider: body index → apparent ecliptic longitude in degrees.
typedef LongitudeAt = double Function(int bodyIndex, DateTime utc);

/// Elongation provider: body index → Sun–body angular separation in degrees.
typedef ElongationAt = double Function(int bodyIndex, DateTime utc);

/// The four geometric configurations exposed by the NOOR birth-sky UI.
enum AspectKind {
  /// Longitude difference of 0°.
  conjunction(0, 'اقتران في خط الطول'),

  /// Longitude difference of ±90°.
  quadrature(90, 'تربيع في خط الطول'),

  /// Longitude difference of 180°.
  opposition(180, 'استقبال في خط الطول'),

  /// Searched maximum of the injected elongation function.
  greatestElongation(-1, 'أقصى استطالة');

  /// Creates a kind with its target and Arabic label.
  const AspectKind(this.targetDeg, this.arabicName);

  /// -1 marks a searched maximum rather than a fixed longitude target.
  final int targetDeg;

  /// Arabic label used by the app's educational UI.
  final String arabicName;
}

/// One found configuration. [measuredDeg] is recomputed at [utc] from the
/// injected provider, never copied from the target or from narrative text.
class AspectFinding {
  /// Creates a finding from values recomputed at [utc].
  const AspectFinding({
    required this.firstIndex,
    required this.secondIndex,
    required this.kind,
    required this.utc,
    required this.measuredDeg,
    required this.orbDeg,
  });

  /// Index of the first body in the caller's ordering.
  final int firstIndex;

  /// Index of the second body in the caller's ordering.
  final int secondIndex;

  /// Geometric configuration found.
  final AspectKind kind;

  /// UTC instant at which the configuration was recomputed.
  final DateTime utc;

  /// Measured longitude difference or elongation at [utc], in degrees.
  final double measuredDeg;

  /// Display orb attached to [kind], in degrees.
  final double orbDeg;

  /// Plain-data representation including the recomputed measurement.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'firstIndex': firstIndex,
    'secondIndex': secondIndex,
    'kind': kind.name,
    'utc': utc.toIso8601String(),
    'measuredDeg': measuredDeg,
    'orbDeg': orbDeg,
  };
}

/// Searches one local calendar date for the four educational configurations.
class AspectDetector {
  /// Creates a detector with injected ephemeris providers and search settings.
  const AspectDetector({
    required this.bodyCount,
    required this.longitudeAt,
    required this.elongationAt,
    this.greatestElongationBodies = const <int>[0, 1],
    this.minimumElongationDeg = const <int, double>{},
    this.longitudeStep = const Duration(minutes: 120),
    this.elongationStep = const Duration(minutes: 30),
    this.bisectionIterations = 30,
    this.ternaryIterations = 36,
  }) : assert(bodyCount > 1, 'At least two bodies are required');

  /// Number of bodies supplied by the caller.
  final int bodyCount;

  /// Provider of apparent ecliptic longitude for each body index.
  final LongitudeAt longitudeAt;

  /// Provider of Sun–body elongation for each body index.
  final ElongationAt elongationAt;

  /// Indices for which greatest elongation is searched against index 0
  /// (the Sun in the app facade).
  final List<int> greatestElongationBodies;

  /// Optional per-index lower bound for a greatest elongation to be reported.
  /// Missing entries fall back to 10°.
  final Map<int, double> minimumElongationDeg;

  /// Sampling interval used for longitude-crossing searches.
  final Duration longitudeStep;

  /// Sampling interval used for elongation maxima searches.
  final Duration elongationStep;

  /// Number of bisection refinements for a longitude crossing.
  final int bisectionIterations;

  /// Number of ternary refinements for an elongation maximum.
  final int ternaryIterations;

  /// Finds all aspects whose computed instant falls on the local date.
  ///
  /// The returned list is sorted by UTC instant and contains no narrative or
  /// interpretive field. Example: `detector.findOnLocalDate(DateTime(2026, 6, 15))`.
  List<AspectFinding> findOnLocalDate(DateTime localDate) {
    final dayStart = DateTime(localDate.year, localDate.month, localDate.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final startUtc = dayStart.toUtc();
    final endUtc = dayEnd.toUtc();

    final samples = _samples(startUtc, endUtc, longitudeStep);
    final longitudes = <List<double>>[
      for (final instant in samples)
        [for (var i = 0; i < bodyCount; i++) longitudeAt(i, instant)],
    ];

    final found = <AspectFinding>[];
    for (var first = 0; first < bodyCount; first++) {
      for (var second = first + 1; second < bodyCount; second++) {
        for (final kind in const <AspectKind>[
          AspectKind.conjunction,
          AspectKind.quadrature,
          AspectKind.opposition,
        ]) {
          final targets = kind == AspectKind.quadrature
              ? const <double>[90, -90]
              : <double>[kind.targetDeg.toDouble()];
          for (final target in targets) {
            double residualAt(int index) => _wrapSigned(
              longitudes[index][first] - longitudes[index][second] - target,
            );
            for (var i = 0; i < samples.length - 1; i++) {
              final left = residualAt(i);
              final right = residualAt(i + 1);
              if (left == 0) {
                found.add(
                  AspectFinding(
                    firstIndex: first,
                    secondIndex: second,
                    kind: kind,
                    utc: samples[i],
                    measuredDeg: _wrapSigned(
                      longitudes[i][first] - longitudes[i][second],
                    ).abs(),
                    orbDeg: _orbFor(kind),
                  ),
                );
                continue;
              }
              // A ±180° wrap produces an almost 360° jump, not a crossing.
              if (left * right >= 0 || left.abs() > 20 || right.abs() > 20) {
                continue;
              }
              final instant = _bisect(
                left: samples[i],
                right: samples[i + 1],
                residual: (date) => _wrapSigned(
                  longitudeAt(first, date) - longitudeAt(second, date) - target,
                ),
              );
              if (!instant.isBefore(startUtc) && instant.isBefore(endUtc)) {
                found.add(
                  AspectFinding(
                    firstIndex: first,
                    secondIndex: second,
                    kind: kind,
                    utc: instant,
                    measuredDeg: _wrapSigned(
                      longitudeAt(first, instant) -
                          longitudeAt(second, instant),
                    ).abs(),
                    orbDeg: _orbFor(kind),
                  ),
                );
              }
            }
          }
        }
      }
    }

    for (final bodyIndex in greatestElongationBodies) {
      if (bodyIndex <= 0 || bodyIndex >= bodyCount) continue;
      final minimum = minimumElongationDeg[bodyIndex] ?? 10.0;
      final samplesForElongation = _samples(startUtc, endUtc, elongationStep);
      final values = [
        for (final instant in samplesForElongation)
          elongationAt(bodyIndex, instant),
      ];
      DateTime? previousPeak;
      for (var i = 1; i < values.length - 1; i++) {
        if (values[i] <= values[i - 1] || values[i] < values[i + 1]) continue;
        if (values[i] < minimum) continue;
        final peak = _ternaryPeak(
          left: samplesForElongation[i - 1],
          right: samplesForElongation[i + 1],
          separation: (date) => elongationAt(bodyIndex, date),
        );
        if (previousPeak != null &&
            peak.difference(previousPeak).inMinutes.abs() < 60) {
          continue;
        }
        if (!peak.isBefore(startUtc) && peak.isBefore(endUtc)) {
          found.add(
            AspectFinding(
              firstIndex: bodyIndex,
              secondIndex: 0,
              kind: AspectKind.greatestElongation,
              utc: peak,
              measuredDeg: elongationAt(bodyIndex, peak),
              orbDeg: greatestElongationOrbDeg,
            ),
          );
          previousPeak = peak;
        }
      }
    }

    found.sort((a, b) => a.utc.compareTo(b.utc));
    return List<AspectFinding>.unmodifiable(found);
  }

  double _orbFor(AspectKind kind) => switch (kind) {
    AspectKind.conjunction => conjunctionOrbDeg,
    AspectKind.quadrature => quadratureOrbDeg,
    AspectKind.opposition => oppositionOrbDeg,
    AspectKind.greatestElongation => greatestElongationOrbDeg,
  };

  DateTime _bisect({
    required DateTime left,
    required DateTime right,
    required double Function(DateTime) residual,
  }) {
    final result = bisectRoot(
      f: (milliseconds) => residual(
        DateTime.fromMillisecondsSinceEpoch(milliseconds.round(), isUtc: true),
      ),
      lower: left.millisecondsSinceEpoch.toDouble(),
      upper: right.millisecondsSinceEpoch.toDouble(),
      tolerance: 1,
      maxIterations: bisectionIterations,
    );
    return DateTime.fromMillisecondsSinceEpoch(
      result.root.round(),
      isUtc: true,
    );
  }

  DateTime _ternaryPeak({
    required DateTime left,
    required DateTime right,
    required double Function(DateTime) separation,
  }) {
    var a = left.millisecondsSinceEpoch.toDouble();
    var b = right.millisecondsSinceEpoch.toDouble();
    double valueAt(double milliseconds) => separation(
      DateTime.fromMillisecondsSinceEpoch(milliseconds.round(), isUtc: true),
    );
    try {
      // At a smooth maximum the derivative is positive on the left and
      // negative on the right; negating it gives Brent a valid bracket.
      const delta = 1000.0;
      final refined = brentRoot(
        f: (milliseconds) =>
            -(valueAt(milliseconds + delta) - valueAt(milliseconds - delta)) /
            (2 * delta),
        lower: a,
        upper: b,
        tolerance: 1,
        maxIterations: ternaryIterations,
      );
      if (refined.converged && refined.root >= a && refined.root <= b) {
        return DateTime.fromMillisecondsSinceEpoch(
          refined.root.round(),
          isUtc: true,
        );
      }
    } on ArgumentError {
      // Noisy derivatives fall back to the original ternary refinement.
    }
    for (var i = 0; i < ternaryIterations; i++) {
      final third = (b - a) / 3;
      final c = a + third;
      final d = b - third;
      if (valueAt(c) < valueAt(d)) {
        a = c;
      } else {
        b = d;
      }
    }
    return DateTime.fromMillisecondsSinceEpoch(
      ((a + b) / 2).round(),
      isUtc: true,
    );
  }

  static List<DateTime> _samples(DateTime start, DateTime end, Duration step) {
    final result = <DateTime>[];
    for (
      var instant = start;
      !instant.isAfter(end);
      instant = instant.add(step)
    ) {
      result.add(instant);
    }
    if (result.last != end) result.add(end);
    return result;
  }
}

double _wrapSigned(double degrees) {
  final wrapped = ((degrees + 180) % 360 + 360) % 360 - 180;
  return wrapped == -0.0 ? 0 : wrapped;
}

/// Geocentric angular separation from two equatorial places.
///
/// Reference: Meeus, *Astronomical Algorithms*, 2nd ed., ch. 16
/// (spherical trigonometry), equation `cos θ = sin δ₁ sin δ₂ +
/// cos δ₁ cos δ₂ cos(α₁ − α₂)`. The arccos argument is clamped to
/// `[-1, 1]` to absorb double rounding at 0° and 180°.
///
/// Expected accuracy: about 1e-10° for double inputs away from the poles;
/// the physical accuracy is limited by the supplied coordinates.
///
/// Example:
/// ```dart
/// final theta = angularSeparationDeg(0, 0, 90, 0); // 90.0
/// ```
double angularSeparationDeg(
  double ra1Deg,
  double dec1Deg,
  double ra2Deg,
  double dec2Deg,
) {
  final a1 = ra1Deg * 3.141592653589793 / 180;
  final d1 = dec1Deg * 3.141592653589793 / 180;
  final a2 = ra2Deg * 3.141592653589793 / 180;
  final d2 = dec2Deg * 3.141592653589793 / 180;
  final cosine =
      math.sin(d1) * math.sin(d2) +
      math.cos(d1) * math.cos(d2) * math.cos(a1 - a2);
  return math.acos(cosine.clamp(-1.0, 1.0)) * 180 / 3.141592653589793;
}

/// Parabolic vertex of three equally spaced samples.
///
/// Used by [AspectDetector] as the documented local model for a greatest
/// elongation maximum. Reference: any introductory numerical-analysis text,
/// three-point interpolation; `offset = 0.5*(y₁−y₃)/(y₁−2y₂+y₃)` in sample
/// units. Expected accuracy is quadratic for a smooth peak; a flat or
/// non-convex triple returns offset `0` and the middle value.
///
/// Example:
/// ```dart
/// final peak = parabolicPeak(1, 3, 1); // offset 0.0, value 3.0
/// ```
({double offset, double value}) parabolicPeak(
  double left,
  double middle,
  double right,
) {
  final denominator = left - 2 * middle + right;
  if (denominator == 0 || denominator > -1e-12) {
    return (offset: 0.0, value: middle);
  }
  final offset = 0.5 * (left - right) / denominator;
  return (offset: offset, value: middle - 0.25 * (left - right) * offset);
}

/// Greatest elongation of an inferior body under a circular, coplanar model.
///
/// Reference: https://en.wikipedia.org/wiki/Elongation_(astronomy), section
/// "Of inferior planets" (the line of sight is tangent to the inner orbit).
/// For circular coplanar orbits this gives `sin(E) = a_inner / a_earth`.
/// Published real ranges are 18°–28° for Mercury and 45°–47° for Venus; the
/// difference is caused by eccentricity and inclination, so this formula is a
/// documented estimate, never an ephemeris. It computes no body position.
///
/// Throws when the ratios or periods are non-finite or non-positive.
///
/// Example:
/// ```dart
/// final venus = circularGreatestElongationDeg(inferiorOrbitAu: 0.723);
/// // about 46.3 deg
/// ```
double circularGreatestElongationDeg({
  required double inferiorOrbitAu,
  double earthOrbitAu = 1,
}) {
  if (!inferiorOrbitAu.isFinite ||
      inferiorOrbitAu <= 0 ||
      !earthOrbitAu.isFinite ||
      earthOrbitAu <= 0) {
    throw ArgumentError.value(
      inferiorOrbitAu,
      'inferiorOrbitAu',
      'Both orbit radii must be finite and positive',
    );
  }
  final ratio = inferiorOrbitAu / earthOrbitAu;
  if (ratio >= 1) {
    throw ArgumentError.value(
      inferiorOrbitAu,
      'inferiorOrbitAu',
      'Must be smaller than earthOrbitAu',
    );
  }
  return math.asin(ratio) * 180 / math.pi;
}

/// Synodic period in days from two sidereal periods.
///
/// Reference: https://en.wikipedia.org/wiki/Elongation_(astronomy), section
/// "Greatest elongation period": `T = 1 / |1/T_planet − 1/T_earth|`. The
/// example Venus 225 d / Earth 365 d gives about 584 d. This is arithmetic on
/// supplied mean periods, not a prediction of an individual elongation date.
///
/// Example:
/// ```dart
/// final venus = synodicPeriodDays(
///   planetPeriodDays: 225,
///   earthPeriodDays: 365,
/// ); // about 583.9
/// ```
double synodicPeriodDays({
  required double planetPeriodDays,
  double earthPeriodDays = 365.256363,
}) {
  if (!planetPeriodDays.isFinite ||
      planetPeriodDays <= 0 ||
      !earthPeriodDays.isFinite ||
      earthPeriodDays <= 0) {
    throw ArgumentError.value(
      planetPeriodDays,
      'planetPeriodDays',
      'Both periods must be finite and positive',
    );
  }
  final inverse = (1 / planetPeriodDays - 1 / earthPeriodDays).abs();
  if (inverse == 0) {
    throw ArgumentError.value(
      planetPeriodDays,
      'planetPeriodDays',
      'Equal periods have no synodic cycle',
    );
  }
  return 1 / inverse;
}
