/// خريطة سماء بمنظور السمت (zenithal): الأفق دائرة، والمركز السمت،
/// والسمت من الشمال باتجاه الشرق. تُستخدم قيم الارتفاع والسمت القادمة من
/// المحرك كما هي؛ ولا يُضاف أي تفسير غير فلكي. لكل جرم بديل لمسي بارتفاع ٤٨.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/noor_theme.dart';
import '../domain/visibility.dart';
import '../models/sky_models.dart';
import 'design/sky_design.dart';
import 'design/sky_numbers.dart';
import 'design/sky_palette.dart';

String _dateAr(DateTime local) => SkyNumerals.digits(
  '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}',
);

/// يُستدعى عند تحريك شريط الوقت؛ الحساب يبقى في المحرك ولا يُعاد تعريفه هنا.
typedef SkyPositionsForTime = List<SkyPosition> Function(DateTime atLocal);

class SkyMap extends StatefulWidget {
  const SkyMap({
    super.key,
    required this.positions,
    this.sunAltitudeDeg,
    this.titleAr = 'خريطة السماء',
    this.observingAtLocal,
    this.positionsAt,
  });

  final List<SkyPosition> positions;
  final double? sunAltitudeDeg;
  final String titleAr;
  final DateTime? observingAtLocal;
  final SkyPositionsForTime? positionsAt;

  @override
  State<SkyMap> createState() => _SkyMapState();
}

class _SkyMapState extends State<SkyMap> {
  late DateTime _baseTime;
  late DateTime _shownTime;
  late List<SkyPosition> _shown;
  late double? _shownSunAltitude;
  String? _selectedId;
  String? _scrubError;

  bool get _canScrub => widget.positionsAt != null;

  int get _offsetMinutes => _shownTime.difference(_baseTime).inMinutes;

  static double? _sunAltitudeOf(List<SkyPosition> positions) => positions
      .where((p) => p.id == 'sun')
      .map((p) => p.altitudeDeg)
      .firstOrNull;

  @override
  void initState() {
    super.initState();
    _baseTime = widget.observingAtLocal ?? DateTime.now();
    _shownTime = _baseTime;
    _shown = widget.positions;
    _shownSunAltitude = widget.sunAltitudeDeg ?? _sunAltitudeOf(_shown);
  }

