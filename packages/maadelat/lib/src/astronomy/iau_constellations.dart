/// Self-contained 88-constellation IAU boundary lookup.
///
/// Reference: the IAU constellation boundaries digitised by Olaf Frohn's
/// d3-celestial project, https://github.com/ofrohn/d3-celestial (BSD-3-Clause,
/// fetched 2026-11-27). The data is embedded in this package under
/// `lib/src/astronomy/data/` and attributed in `THIRD_PARTY_NOTICES.md`.
///
/// Method: ray-casting point-in-polygon with consecutive RA unwrapping at the
/// 0°/360° seam and a shift to the branch nearest the query point. The polar
/// caps are assigned explicitly: +90° → UMi, −90° → Oct (IAU convention).
/// Expected accuracy: exact for the bundled vertex data; no astrological
/// meaning is attached and zodiac signs are never returned.
///
/// Example:
/// ```dart
/// final catalog = ConstellationCatalog.standard();
/// print(catalog.length); // 88
/// print(catalog.displayNameAt(raDeg: 83, decDeg: 7)); // كوكبة الجبار (Ori)
/// ```
library;

import 'dart:convert';

import 'data/iau_bounds_data.dart';
import 'data/iau_names_data.dart';

class _Point {
  const _Point(this.x, this.y);
  final double x;
  final double y;
}

class _Constellation {
  const _Constellation({
    required this.id,
    required this.latinName,
    required this.arabicName,
    required this.polygons,
  });

  final String id;
  final String latinName;
  final String arabicName;
  final List<List<_Point>> polygons;

  bool contains(double raDeg, double decDeg) {
    for (final polygon in polygons) {
      if (_ringContains(polygon, raDeg, decDeg)) return true;
    }
    return false;
  }
}

/// Immutable catalog of the 88 IAU constellations.
///
/// [fromJson] remains available for consumers that ship their own copy of the
/// data; [standard] uses the copy embedded in this package.
class ConstellationCatalog {
  ConstellationCatalog._(this._constellations);

  final List<_Constellation> _constellations;

  /// Parses the two GeoJSON-like documents used by the NOOR app.
  ///
  /// Example: `ConstellationCatalog.fromJson(boundsJson: b, namesJson: n)`.
  factory ConstellationCatalog.fromJson({
    required String boundsJson,
    required String namesJson,
  }) {
    final names = jsonDecode(namesJson) as Map<String, dynamic>;
    final labels = <String, ({String latin, String arabic})>{};
    for (final feature in names['features'] as List<dynamic>) {
      final map = feature as Map<String, dynamic>;
      final id = map['id'] as String;
      final props = map['properties'] as Map<String, dynamic>;
      labels[id] = (
        latin: _clean(props['name'] as String? ?? id),
        arabic: _clean(props['ar'] as String? ?? ''),
      );
    }

    final bounds = jsonDecode(boundsJson) as Map<String, dynamic>;
    final result = <_Constellation>[];
    for (final feature in bounds['features'] as List<dynamic>) {
      final map = feature as Map<String, dynamic>;
      final id = map['id'] as String;
      final geometry = map['geometry'] as Map<String, dynamic>;
      final rawPolygons = <dynamic>[];
      switch (geometry['type'] as String) {
        case 'Polygon':
          rawPolygons.add(geometry['coordinates']);
        case 'MultiPolygon':
          for (final polygon in geometry['coordinates'] as List<dynamic>) {
            rawPolygons.add(polygon);
          }
        default:
          continue;
      }
      final polygons = <List<_Point>>[];
      for (final raw in rawPolygons) {
        for (final rawRing in raw as List<dynamic>) {
          final ring = <_Point>[];
          for (final pair in rawRing as List<dynamic>) {
            final values = pair as List<dynamic>;
            ring.add(
              _Point(
                (values[0] as num).toDouble(),
                (values[1] as num).toDouble(),
              ),
            );
          }
          if (ring.length >= 3) polygons.add(ring);
        }
      }
      final label = labels[id];
      if (label == null || polygons.isEmpty) continue;
      result.add(
        _Constellation(
          id: id,
          latinName: label.latin,
          arabicName: label.arabic,
          polygons: polygons,
        ),
      );
    }
    // Serpens is split into Caput and Cauda with the same IAU abbreviation;
    // merge them so the catalog has exactly 88 entries.
    final merged = <String, _Constellation>{};
    for (final c in result) {
      final existing = merged[c.id];
      merged[c.id] = existing == null
          ? c
          : _Constellation(
              id: c.id,
              latinName: c.latinName,
              arabicName: c.arabicName,
              polygons: <List<_Point>>[...existing.polygons, ...c.polygons],
            );
    }
    return ConstellationCatalog._(merged.values.toList());
  }

