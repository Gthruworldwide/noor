/// بطاقة «دليل الرؤية للمستخدم غير المتخصص» تُعرض أسفل الشاشة عند اختيار جرم.
library;

import 'package:material_ui/material_ui.dart';

import '../../models/sky_models.dart';
import '../design/sky_design.dart';
import '../design/sky_numbers.dart';
import '../../domain/visibility.dart';
import 'celestial_body_model.dart';
import 'planetarium_geometry.dart';
import 'planetarium_l10n.dart';

/// بطاقة سفلية تشرح للجerm بأسلوب بسيط، مع إبقاء القيم العلمية والمصدر.
class VisionInspectorSheet extends StatelessWidget {
  const VisionInspectorSheet({
    super.key,
    required this.l10n,
    required this.body,
    required this.sunAltitudeDeg,
    required this.time,
    required this.constellation,
    this.moonPhase,
    this.onClose,
  });

  final PlanetariumL10n l10n;
  final CelestialBody body;
  final double? sunAltitudeDeg;
  final DateTime time;
  final String? constellation;

  /// طور القمر في لحظة الرصد، ويُعرض فقط عند اختيار القمر.
  final MoonPhaseInfo? moonPhase;
  final VoidCallback? onClose;

  String _azLabel() => SkyNumerals.fixed(body.azimuthDeg, digits: 0);
  String _altLabel() => SkyNumerals.fixed(body.altitudeDeg, digits: 1);
  String _magLabel() =>
      SkyNumerals.fixed(body.visual.apparentMagnitudeRef, digits: 1);

  @override
  Widget build(BuildContext context) {
    final isAr = l10n.isAr;
    final visibility = body.visual.nakedEyeVisibility(
      sunAltitudeDeg: sunAltitudeDeg ?? -99,
    );
    final direction = describeDirection(
      azimuthDeg: body.azimuthDeg,
      altitudeDeg: body.altitudeDeg,
      isArabic: isAr,
    );
    final identification = bodyIdentificationHint(
      visual: body.visual,
      isAboveHorizon: body.isAboveHorizon,
      visibility: visibility,
      isArabic: isAr,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.stars, color: Color(0xFFE3B55A)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${body.visual.nameAr} — ${body.visual.nameEn}',
                    style: const TextStyle(
                      color: Color(0xFFE3B55A),
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  height: skyTouchTarget,
                  child: IconButton(
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                    tooltip: l10n.isAr ? 'إغلاق' : 'Close',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // كيف تجده
            _section(
              context,
              icon: Icons.directions,
              title: l10n.howToFind,
              children: [
                Text(
                  direction.text,
                  style: const TextStyle(
                    color: Color(0xFFFBF7EE),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Semantics(
                  label:
                      'السمت ${_azLabel()} درجة، الارتفاع ${_altLabel()} درجة',
                  child: Text(
                    'السمت: ${_azLabel()}° — الارتفاع: ${_altLabel()}°',
                    style: const TextStyle(
                      color: Color(0xFFA9C7E8),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: skyGap),
            // كيف تميّزه
            _section(
              context,
              icon: Icons.remove_red_eye,
              title: l10n.howToIdentify,
              children: [
                Text(
                  identification,
                  style: const TextStyle(
                    color: Color(0xFFFBF7EE),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 6),
                Semantics(
                  label: 'حالة الرؤية: ${_visibilityLabel(isAr, visibility)}',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _visibilityColor(visibility)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _visibilityColor(visibility)
                            .withValues(alpha: 0.55),
                      ),
                    ),
                    child: Text(
                      _visibilityLabel(isAr, visibility),
                      style: TextStyle(
                        color: _visibilityColor(visibility),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: skyGap),
            // القيم العلمية
            _section(
              context,
              icon: Icons.science,
              title: l10n.scientificValues,
              children: [
                _row(context, 'القدر الظاهري (مرجع)', _magLabel()),
                _row(
                  context,
                  'المطلع المستقيم',
                  '${SkyNumerals.fixed(body.position.raHours, digits: 2)} ساعة',
                ),
                _row(
                  context,
                  'الميل',
                  '${SkyNumerals.fixed(body.position.decDeg, digits: 2)}°',
                ),
                if (constellation != null)
                  _row(context, 'الكوكبة (IAU)', constellation!),
                if (moonPhase != null) ...[
                  _row(
                    context,
                    isAr ? 'طور القمر' : 'Moon phase',
                    isAr ? moonPhase!.nameAr : moonPhase!.nameAr,
                  ),
                  _row(
                    context,
                    isAr ? 'نسبة الإضاءة' : 'Illumination',
                    '${SkyNumerals.fixed(moonPhase!.illuminationPercent, digits: 1)}٪',
                  ),
                  _row(
                    context,
                    isAr ? 'زاوية الطور' : 'Phase angle',
                    '${SkyNumerals.fixed(moonPhase!.phaseAngleDeg, digits: 1)}°',
                  ),
                ],
                if (body.position.distanceKm != null)
                  _row(
                    context,
                    'المسافة التقريبية',
                    '${SkyNumerals.fixed(body.position.distanceKm! / 1e6, digits: 2)} مليون كم',
                  ),
              ],
            ),
            const SizedBox(height: skyGap),
            // المصدر
            SourceBadge(
              source: constellation != null
                  ? 'حسابات فلكية محلية موثقة (Meeus وNASA) وحدود كوكبات IAU'
                  : 'حسابات فلكية محلية موثقة (خوارزميات Meeus وبيانات NASA)',
              fetchedAt: time,
            ),
            const SizedBox(height: skyGap),
            const Text(
              'القيم الفلكية تقديرية وتقنية؛ الرؤية الفعلية تعتمد على الغيوم والإضاءة المحلية.',
              style: TextStyle(color: Color(0xFFA9C7E8), fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: skyTouchTarget,
              child: FilledButton(
                onPressed: onClose,
                child: Text(isAr ? 'إغلاق' : 'Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFF6FD0C8)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFE3B55A),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFFA9C7E8), fontSize: 13),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFFFBF7EE),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _visibilityLabel(bool isAr, ObservationQuality quality) {
    return switch (quality) {
      ObservationQuality.darkSkyPossible => l10n.visibleNow,
      ObservationQuality.twilightPossible =>
        isAr ? 'فرصة رصد في الشفق' : 'Possible in twilight',
      ObservationQuality.daylight => l10n.daylight,
      ObservationQuality.belowHorizon => l10n.belowHorizon,
    };
  }

  Color _visibilityColor(ObservationQuality quality) {
    return switch (quality) {
      ObservationQuality.darkSkyPossible => const Color(0xFF6FD0C8),
      ObservationQuality.twilightPossible => const Color(0xFFD9A441),
      ObservationQuality.daylight => const Color(0xFFF0C674),
      ObservationQuality.belowHorizon => const Color(0xFFA9C7E8),
    };
  }
}
