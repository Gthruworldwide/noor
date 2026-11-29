/// لوحة القبة السماوية التفاعلية.
///
/// ترسم تدرّج السماء حسب ارتفاع الشمس، أفقًا بإضاءة ناعمة واتجاهات،
/// قوس الكسوف، الشمس والقمر بطوره الحقيقي، كواكب بألوانها وهالاتها،
/// نجومًا متلألئة، وخطوط الكوكبات من أصول IAU المحلية.
///
/// كل الحسابات الفلكية تأتي من `SkyEngine` (Meeus/NASA) والكواكب من أصل IAU؛
/// لا توجد شبكة ولا أرقام مُخترعة.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../features/astronomy/engine/sky_engine.dart';
import '../design/sky_painters.dart';
import '../../models/sky_models.dart';
import 'celestial_body_model.dart';
import 'constellation_layer.dart';
import 'dome_projection.dart';
import 'planetarium_geometry.dart';
import 'sky_gradient.dart';

/// قوس الكسوف sampling step in degrees.
const double _kEclipticStepDeg = 10.0;

/// نجمة خلفية بموضع طبيعي داخل وحدة الدائرة، تُولَّد مرة واحدة فقط.
class _Star {
  const _Star(this.x, this.y, this.base);

  final double x;
  final double y;
  final double base;
}

final List<_Star> _fixedStars = _createFixedStars();

List<_Star> _createFixedStars() {
  final random = math.Random(20261129);
  return List<_Star>.generate(140, (_) {
    final angle = random.nextDouble() * math.pi * 2;
    final distance = math.sqrt(random.nextDouble());
    return _Star(
      math.cos(angle) * distance,
      math.sin(angle) * distance,
      random.nextDouble(),
    );
  }, growable: false);
}

class _CachedLabel {
  const _CachedLabel(this.offset, this.painter);

  final Offset offset;
  final TextPainter painter;
}

/// مفتاح يضمن إعادة حساب مسارات الكوكبات فقط عند تغيّر المعطيات البصرية.
class _ConstellationCacheKey {
  const _ConstellationCacheKey({
    required this.timeMicros,
    required this.latitude,
    required this.longitude,
    required this.size,
    required this.center,
    required this.radius,
    required this.scale,
    required this.translation,
    required this.headingDeg,
    required this.isArabic,
    required this.constellations,
  });

  final int timeMicros;
  final double latitude;
  final double longitude;
  final Size size;
  final Offset center;
  final double radius;
  final double scale;
  final Offset translation;
  final double? headingDeg;
  final bool isArabic;
  final List<ConstellationData> constellations;

  @override
  bool operator ==(Object other) =>
      other is _ConstellationCacheKey &&
      timeMicros == other.timeMicros &&
      latitude == other.latitude &&
      longitude == other.longitude &&
      size == other.size &&
      center == other.center &&
      radius == other.radius &&
      scale == other.scale &&
      translation == other.translation &&
      headingDeg == other.headingDeg &&
      isArabic == other.isArabic &&
      identical(constellations, other.constellations);

  @override
  int get hashCode => Object.hash(
    timeMicros,
    latitude,
    longitude,
    size,
    center,
    radius,
    scale,
    translation,
    headingDeg,
    isArabic,
    identityHashCode(constellations),
  );
}

class _CachedConstellationProjection {
  const _CachedConstellationProjection({
    required this.key,
    required this.paths,
    required this.labels,
  });

  final _ConstellationCacheKey key;
  final List<Path> paths;
  final List<_CachedLabel> labels;
}

class _EclipticCacheKey {
  const _EclipticCacheKey({
    required this.timeMicros,
    required this.latitude,
    required this.longitude,
    required this.size,
    required this.center,
    required this.radius,
    required this.scale,
    required this.translation,
    required this.headingDeg,
  });

  final int timeMicros;
  final double latitude;
  final double longitude;
  final Size size;
  final Offset center;
  final double radius;
  final double scale;
  final Offset translation;
  final double? headingDeg;

  @override
  bool operator ==(Object other) =>
      other is _EclipticCacheKey &&
      timeMicros == other.timeMicros &&
      latitude == other.latitude &&
      longitude == other.longitude &&
      size == other.size &&
      center == other.center &&
      radius == other.radius &&
      scale == other.scale &&
      translation == other.translation &&
      headingDeg == other.headingDeg;