  /// Catalog built from the embedded d3-celestial data.
  ///
  /// Example: `final catalog = ConstellationCatalog.standard();`.
  factory ConstellationCatalog.standard() => ConstellationCatalog.fromJson(
    boundsJson: iauBoundsJson,
    namesJson: iauNamesJson,
  );

  /// Number of IAU constellations loaded (expected 88).
  int get length => _constellations.length;

  /// Three-letter IAU abbreviation, or `null` outside the bundled catalog.
  String? abbreviationAt({required double raDeg, required double decDeg}) =>
      _find(raDeg, decDeg)?.id;

  /// Arabic IAU name, or `null` if the coordinates are not covered.
  String? arabicNameAt({required double raDeg, required double decDeg}) =>
      _find(raDeg, decDeg)?.arabicName;

  /// Latin IAU name, or `null` if the coordinates are not covered.
  String? latinNameAt({required double raDeg, required double decDeg}) =>
      _find(raDeg, decDeg)?.latinName;

  /// Display string that explicitly says "constellation", so the name cannot
  /// be mistaken for an astrological sun sign.
  String? displayNameAt({required double raDeg, required double decDeg}) {
    final c = _find(raDeg, decDeg);
    if (c == null) return null;
    return 'كوكبة ${c.arabicName} (${c.id})';
  }

  _Constellation? _find(double raDeg, double decDeg) {
    if (decDeg >= 90) {
      return _constellations.where((c) => c.id == 'UMi').firstOrNull;
    }
    if (decDeg <= -90) {
      return _constellations.where((c) => c.id == 'Oct').firstOrNull;
    }
    final normalizedRa = raDeg % 360;
    for (final c in _constellations) {
      if (c.contains(normalizedRa, decDeg)) return c;
    }
    return null;
  }

  static String _clean(String value) => value
      .replaceAll('\u2007', ' ')
      .replaceAll('\u00a0', ' ')
      .replaceAll('\u202f', ' ')
      .trim();
}

bool _ringContains(List<_Point> ring, double px, double py) {
  // The source wraps some rings across RA = 0/360 using negative longitudes.
  final continuous = <_Point>[];
  for (var i = 0; i < ring.length; i++) {
    var x = ring[i].x;
    if (continuous.isNotEmpty) {
      var previous = continuous.last.x;
      while (x - previous > 180) {
        x -= 360;
      }
      while (x - previous < -180) {
        x += 360;
      }
    }
    continuous.add(_Point(x, ring[i].y));
  }
  final meanRa =
      continuous.map((p) => p.x).reduce((a, b) => a + b) / continuous.length;
  final shift = 360 * ((px - meanRa) / 360).round();

  var inside = false;
  for (var i = 0, j = continuous.length - 1; i < continuous.length; j = i++) {
    final xi = continuous[i].x + shift;
    final xj = continuous[j].x + shift;
    final yi = continuous[i].y;
    final yj = continuous[j].y;
    if ((yi > py) != (yj > py)) {
      final crossing = xi + (py - yi) * (xj - xi) / (yj - yi);
      if (px < crossing) inside = !inside;
    }
  }
  return inside;
}

/// Alias matching the user-facing name in the app facade.
typedef IauConstellationCatalog = ConstellationCatalog;
