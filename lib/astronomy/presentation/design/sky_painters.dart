/// رسوم الفلك المشتركة: قرص القمر و curvature المسار اليومي.
/// كل الرسم بـ CustomPainter، بلا صور خارجية أو أصول مرخّصة.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/noor_theme.dart';
import '../../models/sky_models.dart';
import 'sky_palette.dart';

/// قرص قمري مرسوم من نسبة الإضاءة واتجاه الطور القادم من المحرك.
/// حدّ الظل هو قطع ناقص حقيقي، لا تدرّج لوني مخادع.
class SkyMoonPainter extends CustomPainter {
  SkyMoonPainter({required this.illuminationPercent, required this.waxing})
    : _fraction = (illuminationPercent / 100).clamp(0.0, 1.0).toDouble(),
      _dark = Paint()..color = SkyPalette.moonDark,
      _lit = Paint()..color = NoorColors.parchment,
      _rim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = SkyPalette.moonRim;

  final double illuminationPercent;
  final bool waxing;
  final double _fraction;
  final Paint _dark;
  final Paint _lit;
  final Paint _rim;

  static const int _samples = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 4;
    if (radius <= 0) return;

    canvas.drawCircle(center, radius, _dark);
    if (_fraction > 0.001 && _fraction < 0.999) {
      final terminator = radius * (1 - 2 * _fraction).abs();
      final direction = waxing ? 1.0 : -1.0;
      if (_fraction < 0.5) {
        canvas.drawPath(_crescent(center, radius, terminator, direction), _lit);
      } else {
        canvas.drawCircle(center, radius, _lit);
        canvas.drawPath(
          _crescent(center, radius, terminator, -direction),
          _dark,
        );
      }
    } else if (_fraction >= 0.999) {
      canvas.drawCircle(center, radius, _lit);
    }
    canvas.drawCircle(center, radius, _rim);
  }

  /// المساحة بين limb القرص والقطع الناقص للظل؛ [side] = 1 يمينًا و-1 يسارًا.
  Path _crescent(Offset center, double radius, double terminator, double side) {
    final path = Path();
    for (var i = 0; i <= _samples; i++) {
      final theta = -math.pi / 2 + math.pi * i / _samples;
      final point = Offset(
        center.dx + side * radius * math.cos(theta),
        center.dy + radius * math.sin(theta),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    for (var i = _samples; i >= 0; i--) {
      final theta = -math.pi / 2 + math.pi * i / _samples;
      path.lineTo(
        center.dx + side * terminator * math.cos(theta),
        center.dy + radius * math.sin(theta),
      );
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant SkyMoonPainter old) =>
      (_fraction - old._fraction).abs() > 0.0005 || waxing != old.waxing;
}

/// قوس يومي مبسّط: خط الأفق، مسار الشمس، ومؤشرات الشروق/الظهر/الغروب
/// ومؤشرات القمر اختياريًا. كل النسب محسوبة من أوقات اللقطة نفسها.
class SkyDayArcPainter extends CustomPainter {
  SkyDayArcPainter({
    required this.sunrise,
    required this.noon,
    required this.sunset,
    this.moonrise,
    this.moonset,
  }) : _horizon = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1.2
         ..color = SkyPalette.starDust.withValues(alpha: 0.4),
       _path = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 2.2
         ..color = SkyPalette.goldGlow.withValues(alpha: 1),
       _nightPath = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1.2
         ..color = SkyPalette.starDust.withValues(alpha: 0.5);

  /// نسب من 0 إلى 1 داخل اليوم المحلي؛ null تعني «لا يحدث هذا اليوم».
  final double? sunrise;
  final double? noon;
  final double? sunset;
  final double? moonrise;
  final double? moonset;
  final Paint _horizon;
  final Paint _path;
  final Paint _nightPath;

  static Offset _point(double t, Size size) {
    final base = size.height - 12;
    final control = Offset(size.width / 2, 12 - size.height * 0.32);
    final u = 1 - t;
    return Offset(
      u * u * 0 + 2 * u * t * control.dx + t * t * size.width,
      u * u * base + 2 * u * t * control.dy + t * t * base,
    );
  }

  void _segment(Canvas canvas, Size size, double from, double to, Paint paint) {
    if (to <= from) return;
    final path = Path();
    const steps = 32;
    for (var i = 0; i <= steps; i++) {
      final point = _point(from + (to - from) * i / steps, size);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  void _marker(Canvas canvas, Size size, double? t, Color color, double r) {
    if (t == null || t < 0 || t > 1) return;
    canvas.drawCircle(_point(t, size), r, Paint()..color = color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, size.height - 12),
      Offset(size.width, size.height - 12),
      _horizon,
    );
    _segment(canvas, size, 0, 1, _nightPath);
    if (sunrise != null && sunset != null && sunset! > sunrise!) {
      _segment(canvas, size, sunrise!, sunset!, _path);
    }
    _marker(canvas, size, sunrise, SkyPalette.goldGlow.withValues(alpha: 1), 5);
    _marker(canvas, size, noon, NoorColors.goldLight, 6);
    _marker(canvas, size, sunset, SkyPalette.goldGlow.withValues(alpha: 1), 5);
    _marker(canvas, size, moonrise, SkyPalette.evidenceScience, 4.5);
    _marker(canvas, size, moonset, SkyPalette.evidenceScience, 4.5);
  }

  @override
  bool shouldRepaint(covariant SkyDayArcPainter old) =>
      sunrise != old.sunrise ||
      noon != old.noon ||
      sunset != old.sunset ||
      moonrise != old.moonrise ||
      moonset != old.moonset;
}

/// لوحة ألوان الأنواع في ملف واحد؛ الشكل يتغيّر مع النوع أيضًا حتى لا يُعتمد
/// على اللون وحده.
Color skyEventColor(SkyEventCategory category) => switch (category) {
  SkyEventCategory.moonPhase => SkyPalette.eventPhase,
  SkyEventCategory.meteorShower => SkyPalette.eventMeteor,
  SkyEventCategory.eclipse => SkyPalette.eventEclipse,
  SkyEventCategory.conjunction => SkyPalette.eventConjunction,
  SkyEventCategory.observation => SkyPalette.evidenceScience,
  SkyEventCategory.season => SkyPalette.eventSeason,
  SkyEventCategory.planetPhenomenon => NoorColors.tealLight,
  SkyEventCategory.riseSet => SkyPalette.eventRiseSet,
};

/// علامة رأسية صغيرة على الخط الزمني; لكل نوع شكل مختلف.
class SkyEventMarkerPainter extends CustomPainter {
  SkyEventMarkerPainter({required this.category})
    : _fill = Paint()..color = skyEventColor(category),
      _line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = skyEventColor(category);

  final SkyEventCategory category;
  final Paint _fill;
  final Paint _line;

  static const int _samples = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 2;
    if (radius <= 0) return;
    switch (category) {
      case SkyEventCategory.moonPhase:
        canvas.drawCircle(center, radius, _fill);
        canvas.drawCircle(
          center + Offset(radius * 0.5, 0),
          radius,
          _fill..color = SkyPalette.moonDark,
        );
        _fill.color = skyEventColor(category);
        break;
      case SkyEventCategory.meteorShower:
        final path = Path()
          ..moveTo(center.dx - radius, center.dy + radius * 0.7)
          ..lineTo(center.dx + radius, center.dy - radius * 0.7)
          ..lineTo(center.dx + radius * 0.4, center.dy - radius * 0.7)
          ..close();
        canvas.drawPath(path, _fill);
        canvas.drawCircle(
          center + Offset(radius * 0.7, -radius * 0.6),
          1.6,
          _fill,
        );
        break;
      case SkyEventCategory.eclipse:
        canvas.drawCircle(center, radius, _line);
        canvas.drawCircle(
          center + Offset(radius * 0.55, 0),
          radius * 0.8,
          _fill,
        );
        break;
      case SkyEventCategory.conjunction:
        canvas.drawCircle(
          center - Offset(radius * 0.45, 0),
          radius * 0.55,
          _fill,
        );
        canvas.drawCircle(
          center + Offset(radius * 0.45, 0),
          radius * 0.55,
          _fill,
        );
        break;
      case SkyEventCategory.observation:
        canvas.drawCircle(center, radius * 0.65, _fill);
        break;
      case SkyEventCategory.season:
        final path = Path()
          ..moveTo(center.dx, center.dy - radius)
          ..lineTo(center.dx + radius, center.dy)
          ..lineTo(center.dx, center.dy + radius)
          ..lineTo(center.dx - radius, center.dy)
          ..close();
        canvas.drawPath(path, _fill);
        break;
      case SkyEventCategory.planetPhenomenon:
        canvas.drawCircle(center, radius * 0.6, _fill);
        canvas.drawCircle(center + Offset(0, -radius * 0.75), 1.5, _fill);
        break;
      case SkyEventCategory.riseSet:
        final path = Path();
        for (var i = 0; i <= _samples; i++) {
          final t = i / _samples;
          final point = Offset(
            center.dx - radius + 2 * radius * t,
            center.dy + radius * 0.5 - radius * math.sin(math.pi * t),
          );
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        canvas.drawPath(path, _line);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant SkyEventMarkerPainter old) =>
      old.category != category;
}

/// الخط الرأسي للجدول الزمني مع عقدة في أعلى كل حدث.
class SkyTimelineRailPainter extends CustomPainter {
  SkyTimelineRailPainter({required this.category, required this.isLast})
    : _line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = skyEventColor(category).withValues(alpha: 0.45),
      _node = Paint()..color = skyEventColor(category);

  final SkyEventCategory category;
  final bool isLast;
  final Paint _line;
  final Paint _node;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    if (!isLast) {
      canvas.drawLine(Offset(x, 18), Offset(x, size.height), _line);
    }
    canvas.drawCircle(Offset(x, 14), 5, _node);
  }

  @override
  bool shouldRepaint(covariant SkyTimelineRailPainter old) =>
      old.category != category || old.isLast != isLast;
}

/// رسم تفصيلي داخل نافذة الحدث: أفق، نجوم ثابتة، ورمز النوع نفسه.
class SkyEventDetailPainter extends CustomPainter {
  SkyEventDetailPainter({required this.category})
    : _horizon = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = SkyPalette.starDust.withValues(alpha: 0.5),
      _stars = Paint()..color = SkyPalette.starDust.withValues(alpha: 0.8);

  final SkyEventCategory category;
  final Paint _horizon;
  final Paint _stars;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, size.height * 0.78),
      Offset(size.width, size.height * 0.78),
      _horizon,
    );
    for (var i = 0; i < 9; i++) {
      final dx = size.width * ((i * 37) % 91) / 100;
      final dy = size.height * ((i * 23) % 57) / 100;
      canvas.drawCircle(Offset(dx, dy), i % 3 == 0 ? 1.8 : 1.1, _stars);
    }
    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.78),
      math.min(size.width, size.height) * 0.22,
      Paint()..color = skyEventColor(category).withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant SkyEventDetailPainter old) =>
      old.category != category;
}