  @override
  int get hashCode => Object.hash(
    timeMicros,
    latitude,
    longitude,
    size,
    center,
    radius,
    scale,
    translation,
    headingDeg,
  );
}

/// ذاكرة أحادية الإدخال: الإطار التالي يعيد استخدام نفس المسارات ما دام المفتاح ثابتًا.
_ConstellationCacheKey? _constellationCacheKey;
_CachedConstellationProjection? _constellationCache;
_EclipticCacheKey? _eclipticCacheKey;
Path? _cachedEclipticPath;

///لوحة القبة السماوية.
class SkyDomePainter extends CustomPainter {
  SkyDomePainter({
    required this.bodies,
    required this.sunAltitudeDeg,
    required this.time,
    required this.latitude,
    required this.longitude,
    required this.constellations,
    required this.isArabic,
    required this.projection,
    required this.twinkle,
    required this.twinklePhase,
    required this.moonIlluminationPercent,
    required this.moonWaxing,
    super.repaint,
    this.selectedBodyId,
  });

  final List<CelestialBody> bodies;
  final double sunAltitudeDeg;
  final DateTime time;
  final double latitude;
  final double longitude;
  final List<ConstellationData> constellations;
  final bool isArabic;
  final DomeProjection projection;

  /// يقرأ الرسام القيمة من هنا مباشرة، لذلك تكفي إعادة الرسم عبر [repaint]
  /// دون إعادة بناء شجرة الواجهة في كل إطار وميض.
  final ValueListenable<double> twinkle;

  /// قيمة الوميض اللحظية تُمرَّر من الشاشة حتى تتمكن [shouldRepaint]
  /// من اكتشاف إطار وميض جديد حتى لو كانت نسخة الرسام أُعيد بناؤها.
  final double twinklePhase;
  final double moonIlluminationPercent;
  final bool moonWaxing;
  final String? selectedBodyId;

  @override
  void paint(Canvas canvas, Size size) {
    final center = projection.center;
    final radius = projection.radius;
    if (radius <= 4) return;

    // 1) خلفية التدرّج (غير محوّلة) حسب ارتفاع الشمس.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = skyDomeGradient(sunAltitudeDeg: sunAltitudeDeg)
            .createShader(Offset.zero & size),
    );

    // 2) كل محتوى السماء داخل مصفوفة التحويل (سحب + تكبير + بوصلة حية).
    canvas.save();
    canvas.transform(projection.toCanvasMatrix().storage);

    _drawStars(canvas, center, radius);
    _drawConstellations(canvas, center, radius);
    _drawEcliptic(canvas, center, radius);
    _drawHorizon(canvas, center, radius);
    _drawBodies(canvas, center, radius);

