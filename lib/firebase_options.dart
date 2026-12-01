// Generated for FlutterFire, then rewritten so that no project identifiers or
// API keys live in Dart or Git. Supply every value at build time, for example:
//
// flutter build apk --release \
//   --dart-define=FIREBASE_ANDROID_API_KEY=... \
//   --dart-define=FIREBASE_ANDROID_APP_ID=... \
//   --dart-define=FIREBASE_PROJECT_ID=... \
//   --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
//   --dart-define=FIREBASE_STORAGE_BUCKET=...
//
// The same applies to iOS with FIREBASE_IOS_* defines. The Worker remains the
// default AI provider; these values are only needed when NOOR_AI_PROVIDER=firebase.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  const DefaultFirebaseOptions._();

  static const String _androidApiKey = String.fromEnvironment(
    'FIREBASE_ANDROID_API_KEY',
  );
  static const String _androidAppId = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
  );
  static const String _iosApiKey = String.fromEnvironment(
    'FIREBASE_IOS_API_KEY',
  );
  static const String _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const String _iosClientId = String.fromEnvironment(
    'FIREBASE_IOS_CLIENT_ID',
  );
  static const String _iosBundleId = String.fromEnvironment(
    'FIREBASE_IOS_BUNDLE_ID',
  );
  static const String _projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const String _messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );

  /// True only when the build was given the values needed by the current platform.
  static bool get isConfigured {
    if (kIsWeb) return false;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return _androidApiKey.isNotEmpty &&
            _androidAppId.isNotEmpty &&
            _projectId.isNotEmpty &&
            _messagingSenderId.isNotEmpty;
      case TargetPlatform.iOS:
        return _iosApiKey.isNotEmpty &&
            _iosAppId.isNotEmpty &&
            _iosBundleId.isNotEmpty &&
            _projectId.isNotEmpty &&
            _messagingSenderId.isNotEmpty;
      default:
        return false;
    }
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'Firebase AI Logic is not configured for web in Noor.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'Firebase AI Logic is configured for Android and iOS only.',
        );
    }
  }

  static FirebaseOptions get android {
    if (_androidApiKey.isEmpty ||
        _androidAppId.isEmpty ||
        _projectId.isEmpty ||
        _messagingSenderId.isEmpty) {
      throw StateError(
        'Firebase Android options missing. Pass FIREBASE_ANDROID_API_KEY, '
        'FIREBASE_ANDROID_APP_ID, FIREBASE_PROJECT_ID and '
        'FIREBASE_MESSAGING_SENDER_ID with --dart-define.',
      );
    }
    return FirebaseOptions(
      apiKey: _androidApiKey,
      appId: _androidAppId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
    );
  }

  static FirebaseOptions get ios {
    if (_iosApiKey.isEmpty ||
        _iosAppId.isEmpty ||
        _iosBundleId.isEmpty ||
        _projectId.isEmpty ||
        _messagingSenderId.isEmpty) {
      throw StateError(
        'Firebase iOS options missing. Pass FIREBASE_IOS_API_KEY, '
        'FIREBASE_IOS_APP_ID, FIREBASE_IOS_BUNDLE_ID, FIREBASE_PROJECT_ID and '
        'FIREBASE_MESSAGING_SENDER_ID with --dart-define.',
      );
    }
    return FirebaseOptions(
      apiKey: _iosApiKey,
      appId: _iosAppId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      iosClientId: _iosClientId.isEmpty ? null : _iosClientId,
      iosBundleId: _iosBundleId,
    );
  }
}
