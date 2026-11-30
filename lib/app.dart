import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'core/locale/locale_controller.dart';
import 'core/navigation.dart';
import 'core/prefs.dart';
import 'core/theme/noor_theme.dart';
import 'features/shell.dart';

class NoorApp extends StatefulWidget {
  const NoorApp({super.key});

  @override
  State<NoorApp> createState() => _NoorAppState();
}

class _NoorAppState extends State<NoorApp> {
  ThemeMode _mode = ThemeMode.system;
  Locale _locale = const Locale('ar');

  @override
  void initState() {
    super.initState();
    AppPrefs.darkMode().then((dark) {
      if (!mounted) return;
      setState(() => _mode = dark ? ThemeMode.dark : ThemeMode.light);
    });
    LocaleController.locale().then((loc) {
      if (!mounted) return;
      setState(() => _locale = loc);
    });
  }

  Future<void> _toggleTheme() async {
    final next = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    setState(() => _mode = next);
    await AppPrefs.setDarkMode(next == ThemeMode.dark);
  }

  Future<void> _setLocale(String code) async {
    await LocaleController.setLocale(code);
    if (!mounted) return;
    setState(() => _locale = Locale(code));
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = LocaleController.directionOf(_locale);
    return MaterialApp(
      title: AppLocalizations.of(context)?.appName ?? 'نور',
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
      ],
      theme: NoorTheme.light(),
      darkTheme: NoorTheme.dark(),
      themeMode: _mode,
      builder: (context, child) => Directionality(
        textDirection: textDirection,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AppShell(
        onToggleTheme: _toggleTheme,
        isDark: _mode == ThemeMode.dark,
        locale: _locale,
        onSetLocale: _setLocale,
      ),
    );
  }
}
