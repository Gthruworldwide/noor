import 'package:material_ui/material_ui.dart';

import 'theme/noor_theme.dart';

/// واجهة توافق للاختبارات التي كانت تبني الثيم من `AppTheme`.
/// الألوان الفعلية تأتي من حزمة الهوية في [NoorTheme] فقط.
class AppTheme {
  static const double minTouchTarget = 48;

  static ThemeData build(Brightness brightness) =>
      brightness == Brightness.dark ? NoorTheme.dark() : NoorTheme.light();
}
