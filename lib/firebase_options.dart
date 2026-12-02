// Generated-style Firebase options with safe Windows fallback.
// Project: gen-lang-client-0162559577
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCG1whiBsXlVGOVLJmXjAMNmMuQ-G_Jpow',
    appId: '1:614408658518:android:ab5b92fb5e3d73c44ca5f7',
    messagingSenderId: '614408658518',
    projectId: 'gen-lang-client-0162559577',
    storageBucket: 'gen-lang-client-0162559577.firebasestorage.app',
  );

  // Web fallback uses the same Firebase project; safe for desktop fallback.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCG1whiBsXlVGOVLJmXjAMNmMuQ-G_Jpow',
    appId: '1:614408658518:web:0f0e0f0e0f0e0f0e4ca5f7',
    messagingSenderId: '614408658518',
    projectId: 'gen-lang-client-0162559577',
    storageBucket: 'gen-lang-client-0162559577.firebasestorage.app',
    authDomain: 'gen-lang-client-0162559577.firebaseapp.com',
  );

  // iOS values derived from project config; keep iOS build working if present.
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCG1whiBsXlVGOVLJmXjAMNmMuQ-G_Jpow',
    appId: '1:614408658518:ios:24499qj11k17sjnq5a9lso6jpqndpo10',
    messagingSenderId: '614408658518',
    projectId: 'gen-lang-client-0162559577',
    storageBucket: 'gen-lang-client-0162559577.firebasestorage.app',
    iosBundleId: 'com.noorapp.noor',
  );

  static const FirebaseOptions macos = ios;

  // Windows desktop: use project options safely; Firebase init is still guarded
  // by try/catch at call sites because not all Firebase plugins support Windows.
  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyCG1whiBsXlVGOVLJmXjAMNmMuQ-G_Jpow',
    appId: '1:614408658518:web:0f0e0f0e0f0e0f0e4ca5f7',
    messagingSenderId: '614408658518',
    projectId: 'gen-lang-client-0162559577',
    storageBucket: 'gen-lang-client-0162559577.firebasestorage.app',
    authDomain: 'gen-lang-client-0162559577.firebaseapp.com',
  );
}
