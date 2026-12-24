import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../firebase_options.dart';

bool get _supportsRemoteConfig =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class RemoteConfigService {
  RemoteConfigService._();
  static final RemoteConfigService instance = RemoteConfigService._();

  static const defaults = <String, dynamic>{
    'disabled_reciters': '[]',
    'backup_audio_host': '',
    'announcement_ar': '',
  };

  FirebaseRemoteConfig? _rc;
  bool _ready = false;
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  bool get isReady => _ready;

  List<String> get disabledReciters {
    final raw =
        _rc?.getString('disabled_reciters') ??
        defaults['disabled_reciters'] as String;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  String get backupAudioHost =>
      (_rc?.getString('backup_audio_host') ?? '').trim();
  String get announcementAr => (_rc?.getString('announcement_ar') ?? '').trim();

  Future<void> start() async {
    if (_ready) return;
    if (!_supportsRemoteConfig) {
      _ready = true; // safe defaults only on unsupported platforms
      revision.value++;
      return;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      final rc = FirebaseRemoteConfig.instance;
      await rc.setDefaults(defaults.map((k, v) => MapEntry(k, v as Object)));
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 5),
          minimumFetchInterval: const Duration(hours: 12),
        ),
      );
      // activate cached values immediately (offline-first)
      await rc.activate();
      _rc = rc;
      _ready = true;
      revision.value++;
      // background refresh
      Future<void>(() async {
        try {
          await rc.fetchAndActivate();
          revision.value++;
        } catch (_) {}
      });
    } on MissingPluginException {
      _ready = true;
      revision.value++;
    } catch (_) {
      // safe defaults only
    }
  }
}
