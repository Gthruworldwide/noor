/// Great-circle qibla bearing and distance to the Kaaba.
///
/// This module deliberately does **not** compute prayer times; those are
/// provided by `adhan_dart` in the application. It supplies only the spherical
/// geometry that is not covered there: initial bearing and great-circle
/// distance.
///
/// Reference: https://en.wikipedia.org/wiki/Qibla (great-circle method,
/// spherical-trigonometry formula, Kaaba coordinates 21.422478° N /
/// 39.825183° E, worked Yogyakarta example ≈295°, modern Cairo ≈135° and
/// Medina distance ≈338 km; read 2026-11-28).
///
/// Equation with `Δλ = λ_Kaaba − λ_observer`:
/// `q = atan2(sin Δλ, cos φ · tan φ_Kaaba − sin φ · cos Δλ)`, normalized to
/// `[0°, 360°)` clockwise from true north. Distance uses the haversine formula
/// with mean Earth radius 6371.0088 km.
///
/// Expected accuracy: about 0.001° and 0.01 km for double inputs on a sphere;
/// the ellipsoidal correction is smaller than typical mosque setting-out error
/// and is not applied here. This is geometry, not a religious ruling.
///
/// Example:
/// ```dart
/// final cairo = qiblaResult(latitudeDeg: 30.0444, longitudeDeg: 31.2357);
/// print(cairo.bearingDeg); // about 135
/// ```
library;

import 'dart:math' as math;

/// Kaaba latitude in degrees north, as used by the published worked example.
const double kaabaLatitudeDeg = 21.422478;

/// Kaaba longitude in degrees east, as used by the published worked example.
const double kaabaLongitudeDeg = 39.825183;

/// Mean Earth radius in kilometres used by the haversine helper.
const double meanEarthRadiusKm = 6371.0088;

/// Initial great-circle bearing from true north, in `[0°, 360°)`.
///
/// Throws for latitudes outside `[-90°, 90°]` or longitudes outside
/// `[-180°, 180°]`. Example: `qiblaBearingDeg(30.0444, 31.2357) ≈ 135`.
double qiblaBearingDeg(double latitudeDeg, double longitudeDeg) {
  _validate(latitudeDeg, longitudeDeg);
  final phi = latitudeDeg * math.pi / 180;
  final deltaLambda = (kaabaLongitudeDeg - longitudeDeg) * math.pi / 180;
  final phiKaaba = kaabaLatitudeDeg * math.pi / 180;
  final numerator = math.sin(deltaLambda);
  final denominator =
      math.cos(phi) * math.tan(phiKaaba) -
      math.sin(phi) * math.cos(deltaLambda);
  final radians = math.atan2(numerator, denominator);
  return (radians * 180 / math.pi + 360) % 360;
}

/// Great-circle surface distance to the Kaaba in kilometres.
///
/// Uses the haversine formula and [meanEarthRadiusKm]. Example:
/// `distanceToKaabaKm(24.4709, 39.6111) ≈ 338` for Medina.
double distanceToKaabaKm(double latitudeDeg, double longitudeDeg) {
  _validate(latitudeDeg, longitudeDeg);
  final phi = latitudeDeg * math.pi / 180;
  final phiKaaba = kaabaLatitudeDeg * math.pi / 180;
  final deltaPhi = phiKaaba - phi;
  final deltaLambda = (kaabaLongitudeDeg - longitudeDeg) * math.pi / 180;
  final h =
      math.pow(math.sin(deltaPhi / 2), 2) +
      math.cos(phi) *
          math.cos(phiKaaba) *
          math.pow(math.sin(deltaLambda / 2), 2);
  final centralAngle = 2 * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  return meanEarthRadiusKm * centralAngle;
}

/// Bearing and distance with their reference attached.
class QiblaResult {
  /// Creates a result from validated observer coordinates.
  const QiblaResult({
    required this.latitudeDeg,
    required this.longitudeDeg,
    required this.bearingDeg,
    required this.distanceKm,
  });

  /// Observer latitude in degrees north.
  final double latitudeDeg;

  /// Observer longitude in degrees east.
  final double longitudeDeg;

  /// Initial great-circle bearing in degrees clockwise from true north.
  final double bearingDeg;

  /// Great-circle distance to the Kaaba in kilometres.
  final double distanceKm;

  /// Source of the formula and worked examples.
  String get reference => 'https://en.wikipedia.org/wiki/Qibla';

  /// Plain-data representation suitable for a deterministic result table.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'latitudeDeg': latitudeDeg,
    'longitudeDeg': longitudeDeg,
    'bearingDeg': bearingDeg,
    'distanceKm': distanceKm,
    'reference': reference,
  };
}

/// Computes [qiblaBearingDeg] and [distanceToKaabaKm] together.
QiblaResult qiblaResult({
  required double latitudeDeg,
  required double longitudeDeg,
}) {
  return QiblaResult(
    latitudeDeg: latitudeDeg,
    longitudeDeg: longitudeDeg,
    bearingDeg: qiblaBearingDeg(latitudeDeg, longitudeDeg),
    distanceKm: distanceToKaabaKm(latitudeDeg, longitudeDeg),
  );
}

void _validate(double latitudeDeg, double longitudeDeg) {
  if (!latitudeDeg.isFinite || latitudeDeg < -90 || latitudeDeg > 90) {
    throw ArgumentError.value(latitudeDeg, 'latitudeDeg', 'Must be -90..90');
  }
  if (!longitudeDeg.isFinite || longitudeDeg < -180 || longitudeDeg > 180) {
    throw ArgumentError.value(
      longitudeDeg,
      'longitudeDeg',
      'Must be -180..180',
    );
  }
}
