/// تحويل إحداثيات القبة إلى إحداثيات الشاشة والعكس.
/// تُستخدم نفس المعادلة في الرسام وفي اكتشاف اللمس لضمان التطابق.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'planetarium_geometry.dart';
import 'touch_handler.dart';

class DomeProjection {
  DomeProjection({
    required this.size,
    required this.center,
    required this.radius,
    required this.transform,
    required this.headingDeg,
  });

  final Size size;
  final Offset center;
  final double radius;
  final DomeTransform transform;

  /// اتجاه البوصلة الحي بالدرجات (0 = شمال)، أو null في الوضع اليدوي.
  final double? headingDeg;

  static Offset _rotate(Offset p, double radians) {
    final c = math.cos(radians);
    final s = math.sin(radians);
    return Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);
  }

  /// من إحداثيات القبة (غير المحوّلة) إلى إحداثيات الشاشة النهائية.
  Offset toScreen(Offset domeOffset) {
    var p = domeOffset - center;
    if (headingDeg != null) p = _rotate(p, -headingDeg! * math.pi / 180.0);
    p = p * transform.scale;
    p = p + transform.translation;
    return p + center;
  }

  /// من إحداثيات الشاشة إلى إحداثيات القبة (غير المحوّلة).
  Offset fromScreen(Offset screenOffset) {
    var p = screenOffset - center;
    p = p - transform.translation;
    p = p / transform.scale;
    if (headingDeg != null) p = _rotate(p, headingDeg! * math.pi / 180.0);
    return p + center;
  }

  /// مصفوفة التحويل المكافئة حرفيًا لتطبيقها على Canvas.
  ///
  /// تطابق [toScreen] بالضبط: `T(center) * T(translation) * S * R(-heading) *
  /// T(-center)`. مع اصطلاب مصفوفات `Matrix4` (التطبيق الأيمن أولًا على متجه
  /// العمود)، الإزاحة `translation` تُضاف بعد التكبير ولا تُضرب بالتكبير، ولا
  /// تقع داخل `S`. النتيجة: `matrix.transform3(point) ≈ toScreen(point)`.
  Matrix4 toCanvasMatrix() {
    final matrix = Matrix4.identity();
    matrix.multiply(Matrix4.translationValues(center.dx, center.dy, 0));
    matrix.multiply(
      Matrix4.translationValues(
        transform.translation.dx,
        transform.translation.dy,
        0,
      ),
    );
    matrix.multiply(
      Matrix4.diagonal3Values(transform.scale, transform.scale, 1.0),
    );
    matrix.multiply(
      Matrix4.rotationZ(
        headingDeg != null ? -headingDeg! * math.pi / 180.0 : 0.0,
      ),
    );
    matrix.multiply(Matrix4.translationValues(-center.dx, -center.dy, 0));
    return matrix;
  }
}

/// يختار أقرب جرم لنقطة لمس على الشاشة باستخدام نفس تحويل الرسم تمامًا.
/// tolerancePx ثابت بالبكسل على الشاشة ويُحوَّل تلقائيًا حسب التكبير.
int? pickNearestBodyIndex({
  required Offset screenPoint,
  required DomeProjection projection,
  required List<({double altitudeDeg, double azimuthDeg})> bodies,
  required Size size,
  required Offset center,
  required double radius,
  double tolerancePx = 28.0,
}) {
  final domePoint = projection.fromScreen(screenPoint);
  final toleranceDome = tolerancePx / math.max(projection.transform.scale, 0.1);
  int? bestIndex;
  var bestDistance = toleranceDome;
  for (var i = 0; i < bodies.length; i++) {
    final b = bodies[i];
    final o = horizontalToDome(
      altitudeDeg: b.altitudeDeg,
      azimuthDeg: b.azimuthDeg,
      size: size,
      center: center,
      radius: radius,
    )?.offset;
    if (o == null) continue;
    final distance = (o - domePoint).distance;
    if (distance < bestDistance) {
      bestDistance = distance;
      bestIndex = i;
    }
  }
  return bestIndex;
}
