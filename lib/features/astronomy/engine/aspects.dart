/// Geometrical configurations present on one local calendar date.
///
/// Reference: Meeus, *Astronomical Algorithms*, 2nd ed., ch. 25 (solar
/// longitude), ch. 32–33 (apparent planetary longitude), ch. 36 (planetary
/// phenomena). Conjunction/quadrature/opposition are searched in geocentric
/// **ecliptic longitude** (`λ₁ − λ₂ = 0°, 90°, 180°`), not in three-dimensional
/// separation; greatest elongation is a searched maximum of the true angular
/// separation from the Sun.
///
/// Expected accuracy: longitude roots are refined by bisection to well under
/// one minute of time; the ephemeris itself is accurate to roughly 1″ over
/// 1900–2100. The educational display orbs (conjunction 5°, quadrature 3°,
/// opposition 5°, greatest elongation 1°) are *presentation windows*, not
/// observational tolerances, and are documented in `docs/ASTRONOMY.md`.
/// No astrological interpretation or personal data is produced here.
library;

import 'dart:math' as math;

import 'models.dart';
import 'moon.dart' as moon;
import 'planets.dart' as planets;
import 'sun.dart' as sun;

/// Educational display windows in degrees (see `docs/astro_reference/orb.md`).
const double conjunctionOrbDeg = 5;
const double quadratureOrbDeg = 3;
const double oppositionOrbDeg = 5;
const double greatestElongationOrbDeg = 1;

const Duration _longitudeStep = Duration(minutes: 120);
const Duration _elongationStep = Duration(minutes: 30);
const int _bisectionIterations = 30;

double _wrapSigned(double degrees) {
  final wrapped = ((degrees + 180) % 360 + 360) % 360 - 180;
  return wrapped == -0.0 ? 0 : wrapped;
}

double _longitude(SkyBodyId body, DateTime utc) {
  switch (body) {
    case SkyBodyId.sun:
      return sun.sunPositionAtUtc(utc).eclipticLongitudeDeg;
    case SkyBodyId.moon:
      return moon.moonPositionAtUtc(utc).eclipticLongitudeDeg;
    default:
      return planets.planetPositionAtUtc(body, utc).eclipticLongitudeDeg;
  }
}

double _elongation(SkyBodyId body, DateTime utc) {
  final first = sun.sunPositionAtUtc(utc);
  final second = body == SkyBodyId.moon
      ? moon.moonPositionAtUtc(utc)
      : planets.planetPositionAtUtc(body, utc);
  final radians = math.pi / 180;
  final b1 = first.eclipticLatitudeDeg * radians;
  final b2 = second.eclipticLatitudeDeg * radians;
  final deltaLambda =
      (second.eclipticLongitudeDeg - first.eclipticLongitudeDeg) * radians;
  final cosine =
      math.sin(b1) * math.sin(b2) +
      math.cos(b1) * math.cos(b2) * math.cos(deltaLambda);
  return math.acos(math.min(1.0, math.max(-1.0, cosine))) / radians;
}

double _orbFor(SkyAspectKind kind) {
  switch (kind) {
    case SkyAspectKind.conjunction:
      return conjunctionOrbDeg;
    case SkyAspectKind.quadrature:
      return quadratureOrbDeg;
    case SkyAspectKind.opposition:
      return oppositionOrbDeg;
    case SkyAspectKind.greatestElongation:
      return greatestElongationOrbDeg;
  }
}

