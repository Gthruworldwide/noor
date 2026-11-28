import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/di.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Keep the generated native splash visible until core services are ready.
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  await initServices();
  FlutterNativeSplash.remove();
  runApp(const NoorApp());
}
