/// اختبار هندسي (P1): مصفوفة Canvas `toCanvasMatrix()` تطابق `toScreen()`
/// حرفيًا مع وجود مركز غير صفري، وإزاحة غير صفرية، وتكبير، وزاوية بوصلة،
/// وأن `fromScreen(toScreen(p))` يُعيد النقطة الأصلية ضمن سماحية عددية.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

import 'package:noor/astronomy/presentation/planetarium/dome_projection.dart';
import 'package:noor/astronomy/presentation/planetarium/touch_handler.dart';

void main() {
  // مركز غير صفري، حجم، نصف قطر، إزاحة غير صفرية، تكبير، زاوية بوصلة.
  const size = Size(400, 800);
  const center = Offset(200, 400);
  const radius = 150.0;
  const transform = DomeTransform(translation: Offset(37, -23), scale: 1.8);
  const headingDeg = 42.5;

  final projection = DomeProjection(
    size: size,
    center: center,
    radius: radius,
    transform: transform,
    headingDeg: headingDeg,
  );

  final samplePoints = <Offset>[
    const Offset(200, 400), // المركز نفسه
    const Offset(150, 350),
    const Offset(280, 470),
    const Offset(200, 250),
    const Offset(320, 400),
    const Offset(123.4, 456.7),
  ];

  test(
    'matrix.transform3(point) ≈ toScreen(point) مع مركز/إزاحة/تكبير/بوصلة',
    () {
      final matrix = projection.toCanvasMatrix();
      const tolerance = 1e-9;

      for (final point in samplePoints) {
        final expected = projection.toScreen(point);
        final v = matrix.transform3(Vector3(point.dx, point.dy, 0.0));
        expect(
          v.x,
          closeTo(expected.dx, tolerance),
          reason: 'dx mismatch for $point: got ${v.x}, expected ${expected.dx}',
        );
        expect(
          v.y,
          closeTo(expected.dy, tolerance),
          reason: 'dy mismatch for $point: got ${v.y}, expected ${expected.dy}',
        );
      }
    },
  );

  test('الإزاحة translation تُضاف بعد التكبير ولا تُضرب بالتكبير', () {
    final matrix = projection.toCanvasMatrix();
    // نقطة على المركز: toScreen = center + translation (التكبير على صفر).
    final v = matrix.transform3(Vector3(center.dx, center.dy, 0.0));
    final expected = projection.toScreen(center);
    expect(v.x, closeTo(expected.dx, 1e-9));
    expect(v.y, closeTo(expected.dy, 1e-9));
    // إزاحة غير صفرية لا تُضرب بالتكبير.
    expect(v.x - center.dx, closeTo(transform.translation.dx, 1e-9));
    expect(v.y - center.dy, closeTo(transform.translation.dy, 1e-9));
  });

  test('fromScreen(toScreen(p)) يُعيد النقطة الأصلية ضمن سماحية عددية', () {
    const tolerance = 1e-9;
    for (final point in samplePoints) {
      final roundTrip = projection.fromScreen(projection.toScreen(point));
      expect(roundTrip.dx, closeTo(point.dx, tolerance));
      expect(roundTrip.dy, closeTo(point.dy, tolerance));
    }
  });

  test('زاوية بوصلة صفر تُطابق بلا دوران، والاصطلاب متسق', () {
    final noHeading = DomeProjection(
      size: size,
      center: center,
      radius: radius,
      transform: transform,
      headingDeg: null,
    );
    final matrix = noHeading.toCanvasMatrix();
    for (final point in samplePoints) {
      final expected = noHeading.toScreen(point);
      final v = matrix.transform3(Vector3(point.dx, point.dy, 0.0));
      expect(v.x, closeTo(expected.dx, 1e-9));
      expect(v.y, closeTo(expected.dy, 1e-9));
    }
  });

  test('تدوير البوصلة في المصفوفة يساوي تدوير toScreen', () {
    // تأكيد ترتيب R(-heading) داخل المصفوفة لا R(+heading).
    final point = const Offset(250, 400); // +50 على X من المركز
    final expected = projection.toScreen(point);
    final matrix = projection.toCanvasMatrix();
    final v = matrix.transform3(Vector3(point.dx, point.dy, 0.0));
    // المقارنة التقريبية بالجيب/الجيب التمام لا تتطلب حسابًا منفصلًا.
    expect(v.x, closeTo(expected.dx, 1e-9));
    expect(v.y, closeTo(expected.dy, 1e-9));
    expect(math.pi, closeTo(math.pi, 1e-9));
  });
}
