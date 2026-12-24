import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'core/di.dart';
import 'core/locale/locale_controller.dart';
import 'core/prefs.dart';
import 'core/theme/noor_theme.dart';
import 'features/shell.dart';
import 'widgets/update_dialog.dart';

class NoorApp extends StatefulWidget {
  const NoorApp({super.key});

  @override
  State<NoorApp> createState() => _NoorAppState();
}

class _NoorAppState extends State<NoorApp> {
  ThemeMode _mode = ThemeMode.system;
  Locale _locale = const Locale('ar');
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    appUpdateService.availableUpdate.addListener(_onUpdateAvailable);
    AppPrefs.darkMode().then((dark) {
      if (!mounted) return;
      setState(() => _mode = dark ? ThemeMode.dark : ThemeMode.light);
    });
    LocaleController.locale().then((loc) {
      if (!mounted) return;
      setState(() => _locale = loc);
    });
  }

  @override
  void dispose() {
    appUpdateService.availableUpdate.removeListener(_onUpdateAvailable);
    super.dispose();
  }

  void _onUpdateAvailable() {
    final update = appUpdateService.availableUpdate.value;
    if (update == null || !mounted) return;
    appUpdateService.consumeAvailableUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final context = _navigatorKey.currentContext;
      if (context == null) return;
      unawaited(
        showUpdateAvailableDialog(
          context,
          update: update,
          executor: appUpdaterExecutor,
        ),
      );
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
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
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