DateTime _bisectRoot({
  required DateTime left,
  required DateTime right,
  required double Function(DateTime) residual,
}) {
  var a = left.millisecondsSinceEpoch.toDouble();
  var b = right.millisecondsSinceEpoch.toDouble();
  var fa = residual(left);
  for (var i = 0; i < _bisectionIterations; i++) {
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
  for (var i = 0; i < 36; i++) {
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

List<DateTime> _samples(DateTime startUtc, DateTime endUtc, Duration step) {
  final result = <DateTime>[];
  for (
    var instant = startUtc;
    !instant.isAfter(endUtc);
    instant = instant.add(step)
  ) {
    result.add(instant);
  }
  if (result.last != endUtc) result.add(endUtc);
  return result;
}

/// All aspects whose computed instant falls on the local date of [localDate].
///
/// Time and place are not required: this is a geocentric configuration search.
/// The returned list is sorted by UTC instant and contains no narrative field.
List<SkyAspect> aspectsOnLocalDate(DateTime localDate) {
  final dayStart = DateTime(localDate.year, localDate.month, localDate.day);
  final dayEnd = dayStart.add(const Duration(days: 1));
  final startUtc = dayStart.toUtc();
  final endUtc = dayEnd.toUtc();
  final bodies = SkyBodyId.values;
  final samples = _samples(startUtc, endUtc, _longitudeStep);
  final longitudes = <List<double>>[
    for (final instant in samples)
      [for (final body in bodies) _longitude(body, instant)],
  ];

  final aspects = <SkyAspect>[];
  for (var first = 0; first < bodies.length; first++) {
    for (var second = first + 1; second < bodies.length; second++) {
      for (final kind in const <SkyAspectKind>[
        SkyAspectKind.conjunction,
        SkyAspectKind.quadrature,
        SkyAspectKind.opposition,
      ]) {
        final orb = _orbFor(kind);
        // Quadrature is reached at both +90° and −90° of longitude.
        final targets = kind == SkyAspectKind.quadrature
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
              aspects.add(
                SkyAspect(
                  first: bodies[first],
                  second: bodies[second],
                  kind: kind,
                  utc: samples[i],
                  measuredDeg: _wrapSigned(
                    longitudes[i][first] - longitudes[i][second],
                  ).abs(),
                  orbDeg: orb,
                ),
              );
              continue;
            }
            // A wrap at ±180° jumps by about 360° and is not a real crossing.
            if (left * right >= 0 || left.abs() > 20 || right.abs() > 20) {
              continue;
            }
            final instant = _bisectRoot(
              left: samples[i],
              right: samples[i + 1],
              residual: (date) => _wrapSigned(
                _longitude(bodies[first], date) -
                    _longitude(bodies[second], date) -
                    target,
              ),
            );
            if (!instant.isBefore(startUtc) && instant.isBefore(endUtc)) {
              aspects.add(
                SkyAspect(
                  first: bodies[first],
                  second: bodies[second],
                  kind: kind,
                  utc: instant,
                  measuredDeg: _wrapSigned(
                    _longitude(bodies[first], instant) -
                        _longitude(bodies[second], instant),
                  ).abs(),
                  orbDeg: orb,
                ),
              );
            }
          }
        }
      }
    }
  }

  for (final body in const <SkyBodyId>[SkyBodyId.mercury, SkyBodyId.venus]) {
    final elongations = _samples(startUtc, endUtc, _elongationStep);
    final values = [
      for (final instant in elongations) _elongation(body, instant),
    ];
    final minimum = body == SkyBodyId.mercury ? 10.0 : 30.0;
    DateTime? previousPeak;
    for (var i = 1; i < values.length - 1; i++) {
      if (values[i] <= values[i - 1] || values[i] < values[i + 1]) continue;
      if (values[i] < minimum) continue;
      final peak = _ternaryPeak(
        left: elongations[i - 1],
        right: elongations[i + 1],
        separation: (date) => _elongation(body, date),
      );
      if (previousPeak != null &&
          peak.difference(previousPeak).inMinutes.abs() < 60) {
        continue;
      }
      if (!peak.isBefore(startUtc) && peak.isBefore(endUtc)) {
        aspects.add(
          SkyAspect(
            first: body,
            second: SkyBodyId.sun,
            kind: SkyAspectKind.greatestElongation,
            utc: peak,
            measuredDeg: _elongation(body, peak),
            orbDeg: greatestElongationOrbDeg,
          ),
        );
        previousPeak = peak;
      }
    }
  }

  aspects.sort((a, b) => a.utc.compareTo(b.utc));
  return List<SkyAspect>.unmodifiable(aspects);
}
