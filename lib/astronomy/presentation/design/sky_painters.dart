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

/// ختم توضيحي لموضع الشمس أو القمر داخل حدود كوكبة IAU. النجوم مرسومة،
/// والقرص القمري يأخذ شكله من نفس بيانات الطور؛ لا يُعرض أي برج تنجيمي هنا.
class SkyConstellationStampPainter extends CustomPainter {
  SkyConstellationStampPainter({
    required this.isMoon,
    required this.illuminationPercent,
    required this.waxing,
  }) : _stars = Paint()..color = SkyPalette.starDust.withValues(alpha: 0.75),
       _sun = Paint()..color = NoorColors.goldLight,
       _sunRays = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1.6
         ..color = SkyPalette.eventRiseSet,
       _moon = SkyMoonPainter(
         illuminationPercent: illuminationPercent,
         waxing: waxing,
       );

  final bool isMoon;
  final double illuminationPercent;
  final bool waxing;
  final Paint _stars;
  final Paint _sun;
  final Paint _sunRays;
  final SkyMoonPainter _moon;

  static const List<Offset> _starPoints = <Offset>[
    Offset(0.18, 0.24),
    Offset(0.78, 0.18),
    Offset(0.28, 0.76),
    Offset(0.84, 0.68),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final point in _starPoints) {
      canvas.drawCircle(
        Offset(point.dx * size.width, point.dy * size.height),
        1.6,
        _stars,
      );
    }
    final center = size.center(Offset.zero);
    if (isMoon) {
      final diameter = math.min(size.width, size.height) * 0.72;
      canvas.save();
      canvas.translate(center.dx - diameter / 2, center.dy - diameter / 2);
      _moon.paint(canvas, Size.square(diameter));
      canvas.restore();
      return;
    }
    canvas.drawCircle(center, math.min(size.width, size.height) * 0.17, _sun);
    for (var ray = 0; ray < 8; ray++) {
      final angle = ray * math.pi / 4;
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * size.width * 0.21,
        center + Offset(math.cos(angle), math.sin(angle)) * size.width * 0.29,
        _sunRays,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SkyConstellationStampPainter old) =>
      old.isMoon != isMoon ||
      (old.illuminationPercent - illuminationPercent).abs() > 0.0005 ||
      old.waxing != waxing;
}

/// عجلة التقويم القبطي: اثنا عشر شهرًا في ثلاثة فصول، والأيام النسيئة نقاط،
/// ودورة سوتيس قوس داخلي. لا تضيف العجلة أي تنبؤ؛ كل الأرقام من المحرك.
class SkyCalendarWheelPainter extends CustomPainter {
  SkyCalendarWheelPainter({
    required this.currentMonth,
    required this.seasonIndex,
    required this.sothicProgress,
    required List<String> monthLabels,
  }) : assert(currentMonth >= 1 && currentMonth <= 13),
       assert(seasonIndex >= 0 && seasonIndex <= 3),
       _labels = List<String>.unmodifiable(monthLabels),
       _ring = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1.4
         ..color = SkyPalette.starDust.withValues(alpha: 0.55),
       _highlight = Paint()
         ..color = SkyPalette.evidenceHistory.withValues(alpha: 0.22),
       _inner = Paint()..color = SkyPalette.nightStart,
       _progress = Paint()
         ..style = PaintingStyle.stroke
         ..strokeCap = StrokeCap.round
         ..strokeWidth = 6
         ..color = SkyPalette.evidenceScience,
       _node = Paint()..color = NoorColors.goldLight,
       _epagomenal = Paint()..color = SkyPalette.evidenceHistory,
       _seasonHighlight = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 3
         ..color = NoorColors.goldLight.withValues(alpha: 0.75),
       _seasonPaints = List<Paint>.generate(4, (index) {
         return Paint()
           ..style = PaintingStyle.stroke
           ..strokeWidth = 13
           ..color = _seasonColors[index];
       }),
       _labelPainters = List<TextPainter>.generate(monthLabels.length, (index) {
         return TextPainter(
           text: TextSpan(
             text: monthLabels[index],
             style: const TextStyle(
               fontFamily: NoorText.uiFont,
               color: NoorColors.sand,
               fontSize: 11,
               fontWeight: FontWeight.w700,
             ),
           ),
           textAlign: TextAlign.center,
           textDirection: TextDirection.rtl,
         );
       });

  final int currentMonth;
  final int seasonIndex;
  final double sothicProgress;
  final List<String> _labels;
  final Paint _ring;
  final Paint _highlight;
  final Paint _inner;
  final Paint _progress;
  final Paint _node;
  final Paint _epagomenal;
  final Paint _seasonHighlight;
  final List<Paint> _seasonPaints;
  final List<TextPainter> _labelPainters;

  static const List<Color> _seasonColors = <Color>[
    SkyPalette.eventSeason,
    SkyPalette.evidenceScience,
    SkyPalette.eventRiseSet,
    SkyPalette.evidenceHistory,
  ];

  static const double _months = 12;

  /// ألوان الفصول الأربعة كما تُرسم في العجلة؛ تُستخدم أيضًا في المفتاح النصي.
  static Color seasonColor(int index) => _seasonColors[index.clamp(0, 3)];

