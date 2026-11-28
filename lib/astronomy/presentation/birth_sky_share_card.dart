/// بطاقة قابلة للمشاركة لسماء الميلاد. كل ما فيها يأتي من نتيجة المحرك نفسها،
/// ولا تُستخدم إلا للمعلومات الفلكية التعليمية؛ لا تنجيم ولا تفسير شخصي.
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/noor_theme.dart';
import '../../features/astronomy/engine/sky_engine.dart';
import '../models/sky_models.dart';
import 'design/sky_design.dart';
import 'design/sky_dates.dart';
import 'design/sky_numbers.dart';
import 'design/sky_painters.dart';
import 'design/sky_palette.dart';

class BirthSkyShareCard extends StatefulWidget {
  static const String boundaryDebugLabel = 'birth_sky_share_boundary';

  const BirthSkyShareCard({super.key, required this.result});

  final BirthSkyResult result;

  @override
  State<BirthSkyShareCard> createState() => _BirthSkyShareCardState();
}

class _BirthSkyShareCardState extends State<BirthSkyShareCard> {
  final GlobalKey _boundaryKey = GlobalKey(
    debugLabel: BirthSkyShareCard.boundaryDebugLabel,
  );
  bool _sharing = false;
  String? _shareError;

  SkyPosition? _body(String id) {
    for (final position in widget.result.positions) {
      if (position.id == id) return position;
    }
    return null;
  }

  String _constellationAr(String id) {
    final position = _body(id);
    if (position == null) return 'غير متاح في البيانات المحلية';
    return SkyEngine.iauConstellationNameAr(
          raDeg: position.raHours * 15,
          decDeg: position.decDeg,
        ) ??
        'خارج فهرس IAU المضمّن';
  }

  SkyEvent? get _notableEvent {
    for (final event in widget.result.eventsOnDate) {
      if (event.hasVerifiedSource) return event;
    }
    return null;
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _shareError = null;
    });
    try {
      final boundary =
          _boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('البطاقة غير جاهزة للالتقاط بعد');
      }
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('لم تُنتج البطاقة صورةً');
      final file = XFile.fromData(
        bytes.buffer.asUint8List(),
        mimeType: 'image/png',
        name: 'noor-birth-sky.png',
      );
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[file],
          fileNameOverrides: const <String>['noor-birth-sky.png'],
          subject: 'سماء الميلاد',
          text:
              'سماء الميلاد — '
              '${SkyCivilDateLabels.gregorian(widget.result.input.localDate)}\n'
              '$kAstronomyDisclaimer',
        ),
      );
    } on Object {
      if (mounted) {
        setState(() => _shareError = 'تعذّرت مشاركة البطاقة. جرّب مجددًا.');
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Widget _constellationTile({
    required String label,
    required String name,
    required bool isMoon,
  }) {
    final result = widget.result;
    return Semantics(
      label: '$label داخل حدود كوكبة $name وفق فهرس IAU',
      child: SizedBox(
        width: 132,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              child: SizedBox.square(
                dimension: 64,
                child: CustomPaint(
                  painter: SkyConstellationStampPainter(
                    isMoon: isMoon,
                    illuminationPercent: result.moon.illuminationPercent,
                    waxing: result.moon.elongationDeg >= 0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$label: كوكبة $name',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: NoorColors.sand,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Text(
              'فهرس IAU، لا دلالة تنجيمية',
              textAlign: TextAlign.center,
              style: TextStyle(color: SkyPalette.starDust, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final date = result.input.localDate;
    final moonWaxing = result.moon.elongationDeg >= 0;
    final event = _notableEvent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              'بطاقة سماء الميلاد للمشاركة: '
              'الميلادي ${SkyCivilDateLabels.gregorian(date)}، '
              'الهجري التقويمي التقريبي ${SkyCivilDateLabels.hijriApproximate(date)}، '
              'القبطي ${SkyCivilDateLabels.coptic(date)}؛ $kAstronomyDisclaimer',
          child: Center(
            child: RepaintBoundary(
              key: _boundaryKey,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SkyPalette.nightEnd,
                    borderRadius: BorderRadius.circular(skyRadius),
                    border: Border.all(color: SkyPalette.goldGlow),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        eyebrow: 'بطاقة للمشاركة',
                        title: 'سماء الميلاد',
                        subtitle: 'معلومات فلكية تعليمية من حسابات محلية',
                      ),
                      Text(
                        'الميلادي: ${SkyCivilDateLabels.gregorian(date)}',
                        style: const TextStyle(
                          color: NoorColors.sand,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'الهجري (تقويمي تقريبي): '
                        '${SkyCivilDateLabels.hijriApproximate(date)}',
                        style: const TextStyle(
                          color: NoorColors.sand,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'القبطي: ${SkyCivilDateLabels.coptic(date)}',
                        style: const TextStyle(
                          color: NoorColors.sand,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Semantics(
                            label:
                                'قرص القمر: ${result.moon.nameAr}؛ '
                                'الإضاءة ${SkyNumerals.fixed(result.moon.illuminationPercent)} بالمئة',
                            child: RepaintBoundary(
                              child: SizedBox.square(
                                dimension: 84,
                                child: CustomPaint(
                                  painter: SkyMoonPainter(
                                    illuminationPercent:
                                        result.moon.illuminationPercent,
                                    waxing: moonWaxing,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  result.moon.nameAr,
                                  style: const TextStyle(
                                    color: NoorColors.goldLight,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'الإضاءة: ${SkyNumerals.percent(result.moon.illuminationPercent)}',
                                  style: const TextStyle(
                                    color: NoorColors.sand,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: skyGap,
                        runSpacing: skyGap,
                        alignment: WrapAlignment.center,
                        children: [
                          _constellationTile(
                            label: 'الشمس',
                            name: _constellationAr('sun'),
                            isMoon: false,
                          ),
                          _constellationTile(
                            label: 'القمر',
                            name: _constellationAr('moon'),
                            isMoon: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'حدث موثّق في هذا اليوم',
                        style: TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        event?.nameAr ?? 'لا يوجد حدث موثّق في هذا اليوم ضمن البيانات المتاحة.',
                        style: const TextStyle(
                          color: NoorColors.sand,
                          fontSize: 14,
                        ),
                      ),
                      if (event != null)
                        Text(
                          'المصدر: ${event.sourceName}',
                          style: const TextStyle(
                            color: SkyPalette.starDust,
                            fontSize: 11,
                          ),
                        ),
                      const SizedBox(height: 8),
                      SourceBadge(source: result.sourceLabel),
                      const SizedBox(height: 4),
                      const Text(
                        kAstronomyDisclaimer,
                        style: TextStyle(color: NoorColors.sand, fontSize: 11),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_shareError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _shareError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 8),
        SizedBox(
          height: skyTouchTarget,
          child: FilledButton.icon(
            onPressed: _sharing ? null : _share,
            icon: const Icon(Icons.ios_share_outlined),
            label: Text(_sharing ? 'جارٍ تجهيز البطاقة…' : 'مشاركة البطاقة'),
          ),
        ),
      ],
    );
  }
}
