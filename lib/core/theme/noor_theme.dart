import 'package:material_ui/material_ui.dart';

abstract final class NoorColors {
  static const night = Color(0xFF0B1B3A);
  static const nightDeep = Color(0xFF081530);
  static const nightRaised = Color(0xFF12284F);
  static const gold = Color(0xFFD9A441);
  static const goldLight = Color(0xFFE3B55A);
  static const goldText = Color(0xFF8A6414);
  static const sand = Color(0xFFFBF7EE);
  static const sandRaised = Color(0xFFF3ECDC);
  static const teal = Color(0xFF0F6E6E);
  static const tealLight = Color(0xFF6FD0C8);
  static const ink = Color(0xFF101828);
  static const parchment = Color(0xFFF3EDE0);
}

abstract final class NoorText {
  static const uiFont = 'Tajawal';
  static const quranFont = 'AmiriQuran';

  /// Quran text style. Always use this for verses; never apply other fonts.
  static TextStyle quran(BuildContext context, {double size = 28}) => TextStyle(
    fontFamily: quranFont,
    fontSize: size,
    height: 2.0,
    color: Theme.of(context).colorScheme.onSurface,
  );
}

abstract final class NoorTheme {
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: NoorColors.teal,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFD7EEEA),
    onPrimaryContainer: Color(0xFF07312F),
    secondary: NoorColors.goldText,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFF6E7C4),
    onSecondaryContainer: Color(0xFF3A2A06),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    surface: NoorColors.sand,
    onSurface: NoorColors.ink,
    surfaceContainer: NoorColors.sandRaised,
    surfaceContainerHighest: Color(0xFFEAE1CC),
    outline: Color(0xFF8A8372),
    outlineVariant: Color(0xFFD8CFBA),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: NoorColors.goldLight,
    onPrimary: Color(0xFF1A1305),
    primaryContainer: Color(0xFF3A2A06),
    onPrimaryContainer: Color(0xFFF6E7C4),
    secondary: NoorColors.tealLight,
    onSecondary: Color(0xFF00201E),
    secondaryContainer: Color(0xFF0F4B4B),
    onSecondaryContainer: Color(0xFFD7EEEA),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    surface: NoorColors.nightDeep,
    onSurface: NoorColors.parchment,
    surfaceContainer: NoorColors.night,
    surfaceContainerHighest: NoorColors.nightRaised,
    outline: Color(0xFF7C8AA8),
    outlineVariant: Color(0xFF2A3D66),
  );

  static ThemeData light() => _build(_lightScheme);
  static ThemeData dark() => _build(_darkScheme);

  static ThemeData _build(ColorScheme s) {
    const radius = BorderRadius.all(Radius.circular(16));
    return ThemeData(
      useMaterial3: true,
      colorScheme: s,
      scaffoldBackgroundColor: s.surface,
      fontFamily: NoorText.uiFont,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          height: 1.5,
        ),
        bodyLarge: TextStyle(fontSize: 18, height: 1.7),
        bodyMedium: TextStyle(fontSize: 16, height: 1.7),
        labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: s.surface,
        foregroundColor: s.onSurface,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: s.surfaceContainer,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: s.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 56),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 56),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          side: BorderSide(color: s.outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: s.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: s.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: s.primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: s.surfaceContainer,
        indicatorColor: s.primaryContainer,
        height: 72,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: s.surfaceContainerHighest,
        contentTextStyle: TextStyle(color: s.onSurface, fontSize: 16),
        shape: const RoundedRectangleBorder(borderRadius: radius),
      ),
      dividerTheme: DividerThemeData(color: s.outlineVariant, thickness: 1),
    );
  }
}
