/// الألوان الإضافية الخاصة بقسم الفلك فقط. ألوان الهوية تُؤخذ من `NoorTheme`،
/// وأي لون فلكي جديد يُعرَّف هنا حتى تبقى اللوحة في ملف واحد.
library;

import 'package:material_ui/material_ui.dart';

abstract final class SkyPalette {
  /// تدرّج الليل الهادئ المطلوب لكل شاشات القسم.
  static const nightStart = Color(0xFF081530);
  static const nightEnd = Color(0xFF0B1B3A);

  /// لمسات خفيفة فوق خلفية الهوية؛ لا تحلّ محل ألوان `NoorColors`.
  static const nebula = Color(0xFF16346A);
  static const starDust = Color(0xFFA9C7E8);
  static const panelGlow = Color(0x14142A55);
  static const goldGlow = Color(0x33D9A441);
  static const tealGlow = Color(0x336FD0C8);

  /// ألوان وسوم الأدلة الثلاثة، مع أيقونة وكلمة في الواجهة؛ اللون وحده لا يُستخدم.
  static const evidenceScience = Color(0xFF6FD0C8);
  static const evidenceHistory = Color(0xFFD9A441);
  static const evidenceUnverified = Color(0xFFE4A79A);

  /// ألوان الرسوم الفلكية: القمر المظلم وحدّه، وعلامات الأحداث.
  static const moonDark = Color(0xFF1B2E55);
  static const moonRim = Color(0xFFF6D98A);
  static const eventPhase = Color(0xFF6FD0C8);
  static const eventConjunction = Color(0xFFD9A441);
  static const eventEclipse = Color(0xFFE4A79A);
  static const eventSeason = Color(0xFFAFC6E8);
  static const eventMeteor = Color(0xFFBFD8F5);
  static const eventRiseSet = Color(0xFFF0C674);
}
