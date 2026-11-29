/// تدرج ألوان السماء ديناميكيًا حسب ارتفاع الشمس الفعلي.
///
/// لا يحتاج إلى شبكة؛ يُحسب محليًا فقط من ارتفاع الشمس.
library;

import 'package:material_ui/material_ui.dart';

/// خلفية القبة: نهار، شفق (غروب/فجر)، ليل دامس.
enum SkyCondition { day, twilight, night }

/// يُحدِّد حالة السماء من ارتفاع الشمس (بدون انكسار).
SkyCondition skyConditionForSunAltitude(double sunAltitudeDeg) {
  if (sunAltitudeDeg > -6) return SkyCondition.day;
  if (sunAltitudeDeg > -18) return SkyCondition.twilight;
  return SkyCondition.night;
}

/// يُعيد تدرجًا لونيًا للقبة completa وفقًا لحالة الشمس.
///
/// القيم الألوان واقعية ومتوافقة مع الثيم الليلي للتطبيق.
LinearGradient skyDomeGradient({required double sunAltitudeDeg}) {
  final condition = skyConditionForSunAltitude(sunAltitudeDeg);
  switch (condition) {
    case SkyCondition.day:
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF87CEEB), // sky blue top
          Color(0xFFE0F7FA), // lighter toward horizon
        ],
      );
    case SkyCondition.twilight:
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF2C3E50), // deep blue top
          Color(0xFFFD746C), // sunset glow toward horizon
          Color(0xFFB388EB), // violet at zenith
        ],
      );
    case SkyCondition.night:
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF0B1B3A), // night deep
          Color(0xFF081530), // slightly deeper at horizon
        ],
      );
  }
}

/// لون الشمس حسب ارتفاعها (أصفر نهارًا، برتقالي/أحمر عند الأفق).
Color sunColorForAltitude(double sunAltitudeDeg) {
  if (sunAltitudeDeg > 10) return const Color(0xFFF5E35A);
  if (sunAltitudeDeg > -6) return const Color(0xFFF0C674);
  return const Color(0xFFF08A5A);
}

/// واجهة برمجية للكشف عن حالة السماء الحالية (باللغة المختارة).
String skyConditionLabel(SkyCondition condition, bool isArabic) {
  if (isArabic) {
    return switch (condition) {
      SkyCondition.day => 'نهار',
      SkyCondition.twilight => 'شفق',
      SkyCondition.night => 'ليل',
    };
  }
  return switch (condition) {
    SkyCondition.day => 'Day',
    SkyCondition.twilight => 'Twilight',
    SkyCondition.night => 'Night',
  };
}

/// شدة إضاءة الأفق كنسبة 0..1 حسب الغسق.
double horizonGlowIntensity(double sunAltitudeDeg) {
  if (sunAltitudeDeg > -6) return 0.0;
  if (sunAltitudeDeg > -18) {
    return ((-6.0 - sunAltitudeDeg) / 12.0).clamp(0.0, 1.0);
  }
  return 1.0;
}