  static Path _sector(
    Offset center,
    double inner,
    double outer,
    double start,
    double end,
  ) {
    return Path()
      ..moveTo(
        center.dx + inner * math.cos(start),
        center.dy + inner * math.sin(start),
      )
      ..lineTo(
        center.dx + outer * math.cos(start),
        center.dy + outer * math.sin(start),
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: outer),
        start,
        end - start,
        false,
      )
      ..lineTo(
        center.dx + inner * math.cos(end),
        center.dy + inner * math.sin(end),
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: inner),
        end,
        start - end,
        false,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 10;
    if (radius <= 0) return;

    final step = math.pi * 2 / _months;
    canvas.drawCircle(center, radius, _ring);

    final season = seasonIndex.clamp(0, 3);
    final seasonStart = -math.pi / 2 + season * 4 * step;
    final seasonEnd = season == 3
        ? seasonStart + step * 0.55
        : seasonStart + 4 * step;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.99),
      seasonStart,
      seasonEnd - seasonStart,
      false,
      _seasonHighlight,
    );

    for (var month = 1; month <= 12; month++) {
      final start = -math.pi / 2 + (month - 1) * step + 0.025;
      final end = -math.pi / 2 + month * step - 0.025;
      final season = ((month - 1) ~/ 4).clamp(0, 3);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.86),
        start,
        end - start,
        false,
        _seasonPaints[season],
      );
      if (month == currentMonth) {
        canvas.drawPath(
          _sector(center, radius * 0.52, radius * 0.98, start, end),
          _highlight,
        );
      }
      if (month - 1 < _labelPainters.length) {
        final painter = _labelPainters[month - 1]
          ..layout(maxWidth: radius * 0.8);
        final angle = (start + end) / 2;
        painter.paint(
          canvas,
          Offset(
            center.dx + math.cos(angle) * radius * 0.76 - painter.width / 2,
            center.dy + math.sin(angle) * radius * 0.76 - painter.height / 2,
          ),
        );
      }
    }

    for (var day = 0; day < 5; day++) {
      final angle = -math.pi / 2 + day * 0.035;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.63,
        currentMonth == 13 ? 3.4 : 2.4,
        _epagomenal,
      );
    }

    canvas.drawCircle(center, radius * 0.44, _inner);
    final progress = sothicProgress.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.32),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      _progress,
    );
    canvas.drawCircle(center, 4, _node);
  }

  @override
  bool shouldRepaint(covariant SkyCalendarWheelPainter old) =>
      old.currentMonth != currentMonth ||
      old.seasonIndex != seasonIndex ||
      (old.sothicProgress - sothicProgress).abs() > 0.0001 ||
      old._labels.join('|') != _labels.join('|');
}

/// شريط زمني أفقي لطلوع الشعرى الفجري التقديري؛ بلا علامة إطلاقًا إذا لم
/// يُرجع المحرك تقديرًا، حتى لا نخترع موعدًا للرؤية.
class SkySiriusTimelinePainter extends CustomPainter {
  SkySiriusTimelinePainter({required this.progress, required this.hasEstimate})
    : _line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = SkyPalette.starDust.withValues(alpha: 0.55),
      _tick = Paint()..color = SkyPalette.starDust.withValues(alpha: 0.7),
      _halo = Paint()
        ..color = SkyPalette.evidenceHistory.withValues(alpha: 0.22),
      _star = Paint()..color = NoorColors.goldLight,
      _starOutline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = NoorColors.goldLight;

  /// موضع اليوم داخل السنة من 0 إلى 1، أو null عند غياب التقدير.
  final double? progress;
  final bool hasEstimate;
  final Paint _line;
  final Paint _tick;
  final Paint _halo;
  final Paint _star;
  final Paint _starOutline;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 12.0;
    final y = size.height * 0.58;
    final left = inset;
    final right = size.width - inset;
    if (right <= left) return;

    canvas.drawLine(Offset(left, y), Offset(right, y), _line);
    for (var tick = 0; tick < 12; tick++) {
      final x = left + (right - left) * tick / 11;
      canvas.drawCircle(Offset(x, y), tick % 3 == 0 ? 2.6 : 1.6, _tick);
    }

    final value = progress;
    if (value == null || !hasEstimate) {
      canvas.drawLine(
        Offset((left + right) / 2 - 8, y - 6),
        Offset((left + right) / 2 + 8, y + 6),
        _tick,
      );
      return;
    }
    final x = left + (right - left) * value.clamp(0.0, 1.0);
    canvas.drawCircle(Offset(x, y), 12, _halo);
    canvas.drawCircle(Offset(x, y), 4.2, _star);
    final path = Path()
      ..moveTo(x, y - 12)
      ..lineTo(x + 3, y - 3)
      ..lineTo(x + 12, y)
      ..lineTo(x + 3, y + 3)
      ..lineTo(x, y + 12)
      ..lineTo(x - 3, y + 3)
      ..lineTo(x - 12, y)
      ..lineTo(x - 3, y - 3)
      ..close();
    canvas.drawPath(path, _starOutline);
  }

  @override
  bool shouldRepaint(covariant SkySiriusTimelinePainter old) =>
      old.hasEstimate != hasEstimate || old.progress != progress;
}
