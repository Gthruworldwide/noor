import 'dart:async';
import 'dart:developer' show log;
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/di.dart';

/// الإقلاع لا ينتظر أي خدمة قبل أول إطار:
/// نرسم الواجهة فورًا ثم نهيّئ Firebase والخدمات بعد الإطار الأول،
/// حتى لا تبقى شاشة البداية معلّقة إذا تأخرت الشبكة أو خدمة خلفية.
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    log(
      'Flutter error: ${details.exceptionAsString()}',
      name: 'NoorStartup',
      error: details.exception,
      stackTrace: details.stack,
      level: 1000,
    );
  };

  runApp(const NoorApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    log('first frame rendered', name: 'NoorStartup');
    FlutterNativeSplash.remove();
    unawaited(_bootstrapAfterFirstFrame());
  });
}

Future<void> _bootstrapAfterFirstFrame() async {
  await _initFirebase();
  try {
    await initServices();
  } catch (error, stack) {
    log(
      'initServices failed',
      name: 'NoorStartup',
      error: error,
      stackTrace: stack,
      level: 1000,
    );
  }
}

/// Firebase اختياري: إن تعذّر التهيئة نكمل التشغيل المحلي دون Crashlytics.
Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 10));
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    log('firebase ready', name: 'NoorStartup');
  } catch (error, stack) {
    log(
      'firebase init skipped; local features keep working',
      name: 'NoorStartup',
      error: error,
      stackTrace: stack,
      level: 900,
    );
  }
}
