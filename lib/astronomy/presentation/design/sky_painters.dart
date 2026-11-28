/// رسوم الفلك المشتركة: قرص القمر و curvature المسار اليومي.
/// كل الرسم بـ CustomPainter، بلا صور خارجية أو أصول مرخّصة.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/noor_theme.dart';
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
