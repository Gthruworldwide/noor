/// No-op Windows registration. The app initializes sqflite_common_ffi manually.
class SqfliteWindows {
  /// Registers the Windows plugin. No-op; databaseFactory is set by the app.
  static void registerWith() {}
}
