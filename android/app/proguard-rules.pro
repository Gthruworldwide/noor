# Flutter engine/embedding and the generated registrant must survive even if
# minification is enabled in a future release build.
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class com.noorapp.noor.MainActivity { *; }
-keep class com.noorapp.noor.GeneratedPluginRegistrant { *; }

# audio_service background service, media session and broadcast receiver are
# resolved by name from the manifest and must not be renamed or removed.
-keep class com.ryanheise.audioservice.** { *; }
-keep class * extends android.app.Service { *; }
-keep class * extends android.content.BroadcastReceiver { *; }
-keep class * extends io.flutter.embedding.android.FlutterActivity { *; }

# Native plugin entry points used during startup and offline playback.
-keep class com.sqflite.** { *; }
-keep class com.ryanheise.justaudio.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.baseflow.geolocator.** { *; }
-keep class com.bbflight.background_downloader.** { *; }
