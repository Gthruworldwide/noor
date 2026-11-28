/// Geometric aspect detection with fixed educational display orbs.
///
/// References: Meeus, *Astronomical Algorithms*, 2nd ed., ch. 25 (solar
/// longitude), ch. 32–33 (apparent planetary longitude) and ch. 36 (planetary
/// phenomena). Conjunction, quadrature and opposition are defined here in
/// geocentric **ecliptic longitude** (0°, ±90°, 180°), not in three-dimensional
/// separation; greatest elongation is a searched maximum of the supplied
/// elongation function.
///
/// The root search is ordinary bisection (30 iterations) and the maximum
/// search is ternary search (36 iterations); no ephemeris algorithm is
/// reimplemented here. Accuracy is therefore limited by the injected provider.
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

/// Fixed display windows in degrees. These are intentionally not configurable
/// by UI code; changing them requires a documented reference update.
const double conjunctionOrbDeg = 5;
const double quadratureOrbDeg = 3;
const double oppositionOrbDeg = 5;
const double greatestElongationOrbDeg = 1;

/// Longitude provider: body index → apparent ecliptic longitude in degrees.
typedef LongitudeAt = double Function(int bodyIndex, DateTime utc);

/// Elongation provider: body index → Sun–body angular separation in degrees.
typedef ElongationAt = double Function(int bodyIndex, DateTime utc);

/// The four geometric configurations exposed by the NOOR birth-sky UI.
enum AspectKind {
  conjunction(0, 'اقتران في خط الطول'),
  quadrature(90, 'تربيع في خط الطول'),
  opposition(180, 'استقبال في خط الطول'),
  greatestElongation(-1, 'أقصى استطالة');

  const AspectKind(this.targetDeg, this.arabicName);

  /// -1 marks a searched maximum rather than a fixed longitude target.
  final int targetDeg;
  final String arabicName;
}

/// One found configuration. [measuredDeg] is recomputed at [utc] from the
/// injected provider, never copied from the target or from narrative text.
class AspectFinding {
  const AspectFinding({
    required this.firstIndex,
    required this.secondIndex,
    required this.kind,
    required this.utc,
    required this.measuredDeg,
    required this.orbDeg,
  });

  final int firstIndex;
  final int secondIndex;
  final AspectKind kind;
  final DateTime utc;
  final double measuredDeg;
  final double orbDeg;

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

  final int bodyCount;
  final LongitudeAt longitudeAt;
  final ElongationAt elongationAt;

  /// Indices for which greatest elongation is searched against index 0
  /// (the Sun in the app facade).
  final List<int> greatestElongationBodies;

  /// Optional per-index lower bound for a greatest elongation to be reported.
  /// Missing entries fall back to 10°.
  final Map<int, double> minimumElongationDeg;

  final Duration longitudeStep;
  final Duration elongationStep;
  final int bisectionIterations;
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
    var a = left.millisecondsSinceEpoch.toDouble();
    var b = right.millisecondsSinceEpoch.toDouble();
    var fa = residual(left);
    for (var i = 0; i < bisectionIterations; i++) {
      final mid = (a + b) / 2;
      final fm = residual(
        DateTime.fromMillisecondsSinceEpoch(mid.round(), isUtc: true),
      );
      if (fa * fm <= 0) {
        b = mid;
      } else {
        a = mid;
        fa = fm;
      }
    }
    return DateTime.fromMillisecondsSinceEpoch(
      ((a + b) / 2).round(),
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
    for (var i = 0; i < ternaryIterations; i++) {
      final third = (b - a) / 3;
      final c = a + third;
      final d = b - third;
      if (separation(
            DateTime.fromMillisecondsSinceEpoch(c.round(), isUtc: true),
          ) <
          separation(
            DateTime.fromMillisecondsSinceEpoch(d.round(), isUtc: true),
          )) {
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
