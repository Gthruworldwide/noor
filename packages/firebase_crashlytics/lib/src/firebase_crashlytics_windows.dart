part of '../firebase_crashlytics.dart';

/// No-op Windows registration. Crashlytics is not supported on Windows;
/// app code guards calls with platform checks and try/catch.
class FirebaseCrashlyticsWindows {
  static void registerWith() {
    // No-op: Windows desktop is not supported by Firebase Crashlytics.
  }
}
