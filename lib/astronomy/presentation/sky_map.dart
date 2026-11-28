/// خريطة سماء تفاعلية مبسّطة: إسقاط نصف الكرة السماوية عندما يتوفر الموقع،
/// وإسقاط الإحداثيات الاستوائية عندما لا يتوفر. لا تُظهر الخريطة أي تفسير
/// تنجيمي، وتوفر بدائل لمس reachable لكل جرم عبر أزرار منفصلة.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/noor_theme.dart';
import '../domain/visibility.dart';
import '../models/sky_models.dart';

class SkyMap extends StatefulWidget {
  const SkyMap({
    super.key,
    required this.positions,
    this.sunAltitudeDeg,
    this.titleAr = 'خريطة السماء',
  });

  final List<SkyPosition> positions;
  final double? sunAltitudeDeg;
  final String titleAr;

  @override
  State<SkyMap> createState() => _SkyMapState();
}

class _SkyMapState extends State<SkyMap> {
  String? _selectedId;

  SkyPosition? get _selected {
    for (final p in widget.positions) {
      if (p.id == _selectedId) return p;
    }
    return null;
  }

  void _selectNear(Offset tap, Size size) {
    SkyPosition? best;
    var bestDistance = 26.0;
    for (final p in widget.positions) {
      final offset = SkyMapPainter.offsetFor(p, size);
      if (offset == null) continue;
      final distance = (offset - tap).distance;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = p;
      }
    }
    if (best != null) {
      setState(() => _selectedId = best!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected;
    final hasHorizontal = widget.positions.any((p) => p.altitudeDeg != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.titleAr, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 1.15,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest;
                  return Semantics(
                    label:
                        '${widget.titleAr}: ${widget.positions.length} أجرام. '
                        '${hasHorizontal ? 'إسقاط السماء المرئية' : 'إسقاط الإحداثيات الاستوائية'}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) =>
                          _selectNear(details.localPosition, size),
                      child: CustomPaint(
                        painter: SkyMapPainter(
                          positions: widget.positions,
                          selectedId: _selectedId,
                          horizontal: hasHorizontal,
                          gridColor: scheme.outlineVariant,
                          textColor: scheme.onSurfaceVariant,
                          // ألوان دلالية للشمس والقمر من لوحة الهوية، لا ألوان واجهة.
                          sunColor: NoorColors.gold,
                          moonColor: NoorColors.parchment,
                          planetColor: scheme.primary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in widget.positions)
              ActionChip(
                avatar: Icon(
                  p.kind == SkyObjectKind.sun
                      ? Icons.wb_sunny_outlined
                      : p.kind == SkyObjectKind.moon
                      ? Icons.nightlight_outlined
                      : Icons.circle,
                  size: 18,
                ),
                label: Text(p.nameAr),
                onPressed: () => setState(() => _selectedId = p.id),
              ),
          ],
        ),
        if (selected != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selected.nameAr,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'المطلع المستقيم: ${selected.raHours.toStringAsFixed(2)} ساعة · '
                    'الميل: ${selected.decDeg.toStringAsFixed(2)}°',
                  ),
                  if (selected.altitudeDeg != null)
                    Text(
                      'الارتفاع: ${selected.altitudeDeg!.toStringAsFixed(1)}° · '
                      'السمت: ${selected.azimuthDeg!.toStringAsFixed(0)}°',
                    ),
                  if (selected.distanceKm != null)
                    Text(
                      'المسافة التقريبية: '
                      '${(selected.distanceKm! / 1000000).toStringAsFixed(2)} مليون كم',
                    ),
                  if (selected.altitudeDeg != null &&
                      widget.sunAltitudeDeg != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      VisibilityAssessor.labelAr(
                        VisibilityAssessor.assess(
                          altitudeDeg: selected.altitudeDeg!,
                          sunAltitudeDeg: widget.sunAltitudeDeg!,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    VisibilityAssessor.conditionsNoteAr,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'اختر جرمًا من الخريطة أو الأزرار لعرض إحداثياته.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

class SkyMapPainter extends CustomPainter {
  const SkyMapPainter({
    required this.positions,
    required this.selectedId,
    required this.horizontal,
    required this.gridColor,
    required this.textColor,
    required this.sunColor,
    required this.moonColor,
    required this.planetColor,
  });

  final List<SkyPosition> positions;
  final String? selectedId;
  final bool horizontal;
  final Color gridColor;
  final Color textColor;
  final Color sunColor;
  final Color moonColor;
  final Color planetColor;

  static const double _labelPadding = 22;

  static double _radiusFor(Size size) =>
      math.min(size.width, size.height) / 2 - _labelPadding;

  static Offset _centerFor(Size size) => size.center(Offset.zero);

  /// يحوّل موضع الجرم إلى إحداثيات على اللوحة، أو null إن تعذّر ذلك.
  static Offset? offsetFor(SkyPosition position, Size size) {
    final radius = _radiusFor(size);
    if (radius <= 4) return null;
    final center = _centerFor(size);
    late final double angle;
    late final double distance;
    if (position.altitudeDeg != null && position.azimuthDeg != null) {
      // السمت من الشمال باتجاه الشرق، والمركز هو السمت (ارتفاع 90°).
      angle = position.azimuthDeg! * math.pi / 180;
      distance =
          (90 - position.altitudeDeg!.clamp(-90, 90).toDouble()) / 90 * radius;
    } else {
      angle = position.raHours / 24 * 2 * math.pi;
      distance = (90 - position.decDeg.clamp(-90, 90).toDouble()) / 90 * radius;
    }
    return center +
        Offset(math.sin(angle) * distance, -math.cos(angle) * distance);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = _centerFor(size);
    final radius = _radiusFor(size);
    if (radius <= 4) return;

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawCircle(center, radius, grid);
    canvas.drawCircle(center, radius / 3, grid);
    canvas.drawCircle(center, radius * 2 / 3, grid);
    canvas.drawLine(
      center - Offset(radius, 0),
      center + Offset(radius, 0),
      grid,
    );
    canvas.drawLine(
      center - Offset(0, radius),
      center + Offset(0, radius),
      grid,
    );

    final labels = horizontal
        ? ['شمال', 'شرق', 'جنوب', 'غرب']
        : ['0س', '6س', '12س', '18س'];
    final labelPositions = <Offset>[
      center + Offset(0, -radius - 14),
      center + Offset(radius + 14, 0),
      center + Offset(0, radius + 14),
      center + Offset(-radius - 14, 0),
    ];
    for (var i = 0; i < labels.length; i++) {
      final painter = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(color: textColor, fontSize: 10),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      final offset = labelPositions[i];
      painter.paint(
        canvas,
        Offset(offset.dx - painter.width / 2, offset.dy - painter.height / 2),
      );
    }

    for (final position in positions) {
      final point = offsetFor(position, size);
      if (point == null) continue;
      final color = position.kind == SkyObjectKind.sun
          ? sunColor
          : position.kind == SkyObjectKind.moon
          ? moonColor
          : planetColor;
      final isSelected = position.id == selectedId;
      canvas.drawCircle(
        point,
        isSelected ? 9 : 6,
        Paint()..color = color.withValues(alpha: isSelected ? 1 : .82),
      );
      if (isSelected) {
        canvas.drawCircle(
          point,
          14,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = color
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant SkyMapPainter oldDelegate) =>
      oldDelegate.selectedId != selectedId ||
      oldDelegate.positions != positions ||
      oldDelegate.horizontal != horizontal ||
      oldDelegate.gridColor != gridColor;
}
