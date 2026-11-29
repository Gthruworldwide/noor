/// نماذج بصرية للأجرام السماوية المرسومة على القبة.
///
/// القدر الظاهري هنا قيمة مرجعية نموذجية تُستخدم فقط لحجم الهالة البصرية،
/// ولا يُقدَّم كمMeasure محسوب بدقة لكل لحظة. كل جرم carries مصدره الصريح.
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/visibility.dart';
import '../../models/sky_models.dart';

/// خصائص بصرية ثابتة لكل جرم (اللون والقدر النمطي والوصف التعريفي).
class BodyVisual {
  const BodyVisual({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.kind,
    required this.color,
    required this.apparentMagnitudeRef,
    this.rings = false,
    this.twinkle = false,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final SkyObjectKind kind;
  final Color color;

  /// القدر الظاهري النمطي (مرجع بصري فقط، ليس قياسًا دقيقًا للحظة).
  final double apparentMagnitudeRef;

  /// زحل فقط: رسم حلقات.
  final bool rings;

  /// نجوم الخلفية: توميض.
  final bool twinkle;

  /// مدى وضوح الجرم بالعين المجردة بافتراض سماء مظلمة وفوق الأفق.
  ObservationQuality nakedEyeVisibility({required double sunAltitudeDeg}) {
    if (kind == SkyObjectKind.sun) return ObservationQuality.daylight;
    final mag = apparentMagnitudeRef;
    // عتبة العين المجردة ~ magnitude 6 في سماء مظلمة.
    final limit = sunAltitudeDeg < -6 ? 6.0 : 3.5;
    if (mag <= limit) return ObservationQuality.darkSkyPossible;
    if (mag <= 7.5) return ObservationQuality.twilightPossible;
    return ObservationQuality.daylight;
  }
}

/// الجرم المُرسَم في لحظة معينة مع موضعه الأفقي المحسوب.
class CelestialBody {
  const CelestialBody({
    required this.visual,
    required this.position,
    this.screenOffset,
    this.isAboveHorizon = false,
    this.constellationAbbrev,
    this.constellationNameAr,
  });

  final BodyVisual visual;
  final SkyPosition position;
  final Offset? screenOffset;
  final bool isAboveHorizon;
  final String? constellationAbbrev;
  final String? constellationNameAr;

  double get altitudeDeg => position.altitudeDeg ?? -1;
  double get azimuthDeg => position.azimuthDeg ?? 0;
}

/// ألوان الكواكب الكلاسيكية المرئية بالعين المجردة:
//色 참조: المريخ محمر، الزهرة أبيض ساطع، المشتري ذهبي، زحل مع حلقات.
const Map<String, BodyVisual> kBodyVisuals = <String, BodyVisual>{
  'sun': BodyVisual(
    id: 'sun',
    nameAr: 'الشمس',
    nameEn: 'Sun',
    kind: SkyObjectKind.sun,
    color: Color(0xFFF5E35A),
    apparentMagnitudeRef: -26.7,
    twinkle: false,
  ),
  'moon': BodyVisual(
    id: 'moon',
    nameAr: 'القمر',
    nameEn: 'Moon',
    kind: SkyObjectKind.moon,
    color: Color(0xFFF3EDE0),
    apparentMagnitudeRef: -12.7,
    twinkle: false,
  ),
  'mercury': BodyVisual(
    id: 'mercury',
    nameAr: 'عطارد',
    nameEn: 'Mercury',
    kind: SkyObjectKind.planet,
    color: Color(0xFF9EA3A8),
    apparentMagnitudeRef: 0.2,
  ),
  'venus': BodyVisual(
    id: 'venus',
    nameAr: 'الزهرة',
    nameEn: 'Venus',
    kind: SkyObjectKind.planet,
    color: Color(0xFFE8EAF6),
    apparentMagnitudeRef: -4.1,
  ),
  'mars': BodyVisual(
    id: 'mars',
    nameAr: 'المريخ',
    nameEn: 'Mars',
    kind: SkyObjectKind.planet,
    color: Color(0xFFE2725B),
    apparentMagnitudeRef: -0.5,
  ),
  'jupiter': BodyVisual(
    id: 'jupiter',
    nameAr: 'المشتري',
    nameEn: 'Jupiter',
    kind: SkyObjectKind.planet,
    color: Color(0xFFD8B45A),
    apparentMagnitudeRef: -1.8,
  ),
  'saturn': BodyVisual(
    id: 'saturn',
    nameAr: 'زحل',
    nameEn: 'Saturn',
    kind: SkyObjectKind.planet,
    color: Color(0xFFE3D2A8),
    apparentMagnitudeRef: 0.5,
    rings: true,
  ),
  'uranus': BodyVisual(
    id: 'uranus',
    nameAr: 'أورانوس',
    nameEn: 'Uranus',
    kind: SkyObjectKind.planet,
    color: Color(0xFFBBDEF3),
    apparentMagnitudeRef: 5.5,
  ),
  'neptune': BodyVisual(
    id: 'neptune',
    nameAr: 'نبتون',
    nameEn: 'Neptune',
    kind: SkyObjectKind.planet,
    color: Color(0xFF9BB7D4),
    apparentMagnitudeRef: 7.6,
  ),
};

/// يبني قائمة أجرام مرئية من مواضع المحرك في لحظة محددة.
List<CelestialBody> bodiesFromPositions(List<SkyPosition> positions) {
  return positions
      .map((p) {
        final visual =
            kBodyVisuals[p.id] ??
            BodyVisual(
              id: p.id,
              nameAr: p.nameAr,
              nameEn: p.nameAr,
              kind: p.kind,
              color: const Color(0xFFA9C7E8),
              apparentMagnitudeRef: 4.0,
              twinkle: true,
            );
        return CelestialBody(
          visual: visual,
          position: p,
          isAboveHorizon: p.isAboveHorizon,
        );
      })
      .toList(growable: false);
}

/// وصف بصري مبسط لكل جرم للتعريف به بالعين المجردة (اللغة المختارة).
String bodyIdentificationHint({
  required BodyVisual visual,
  required bool isAboveHorizon,
  required ObservationQuality visibility,
  required bool isArabic,
}) {
  if (!isAboveHorizon) {
    return isArabic
        ? '${visual.nameAr} تحت الأفق الآن ولا يُرى.'
        : '${visual.nameEn} is below the horizon and not visible.';
  }
  final kindHint = switch (visual.kind) {
    SkyObjectKind.sun =>
      isArabic ? 'قرص ساطع جدًا؛ لا تنظر إليه مباشرة بدون فلتر شمسي معتمد.' : 'Very bright disk; never look directly without a certified solar filter.',
    SkyObjectKind.moon =>
      isArabic
          ? 'قرص مضيء يظهر بطوره الحالي، أفضل بالقرب من حد النور والظلام.'
          : 'Illuminated disk showing the current phase; best near the terminator.',
    SkyObjectKind.planet => switch (visual.id) {
      'mars' =>
        isArabic
            ? 'نقطة حمراء مميزة ولا تومض مثل النجوم.'
            : 'Reddish point that does not twinkle like stars.',
      'venus' =>
        isArabic
            ? 'ألمع كوكب في السماء، نقطة بيضاء ساطعة.'
            : 'Brightest planet, a brilliant white point.',
      'jupiter' =>
        isArabic
            ? 'كوكب ذهبي مضيء، من ألمع الأجرام بعد الشمس والقمر.'
            : 'Golden bright planet.',
      'saturn' =>
        isArabic
            ? 'كوكب أصفر باهت مع حلقات (تُرى بالتلسكوب).'
            : 'Pale yellow planet with rings (telescope).',
      _ => isArabic ? 'نقطة كوكبية ثابتة.' : 'Steady planet point.',
    },
  };
  final visibilityHint = isArabic
      ? switch (visibility) {
          ObservationQuality.darkSkyPossible =>
            ' يُرى بوضوح بالعين المجردة الآن.',
          ObservationQuality.twilightPossible =>
            ' قد يُرى في الشفق حسب ظلمة السماء.',
          ObservationQuality.daylight => ' السماء مضيئة جدًا لرؤيته الآن.',
          ObservationQuality.belowHorizon => ' تحت الأفق.',
        }
      : switch (visibility) {
          ObservationQuality.darkSkyPossible =>
            ' Clearly visible to the naked eye now.',
          ObservationQuality.twilightPossible =>
            ' May be visible in twilight depending on sky darkness.',
          ObservationQuality.daylight => ' Sky too bright to see it now.',
          ObservationQuality.belowHorizon => ' Below the horizon.',
        };
  return '$kindHint$visibilityHint';
}