  @override
  void didUpdateWidget(covariant SkyMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.positions != oldWidget.positions ||
        widget.sunAltitudeDeg != oldWidget.sunAltitudeDeg ||
        widget.observingAtLocal != oldWidget.observingAtLocal) {
      _baseTime = widget.observingAtLocal ?? DateTime.now();
      _shownTime = _baseTime;
      _shown = widget.positions;
      _shownSunAltitude = widget.sunAltitudeDeg ?? _sunAltitudeOf(_shown);
      _scrubError = null;
    }
  }

  SkyPosition? get _selected {
    for (final p in _shown) {
      if (p.id == _selectedId) return p;
    }
    return null;
  }

  void _selectNear(Offset tap, Size size, bool horizontal) {
    SkyPosition? best;
    var bestDistance = 30.0;
    for (final p in _shown) {
      final offset = SkyMapPainter.offsetFor(p, size, horizontal: horizontal);
      if (offset == null) continue;
      final distance = (offset - tap).distance;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = p;
      }
    }
    if (best != null) _openDetails(best);
  }

  void _applyTime(DateTime time) {
    var next = _shown;
    String? error;
    if (_canScrub) {
      try {
        next = widget.positionsAt!(time);
      } on Object {
        error = 'تعذّر حساب المواضع لهذا الوقت؛ عُرضت اللقطة السابقة.';
      }
    }
    setState(() {
      _shownTime = time;
      if (error == null) _shown = next;
      _shownSunAltitude = _sunAltitudeOf(_shown) ?? widget.sunAltitudeDeg;
      _scrubError = error;
    });
  }

  void _scrub(double minutes) {
    _applyTime(_baseTime.add(Duration(minutes: minutes.round())));
  }

  void _resetNow() {
    final now = DateTime.now();
    _baseTime = now;
    _applyTime(now);
  }

  void _openDetails(SkyPosition position) {
    setState(() => _selectedId = position.id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SkyPalette.nightEnd,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(skyRadius)),
      ),
      builder: (context) => _ObjectSheet(
        position: position,
        sunAltitudeDeg: _shownSunAltitude,
        time: _shownTime,
        canScrub: _canScrub,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasHorizontal = _shown.any((p) => p.altitudeDeg != null);
    final timeLabel =
        '${_dateAr(_shownTime)} — ${SkyNumerals.digits(TimeOfDay.fromDateTime(_shownTime).format(context))}';
    final shownCount = hasHorizontal
        ? _shown.where((p) => p.isAboveHorizon).length
        : _shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          eyebrow: hasHorizontal ? 'إسقاط السماء المرئية' : 'إسقاط الإحداثيات',
          title: widget.titleAr,
          subtitle: 'الوقت المعروض: $timeLabel',
        ),
        Semantics(
          label:
              'قبة سماوية: $shownCount جرم ظاهر من ${SkyNumerals.format(_shown.length)}. '
              'المركز السمت والدائرة الخارجية الأفق؛ الاتجاهات شمال وشرق وجنوب وغرب.',
          child: RepaintBoundary(
            child: AspectRatio(
              aspectRatio: 1.1,
              child: Container(
                decoration: BoxDecoration(
                  color: SkyPalette.nightStart,
                  borderRadius: BorderRadius.circular(skyRadius),
                  border: Border.all(color: SkyPalette.goldGlow),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(skyRadius),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = constraints.biggest;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) => _selectNear(
                          details.localPosition,
                          size,
                          hasHorizontal,
                        ),
                        child: CustomPaint(
                          painter: SkyMapPainter(
                            positions: _shown,
                            selectedId: _selectedId,
                            horizontal: hasHorizontal,
                            gridColor: SkyPalette.starDust,
                            textColor: SkyPalette.starDust,
                            sunColor: NoorColors.goldLight,
                            moonColor: NoorColors.parchment,
                            planetColor: NoorColors.tealLight,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: skyGap),
        Row(
          children: [
            Expanded(
              child: Slider(
                value: _offsetMinutes.clamp(-360, 360).toDouble(),
                min: -360,
                max: 360,
                divisions: 48,
                label: '${SkyNumerals.format(_offsetMinutes)} دقيقة',
                onChanged: _canScrub ? _scrub : null,
                activeColor: NoorColors.gold,
                inactiveColor: scheme.outlineVariant,
              ),
            ),
            SizedBox(
              height: skyTouchTarget,
              child: FilledButton.icon(
                onPressed: _canScrub ? _resetNow : null,
                icon: const Icon(Icons.my_location_outlined, size: 18),
                label: const Text('الآن'),
              ),
            ),
          ],
        ),
        Text(
          _canScrub
              ? 'حرّك الشريط حتى ±٦ ساعات؛ المواضع تُحسب محليًا عند الوقت المختار.'
              : 'هذه لقطة وقت واحد؛ تحريك الوقت غير متاح في هذا العرض.',
          style: const TextStyle(color: SkyPalette.starDust, fontSize: 11),
        ),
        if (_scrubError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _scrubError!,
              style: const TextStyle(
                color: SkyPalette.eventEclipse,
                fontSize: 11,
              ),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: skyGap,
          runSpacing: skyGap,
          children: [
            for (final p in _shown)
              Semantics(
                button: true,
                label: 'عرض تفاصيل ${p.nameAr}',
                child: SizedBox(
                  height: skyTouchTarget,
                  child: InkWell(
                    onTap: () => _openDetails(p),
                    borderRadius: BorderRadius.circular(skyRadius),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: p.id == _selectedId
                            ? SkyPalette.tealGlow
                            : SkyPalette.panelGlow,
                        borderRadius: BorderRadius.circular(skyRadius),
                        border: Border.all(
                          color: p.id == _selectedId
                              ? NoorColors.tealLight
                              : SkyPalette.goldGlow,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            switch (p.kind) {
                              SkyObjectKind.sun => Icons.wb_sunny_outlined,
                              SkyObjectKind.moon => Icons.nightlight_outlined,
                              SkyObjectKind.planet => Icons.circle,
                            },
                            size: 16,
                            color: switch (p.kind) {
                              SkyObjectKind.sun => NoorColors.goldLight,
                              SkyObjectKind.moon => NoorColors.parchment,
                              SkyObjectKind.planet => NoorColors.tealLight,
                            },
                          ),
                          const SizedBox(width: 6),
                          Text(p.nameAr),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (_selected == null)
          const Padding(
            padding: EdgeInsets.only(top: skyGap),
            child: Text(
              'اختر جرمًا من القبة أو الأزرار لعرض إحداثياته.',
              style: TextStyle(color: SkyPalette.starDust, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _ObjectSheet extends StatelessWidget {
  const _ObjectSheet({
    required this.position,
    required this.sunAltitudeDeg,
    required this.time,
    required this.canScrub,
  });

  final SkyPosition position;
  final double? sunAltitudeDeg;
  final DateTime time;
  final bool canScrub;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: SkyPanel(
          margin: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.expand_more, color: SkyPalette.starDust),
                  Expanded(
                    child: Text(
                      position.nameAr,
                      style: const TextStyle(
                        color: NoorColors.goldLight,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: skyTouchTarget,
                    child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                      tooltip: 'إغلاق',
                    ),
                  ),
                ],
              ),
              Text(
                'المطلع المستقيم: ${SkyNumerals.fixed(position.raHours, digits: 2)} ساعة · '
                'الميل: ${SkyNumerals.fixed(position.decDeg, digits: 2)}°',
              ),
              if (position.altitudeDeg != null)
                Text(
                  'الارتفاع: ${SkyNumerals.fixed(position.altitudeDeg!, digits: 1)}° · '
                  'السمت: ${SkyNumerals.fixed(position.azimuthDeg ?? 0, digits: 0)}°',
                )
              else
                const Text('الارتفاع: غير محسوب لغياب الإحداثيات.'),
              if (position.distanceKm != null)
                Text(
                  'المسافة التقريبية: '
                  '${SkyNumerals.fixed(position.distanceKm! / 1000000, digits: 2)} مليون كم',
                ),
              if (position.altitudeDeg != null && sunAltitudeDeg != null) ...[
                const SizedBox(height: skyGap),
                Text(
                  VisibilityAssessor.labelAr(
                    VisibilityAssessor.assess(
                      altitudeDeg: position.altitudeDeg!,
                      sunAltitudeDeg: sunAltitudeDeg!,
                    ),
                  ),
                  style: const TextStyle(color: NoorColors.tealLight),
                ),
              ],
              const SizedBox(height: skyGap),
              const Text(
                VisibilityAssessor.conditionsNoteAr,
                style: TextStyle(color: SkyPalette.starDust, fontSize: 12),
              ),
              const SizedBox(height: skyGap),
              SourceBadge(
                source: kLocalCalculationSource,
                fetchedAt: canScrub ? time : null,
              ),
              const SizedBox(height: skyGap),
              SizedBox(
                height: skyTouchTarget,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('إغلاق'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// يمنع تراكب أسماء الأجرام: كل اسم يُزاح عموديًا أقرب مسافة ممكنة.
/// تُستخدم الأبعاد نفسها التي يرسمها `SkyMapPainter` لضمان التطابق.
List<Rect> layoutSkyDomeLabels({
  required List<({Offset point, Size size})> candidates,
  required Size canvasSize,
}) {
  final placed = <Rect>[];
  for (final candidate in candidates) {
    final width = candidate.size.width;
    final height = candidate.size.height;
    var left = candidate.point.dx + 9;
    const double minEdge = 4;
    if (left + width > canvasSize.width - minEdge) {
      left = candidate.point.dx - width - 9;
    }
    final maxLeft = math.max(minEdge, canvasSize.width - width - minEdge);
    final maxTop = math.max(minEdge, canvasSize.height - height - minEdge);
    left = left < minEdge ? minEdge : (left > maxLeft ? maxLeft : left);
    final rawTop = candidate.point.dy - height / 2;
    final baseTop = rawTop < minEdge
        ? minEdge
        : (rawTop > maxTop ? maxTop : rawTop);
    var top = baseTop;
    for (var attempt = 0; attempt < 12; attempt++) {
      final rect = Rect.fromLTWH(left, top, width, height);
      if (!placed.any((other) => other.overlaps(rect))) {
        placed.add(rect);
        break;
      }
      final step = (height + 5) * ((attempt ~/ 2) + 1);
      final shifted = attempt.isEven ? baseTop - step : baseTop + step;
      top = shifted < minEdge ? minEdge : (shifted > maxTop ? maxTop : shifted);
      if (attempt == 11) placed.add(Rect.fromLTWH(left, top, width, height));
    }
  }
  return placed;
}

class SkyMapPainter extends CustomPainter {
  SkyMapPainter({
    required this.positions,
    required this.selectedId,
    required this.horizontal,
    required this.gridColor,
    required this.textColor,
    required this.sunColor,
    required this.moonColor,
    required this.planetColor,
  }) : _grid = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1
         ..color = gridColor,
       _horizon = Paint()
         ..style = PaintingStyle.stroke
         ..strokeWidth = 2
         ..color = gridColor,
       _zenith = Paint()..color = gridColor;

  final List<SkyPosition> positions;
  final String? selectedId;
  final bool horizontal;
  final Color gridColor;
  final Color textColor;
  final Color sunColor;
  final Color moonColor;
  final Color planetColor;
  final Paint _grid;
  final Paint _horizon;
  final Paint _zenith;

  static const double _labelPadding = 36;

  static double _radiusFor(Size size) =>
      math.min(size.width, size.height) / 2 - _labelPadding;

  static Offset _centerFor(Size size) => size.center(Offset.zero);

  /// يحوّل موضع الجرم إلى إحداثيات على اللوحة، أو null إن تعذّر ذلك.
  /// في الإسقاط الأفقي تُترك الأجرام تحت الأفق خارج القبة.
  static Offset? offsetFor(
    SkyPosition position,
    Size size, {
    bool horizontal = true,
  }) {
    final radius = _radiusFor(size);
    if (radius <= 4) return null;
    late final double angle;
    late final double distance;
    if (horizontal) {
      if (position.altitudeDeg == null ||
          position.azimuthDeg == null ||
          position.altitudeDeg! <= 0) {
        return null;
      }
      angle = position.azimuthDeg! * math.pi / 180;
      distance =
          (90 - position.altitudeDeg!.clamp(0, 90).toDouble()) / 90 * radius;
    } else {
      angle = position.raHours / 24 * 2 * math.pi;
      distance = (90 - position.decDeg.clamp(-90, 90).toDouble()) / 90 * radius;
    }
    final center = _centerFor(size);
    return center +
        Offset(math.sin(angle) * distance, -math.cos(angle) * distance);
  }

  Color _colorFor(SkyObjectKind kind) => switch (kind) {
    SkyObjectKind.sun => sunColor,
    SkyObjectKind.moon => moonColor,
    SkyObjectKind.planet => planetColor,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final center = _centerFor(size);
    final radius = _radiusFor(size);
    if (radius <= 4) return;

    canvas.drawCircle(center, radius, _grid);
    canvas.drawCircle(center, radius / 3, _grid);
    canvas.drawCircle(center, radius * 2 / 3, _grid);
    canvas.drawLine(
      center - Offset(radius, 0),
      center + Offset(radius, 0),
      _grid,
    );
    canvas.drawLine(
      center - Offset(0, radius),
      center + Offset(0, radius),
      _grid,
    );
    canvas.drawCircle(center, radius, _horizon);
    canvas.drawCircle(center, 3, _zenith);

    final directionStyle = TextStyle(
      color: textColor,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );
    final directions = <({String label, Offset at})>[
      (label: 'شمال', at: center + Offset(0, -radius - 18)),
      (label: 'شرق', at: center + Offset(radius + 18, 0)),
      (label: 'جنوب', at: center + Offset(0, radius + 18)),
      (label: 'غرب', at: center + Offset(-radius - 18, 0)),
    ];
    for (final direction in directions) {
      final painter = TextPainter(
        text: TextSpan(text: direction.label, style: directionStyle),
        textDirection: TextDirection.rtl,
      )..layout();
      painter.paint(
        canvas,
        direction.at - Offset(painter.width / 2, painter.height / 2),
      );
    }

    final candidates = <({Offset point, Size size})>[];
    final drawn = <({Offset point, SkyPosition position})>[];
    for (final position in positions) {
      final point = offsetFor(position, size, horizontal: horizontal);
      if (point == null) continue;
      final painter = TextPainter(
        text: TextSpan(
          text: position.nameAr,
          style: TextStyle(color: textColor, fontSize: 11),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      candidates.add((point: point, size: painter.size));
      drawn.add((point: point, position: position));
    }
    final boxes = layoutSkyDomeLabels(candidates: candidates, canvasSize: size);

    for (var i = 0; i < drawn.length; i++) {
      final entry = drawn[i];
      final color = _colorFor(entry.position.kind);
      final isSelected = entry.position.id == selectedId;
      canvas.drawCircle(
        entry.point,
        isSelected ? 9 : 6,
        Paint()..color = color.withValues(alpha: isSelected ? 1 : .82),
      );
      if (isSelected) {
        canvas.drawCircle(
          entry.point,
          14,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = color
            ..strokeWidth = 2,
        );
      }
      final box = boxes[i];
      final labelCenter = Offset(box.center.dx, box.center.dy);
      if ((entry.point - labelCenter).distance > 14) {
        canvas.drawLine(
          entry.point,
          labelCenter,
          Paint()
            ..color = color.withValues(alpha: .35)
            ..strokeWidth = 1,
        );
      }
      final labelPainter = TextPainter(
        text: TextSpan(
          text: entry.position.nameAr,
          style: TextStyle(
            color: isSelected ? color : textColor,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      labelPainter.paint(canvas, box.topLeft);
    }
  }

  @override
  bool shouldRepaint(covariant SkyMapPainter old) =>
      old.selectedId != selectedId ||
      old.positions != positions ||
      old.horizontal != horizontal ||
      old.gridColor != gridColor ||
      old.textColor != textColor;
}