    canvas.restore();
  }

  /// نجوم خلفية متلألئة بمواضع ثابتة مشتقة من بذرة (بلا شبكة).
  /// المواضع تُولَّد مرة واحدة في [_fixedStars]، ولا تتغير مع الإطارات.
  void _drawStars(Canvas canvas, Offset center, double radius) {
    final phase = twinkle.value;
    for (final star in _fixedStars) {
      final point = center + Offset(star.x * radius, star.y * radius);
      final base = star.base;
      final wave = (math.sin(phase * math.pi * 2 + base * 6.28) + 1) / 2;
      final alpha = 0.18 + wave * 0.55;
      final r = base > 0.86 ? 2.0 : (base > 0.6 ? 1.4 : 0.9);
      canvas.drawCircle(
        point,
        r,
        Paint()..color = const Color(0xFFEAF2FF).withValues(alpha: alpha),
      );
    }
  }

  /// تحويل RA/Dec إلى ارتفاع/سمت محليين في لحظة العرض.
  ({double alt, double az})? _horizontal(double raDeg, double decDeg) {
    final pos = GeocentricPosition(
      body: SkyBodyId.sun, // body محض وسم؛ ra/dec هما المهمان هنا.
      raDeg: raDeg,
      decDeg: decDeg,
      eclipticLongitudeDeg: 0,
      eclipticLatitudeDeg: 0,
      distanceKm: 0,
    );
    final h = SkyEngine.horizontalPosition(
      position: pos,
      utc: time.toUtc(),
      latitudeDeg: latitude,
      longitudeEastDeg: longitude,
      applyRefraction: false,
    );
    return (alt: h.trueAltitudeDeg, az: h.azimuthDeg);
  }

  /// حدود الكوكبات + تسمياتها من أصول IAU (خطوط خفيفة تتكيف مع التكبير).
  /// المسارات تُحسب مرة واحدة وتُخزَّن؛ إطارات الوميض تعيد استخدامها كما هي.
  void _drawConstellations(Canvas canvas, Offset center, double radius) {
    final key = _ConstellationCacheKey(
      timeMicros: time.toUtc().microsecondsSinceEpoch,
      latitude: latitude,
      longitude: longitude,
      size: projection.size,
      center: center,
      radius: radius,
      scale: projection.transform.scale,
      translation: projection.transform.translation,
      headingDeg: projection.headingDeg,
      isArabic: isArabic,
      constellations: constellations,
    );
    if (_constellationCacheKey != key || _constellationCache == null) {
      _constellationCache = _buildConstellationProjection(key);
      _constellationCacheKey = key;
    }
    final cache = _constellationCache!;

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = const Color(0xFF9FC4E8).withValues(alpha: 0.3);
    for (final path in cache.paths) {
      canvas.drawPath(path, linePaint);
    }
    for (final label in cache.labels) {
      label.painter.paint(
        canvas,
        label.offset -
            Offset(label.painter.width / 2, label.painter.height / 2),
      );
    }
  }

  _CachedConstellationProjection _buildConstellationProjection(
    _ConstellationCacheKey key,
  ) {
    final paths = <Path>[];
    final labels = <_CachedLabel>[];
    final labelStyle = TextStyle(
      color: const Color(0xFFA9C7E8).withValues(alpha: 0.82),
      fontSize: 10 + key.scale * 2,
    );
    for (final constellation in key.constellations) {
      // رسم حدود الكوكبة من IAU.
      for (final ring in constellation.rings) {
        final path = Path();
        var started = false;
        for (final p in ring.points) {
          final h = _horizontal(p.ra, p.dec);
          if (h == null || h.alt <= 0) {
            started = false;
            continue;
          }
          final point = horizontalToDome(
            altitudeDeg: h.alt,
            azimuthDeg: h.az,
            size: key.size,
            center: key.center,
            radius: key.radius,
          );
          if (point == null) {
            started = false;
            continue;
          }
          if (!started) {
            path.moveTo(point.offset.dx, point.offset.dy);
            started = true;
          } else {
            path.lineTo(point.offset.dx, point.offset.dy);
          }
        }
        paths.add(path);
      }

      // تسمية الكوكبة عند الموضع المقترح من IAU، وفوق الأفق فقط.
      final label = constellation.labelPosition;
      if (label == null) continue;
      final h = _horizontal(label.ra, label.dec);
      if (h == null || h.alt <= 6) continue;
      final point = horizontalToDome(
        altitudeDeg: h.alt,
        azimuthDeg: h.az,
        size: key.size,
        center: key.center,
        radius: key.radius,
      );
      if (point == null) continue;
      final painter = TextPainter(
        text: TextSpan(
          text: key.isArabic ? constellation.nameAr : constellation.nameLa,
          style: labelStyle,
        ),
        textDirection: key.isArabic ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      labels.add(_CachedLabel(point.offset, painter));
    }
    return _CachedConstellationProjection(
      key: key,
      paths: paths,
      labels: labels,
    );
  }

  /// قوس الكسوف (مسار الشمس والقمر) كما يظهر فوق الأفق الآن.
  /// يُعاد حسابه فقط عند تغيّر الوقت/الموقع/التحويل، لا مع كل إطار وميض.
  void _drawEcliptic(Canvas canvas, Offset center, double radius) {
    final key = _EclipticCacheKey(
      timeMicros: time.toUtc().microsecondsSinceEpoch,
      latitude: latitude,
      longitude: longitude,
      size: projection.size,
      center: center,
      radius: radius,
      scale: projection.transform.scale,
      translation: projection.transform.translation,
      headingDeg: projection.headingDeg,
    );
    if (_eclipticCacheKey != key || _cachedEclipticPath == null) {
      _cachedEclipticPath = _buildEclipticPath(key);
      _eclipticCacheKey = key;
    }
    canvas.drawPath(
      _cachedEclipticPath!,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFF0C674).withValues(alpha: 0.5),
    );
  }

  Path _buildEclipticPath(_EclipticCacheKey key) {
    final eps = eclipticObliquityDeg(time.toUtc());
    final points = eclipticPoints(
      startDeg: 0,
      endDeg: 360,
      stepDeg: _kEclipticStepDeg,
      obliquityDeg: eps,
    );
    final path = Path();
    var started = false;
    for (final p in points) {
      final h = _horizontal(p.raDeg, p.decDeg);
      if (h == null || h.alt <= 0) {
        started = false;
        continue;
      }
      final dome = horizontalToDome(
        altitudeDeg: h.alt,
        azimuthDeg: h.az,
        size: key.size,
        center: key.center,
        radius: key.radius,
      )?.offset;
      if (dome == null) {
        started = false;
        continue;
      }
      if (!started) {
        path.moveTo(dome.dx, dome.dy);
        started = true;
      } else {
        path.lineTo(dome.dx, dome.dy);
      }
    }
    return path;
  }

  /// خط الأفق مع مؤشرات الاتجاهات الرئيسية والفرعية وإضاءة ناعمة.
  void _drawHorizon(Canvas canvas, Offset center, double radius) {
    final glow = horizonGlowIntensity(sunAltitudeDeg);
    // إضاءة ناعمة عند الأفق.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = const Color(0xFFF0C674).withValues(alpha: 0.10 + glow * 0.18),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFE3B55A).withValues(alpha: 0.85),
    );
    // حلقات ارتفاع خفيفة (30° و 60°).
    for (final fraction in <double>[1 / 3, 2 / 3]) {
      canvas.drawCircle(
        center,
        radius * fraction,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0xFFA9C7E8).withValues(alpha: 0.16),
      );
    }
    // السمت.
    canvas.drawCircle(center, 3, Paint()..color = const Color(0xFFE3B55A));

    final directions = <({String ar, String en, double az})>[
      (ar: 'الشمال', en: 'N', az: 0),
      (ar: 'الشمال الشرقي', en: 'NE', az: 45),
      (ar: 'الشرق', en: 'E', az: 90),
      (ar: 'الجنوب الشرقي', en: 'SE', az: 135),
      (ar: 'الجنوب', en: 'S', az: 180),
      (ar: 'الجنوب الغربي', en: 'SW', az: 225),
      (ar: 'الغرب', en: 'W', az: 270),
      (ar: 'الشمال الغربي', en: 'NW', az: 315),
    ];
    for (final dir in directions) {
      final angle = dir.az * math.pi / 180.0;
      // إزاحة الاتجاهات قليلاً خارج الدائرة.
      final p =
          center +
          Offset(
            math.sin(angle) * (radius + 14),
            -math.cos(angle) * (radius + 14),
          );
      final text = isArabic ? dir.ar : dir.en;
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            color: Color(0xFFE3B55A),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      painter.paint(canvas, p - Offset(painter.width / 2, painter.height / 2));
    }
  }

  /// الأجرام: هالات حسب القدر، ألوان الكواكب، طور القمر، حلقات زحل.
  void _drawBodies(Canvas canvas, Offset center, double radius) {
    final placed = <Rect>[];
    final moon = bodies.where((b) => b.visual.id == 'moon').firstOrNull;
    for (final body in bodies) {
      final dome = horizontalToDome(
        altitudeDeg: body.altitudeDeg,
        azimuthDeg: body.azimuthDeg,
        size: projection.size,
        center: center,
        radius: radius,
      );
      if (dome == null) continue;
      final p = dome.offset;
      final mag = body.visual.apparentMagnitudeRef;
      // حجم الهالة يتناسب عكسيًا مع القدر (كلما قلّ القدر زاد السطوع).
      final haloRadius =
          _haloRadius(mag, body.visual.kind) * projection.transform.scale;
      final isSelected = body.visual.id == selectedBodyId;

      // هالة ناعمة متعددة الطبقات.
      canvas.drawCircle(
        p,
        haloRadius * 2.6,
        Paint()
          ..color = body.visual.color.withValues(alpha: 0.08)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawCircle(
        p,
        haloRadius * 1.6,
        Paint()
          ..color = body.visual.color.withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );

      if (body.visual.id == 'moon' && moon != null) {
        _drawMoon(canvas, p, haloRadius);
      } else {
        _drawPlanet(canvas, p, haloRadius, body.visual);
      }

      if (isSelected) {
        canvas.drawCircle(
          p,
          haloRadius * 2.0,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xFFE3B55A),
        );
      }

      // تسمية الجرم مع تجنّب التراكب.
      final label = isArabic ? body.visual.nameAr : body.visual.nameEn;
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: isSelected
                ? const Color(0xFFE3B55A)
                : const Color(0xFFEAF2FF),
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
          ),
        ),
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      final rect = _placeLabel(
        p + Offset(haloRadius + 5, -painter.height / 2),
        painter.size,
        placed,
        projection.size,
      );
      canvas.drawLine(
        p,
        rect.center,
        Paint()
          ..color = body.visual.color.withValues(alpha: 0.4)
          ..strokeWidth = 0.8,
      );
      painter.paint(canvas, rect.topLeft);
    }
  }

  double _haloRadius(double mag, SkyObjectKind kind) {
    return switch (kind) {
      SkyObjectKind.sun => 11.0,
      SkyObjectKind.moon => 8.0,
      SkyObjectKind.planet => (6.0 - mag).clamp(2.0, 9.0),
    };
  }

  void _drawPlanet(Canvas canvas, Offset p, double radius, BodyVisual visual) {
    canvas.drawCircle(p, radius, Paint()..color = visual.color);
    // لمعة صغيرة تعطي شكلًا كرويًا.
    canvas.drawCircle(
      p - Offset(radius * 0.3, radius * 0.3),
      radius * 0.35,
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );
    if (visual.rings) {
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(-0.4);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: radius * 2.8,
          height: radius * 0.9,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFE3D2A8).withValues(alpha: 0.9),
      );
      canvas.restore();
    }
  }

  void _drawMoon(Canvas canvas, Offset p, double radius) {
    final d = radius * 2;
    canvas.save();
    canvas.translate(p.dx - radius, p.dy - radius);
    SkyMoonPainter(
      illuminationPercent: moonIlluminationPercent,
      waxing: moonWaxing,
    ).paint(canvas, Size.square(d));
    canvas.restore();
  }

  Rect _placeLabel(
    Offset point,
    Size size,
    List<Rect> placed,
    Size canvasSize,
  ) {
    const edge = 4.0;
    var left = point.dx;
    var top = point.dy;
    if (left + size.width > canvasSize.width - edge) {
      left = point.dx - size.width - 10;
    }
    left = left.clamp(
      edge,
      math.max(edge, canvasSize.width - size.width - edge),
    );
    top = top.clamp(
      edge,
      math.max(edge, canvasSize.height - size.height - edge),
    );
    final rect = Rect.fromLTWH(left, top, size.width, size.height);
    if (placed.any((r) => r.overlaps(rect))) {
      top = (top + size.height + 6).clamp(
        edge,
        math.max(edge, canvasSize.height - size.height - edge),
      );
    }
    placed.add(rect);
    return rect;
  }

  @override
  bool shouldRepaint(covariant SkyDomePainter old) =>
      old.bodies != bodies ||
      (old.sunAltitudeDeg - sunAltitudeDeg).abs() > 0.01 ||
      old.time != time ||
      old.constellations != constellations ||
      old.isArabic != isArabic ||
      old.projection.transform.scale != projection.transform.scale ||
      old.projection.transform.translation !=
          projection.transform.translation ||
      old.projection.headingDeg != projection.headingDeg ||
      old.twinkle != twinkle ||
      (old.twinklePhase - twinklePhase).abs() > 0.001 ||
      (old.moonIlluminationPercent - moonIlluminationPercent).abs() > 0.01 ||
      old.selectedBodyId != selectedBodyId;
}
