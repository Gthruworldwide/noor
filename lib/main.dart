import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/di.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // The native splash must never become a dead end: it is removed in a finally
  // block even when a platform plugin throws or hangs during startup.
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  try {
    await initServices().timeout(const Duration(seconds: 8));
  } catch (_) {
    // Optional startup services must not prevent the UI from opening.
    // Individual features surface their own failures when used.
  } finally {
    FlutterNativeSplash.remove();
  }
  runApp(const NoorApp());
}
