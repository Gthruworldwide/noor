/// طبقة الكوكبات المستمدة من أصول IAU المرفقة مع التطبيق (بدون إنترنت).
///
/// تُقرأ حدود الكوكبات وأسماؤها من `assets/astronomy/` وتُلقَى مرة واحدة.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

/// رأس多边ف للكوكبة بالعرض/predescension (RA/Dec).
class ConstellationRing {
  const ConstellationRing(this.points);
  final List<({double ra, double dec})> points;
}

/// كوكبة واحدة مع حدودها واسمها وموضع التسمية المقترح.
class ConstellationData {
  const ConstellationData({
    required this.id,
    required this.nameAr,
    required this.nameLa,
    required this.rings,
    this.labelPosition,
    this.rank,
  });
  final String id;
  final String nameAr;
  final String nameLa;
  final List<ConstellationRing> rings;
  /// موضع التسمية المقترح من بيانات IAU: (ra, dec, fontSize).
  final ({double ra, double dec, double size})? labelPosition;
  final int? rank;
}

/// محمل للكوكبات من ملفات IAU GeoJSON-जैसे.
class ConstellationCatalogLoader {
  ConstellationCatalogLoader._();
  static const String _boundsAsset = 'assets/astronomy/iau_constellation_bounds.json';
  static const String _namesAsset = 'assets/astronomy/iau_constellation_names.json';

  /// يحمل جميع الكوكبات (88 متوقعة) من الأصول المحلية.
  static Future<List<ConstellationData>> load() async {
    final bounds = await rootBundle.loadString(_boundsAsset);
    final names = await rootBundle.loadString(_namesAsset);
    return _parse(bounds, names);
  }

  static List<ConstellationData> _parse(String boundsJson, String namesJson) {
    final bounds = jsonDecode(boundsJson) as Map<String, dynamic>;
    final names = jsonDecode(namesJson) as Map<String, dynamic>;

    final labels = <String, ({String latin, String arabic, List<double>? display})>{};
    for (final feature in (names['features'] as List<dynamic>? ?? const [])) {
      final map = feature as Map<String, dynamic>;
      final id = map['id'] as String?;
      if (id == null) continue;
      final props = map['properties'] as Map<String, dynamic>?;
      final display = (props?['display'] as List<dynamic>?)
          ?.whereType<num>()
          .map((e) => e.toDouble())
          .toList();
      labels[id] = (
        latin: _clean(props?['name'] as String? ?? id),
        arabic: _clean(props?['ar'] as String? ?? ''),
        display: display,
      );
    }

    final byId = <String, ConstellationData>{};
    for (final feature in (bounds['features'] as List<dynamic>? ?? const [])) {
      final map = feature as Map<String, dynamic>;
      final id = map['id'] as String?;
      if (id == null) continue;
      final geometry = map['geometry'] as Map<String, dynamic>?;
      final type = geometry?['type'] as String?;
      final raw = geometry?['coordinates'] as List<dynamic>?;
      if (type == null || raw == null) continue;

      final rings = <ConstellationRing>[];
      void addPolygon(List<dynamic> polygon) {
        for (final ring in polygon) {
          final pts = <({double ra, double dec})>[];
          for (final pair in (ring as List<dynamic>? ?? const [])) {
            final values = pair as List<dynamic>?;
            if (values == null || values.length < 2) continue;
            pts.add((ra: values[0].toDouble(), dec: values[1].toDouble()));
          }
          if (pts.length >= 3) rings.add(ConstellationRing(pts));
        }
      }

      switch (type) {
        case 'Polygon':
          addPolygon(raw);
          break;
        case 'MultiPolygon':
          for (final poly in raw) {
            addPolygon(poly as List<dynamic>);
          }
          break;
      }

      final label = labels[id];
      if (rings.isEmpty || label == null) continue;
      final props = map['properties'] as Map<String, dynamic>?;
      final rank = (props?['rank'] as num?)?.toInt();
      double? dispRa, dispDec, dispSize;
      if (label.display != null && label.display!.length >= 3) {
        dispRa = label.display![0];
        dispDec = label.display![1];
        dispSize = label.display![2];
      }
      byId[id] = ConstellationData(
        id: id,
        nameAr: label.arabic.isEmpty ? id : label.arabic,
        nameLa: label.latin.isEmpty ? id : label.latin,
        rings: rings,
        labelPosition: dispRa != null && dispDec != null && dispSize != null
            ? (ra: dispRa, dec: dispDec, size: dispSize)
            : null,
        rank: rank,
      );
    }
    // دمج Serpens (رأس وذنب) تحت رمز واحد ليبقى 88 كوكبة.
    final merged = <String, ConstellationData>{};
    for (final c in byId.values) {
      final existing = merged[c.id];
      merged[c.id] = existing == null
          ? c
          : ConstellationData(
              id: c.id,
              nameAr: c.nameAr,
              nameLa: c.nameLa,
              rings: <ConstellationRing>[
                ...existing.rings,
                ...c.rings,
              ],
              labelPosition: existing.labelPosition ?? c.labelPosition,
              rank: existing.rank ?? c.rank,
            );
    }
    return merged.values.toList(growable: false);
  }

  static String _clean(String? value) {
    return (value ?? '')
        .replaceAll('\u2007', ' ')
        .replaceAll('\u00a0', ' ')
        .replaceAll('\u202f', ' ')
        .trim();
  }
}

/// يُعيد الكوكبات التي يجب عرضها حسب مستوى التكبير.
/// كلما ازداد التكبير (zoom)، تظهر كوكبات أقل أهمية (rank أعلى).
List<ConstellationData> constellationsForZoom({
  required List<ConstellationData> all,
  required double zoom,
}) {
  // zoom: 1 = afast (显示 الكبار فقط)، 2+ = أقرب (عرض أكثر).
  final maxRank = switch (zoom.round().clamp(1, 4)) {
    1 => 2, // فقط الكوكبات الكبرى عند الابتعاد
    2 => 3,
    _ => 99,
  };
  return all
      .where((c) => (c.rank ?? 99) <= maxRank)
      .toList(growable: false);
}
