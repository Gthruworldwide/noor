import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';

import '../core/prefs.dart';
import '../firebase_options.dart';

/// Offline-first sync: local writes are immediate; Firestore mirror is async.
/// Never blocks UI. If Firebase is unavailable/offline, local state still works.
class UserSyncService {
  UserSyncService._();
  static final UserSyncService instance = UserSyncService._();

  FirebaseFirestore? _db;
  String? _uid;
  bool _starting = false;
  bool _ready = false;
  StreamSubscription<User?>? _authSub;

  bool get isReady => _ready && _uid != null;

  Future<void> start() async {
    if (_ready || _starting) return;
    _starting = true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      final db = FirebaseFirestore.instance;
      db.settings = const Settings(persistenceEnabled: true);
      _db = db;
      _authSub = FirebaseAuth.instance.authStateChanges().listen((u) {
        _uid = u?.uid;
      });
      final current = FirebaseAuth.instance.currentUser;
      if (current != null) {
        _uid = current.uid;
      } else {
        // background anonymous sign-in; never block UI
        unawaited(
          FirebaseAuth.instance
              .signInAnonymously()
              .then((cred) {
                _uid = cred.user?.uid;
              })
              .catchError((_) {}),
        );
      }
      _ready = true;
      // pull remote once in background (merge into local if newer)
      unawaited(_pullRemote());
    } on MissingPluginException {
      // Desktop platform without Firebase plugin support: local-only mode.
    } catch (_) {
      // offline/no Firebase config: local-only mode
    } finally {
      _starting = false;
    }
  }

  DocumentReference<Map<String, dynamic>>? _doc() {
    final uid = _uid ?? FirebaseAuth.instance.currentUser?.uid;
    final db = _db;
    if (uid == null || db == null) return null;
    return db.collection('users').doc(uid).collection('state').doc('progress');
  }

  Future<void> _pullRemote() async {
    try {
      final doc = _doc();
      if (doc == null) return;
      final snap = await doc
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 6));
      final data = snap.data();
      if (data == null) return;
      await _mergeBookmark(data['khatmah'] as Map?);
      await _mergeAthkarFavorites(data['athkarFavorites']);
      await _mergeHifzRanges(data['hifzRanges']);
    } catch (_) {}
  }

  Future<void> _mergeBookmark(Map? remote) async {
    if (remote == null) return;
    final surah = (remote['surahNumber'] as num?)?.toInt();
    final ayah = (remote['ayahNumber'] as num?)?.toInt();
    final updatedAt = (remote['updatedAt'] as num?)?.toInt() ?? 0;
    if (surah == null || ayah == null || surah < 1 || ayah < 1) return;
    final localTs = await AppPrefs.khatmahUpdatedAt();
    if (updatedAt > localTs) {
      await AppPrefs.saveLastPosition(surah, ayah, updatedAtMs: updatedAt);
    }
  }

  Future<void> _mergeAthkarFavorites(dynamic remote) async {
    if (remote is! List) return;
    final remoteIds = remote.whereType<String>().toSet();
    final local = await AppPrefs.athkarFavorites();
    if (remoteIds.isEmpty && local.isEmpty) return;
    // union merge (safe, no data loss)
    final merged = {...local, ...remoteIds};
    await AppPrefs.setAthkarFavorites(merged.toList());
  }

  Future<void> _mergeHifzRanges(dynamic remote) async {
    if (remote is! List) return;
    final local = await AppPrefs.hifzRanges();
    final byKey = <String, Map<String, dynamic>>{
      for (final r in local) _hifzKey(r): Map<String, dynamic>.from(r),
    };
    for (final r in remote) {
      if (r is! Map) continue;
      final m = Map<String, dynamic>.from(r);
      final key = _hifzKey(m);
      final ts = (m['updatedAt'] as num?)?.toInt() ?? 0;
      final localTs = (byKey[key]?['updatedAt'] as num?)?.toInt() ?? 0;
      if (!byKey.containsKey(key) || ts >= localTs) byKey[key] = m;
    }
    await AppPrefs.setHifzRanges(byKey.values.toList());
  }

  String _hifzKey(Map m) => '${m['surah']}:${m['from']}:${m['to']}';

  Future<void> syncBookmark({
    required int surahNumber,
    required int ayahNumber,
    required int updatedAtMs,
  }) async {
    await _patch({
      'khatmah': {
        'surahNumber': surahNumber,
        'ayahNumber': ayahNumber,
        'updatedAt': updatedAtMs,
      },
    });
  }

  Future<void> syncAthkarFavorites(List<String> ids) async {
    await _patch({
      'athkarFavorites': ids,
      'athkarFavoritesUpdatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> syncHifzRanges(List<Map<String, dynamic>> ranges) async {
    await _patch({
      'hifzRanges': ranges,
      'hifzUpdatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> _patch(Map<String, dynamic> data) async {
    try {
      final doc = _doc();
      if (doc == null) {
        // try to start auth in background and skip; next local change will sync
        unawaited(start());
        return;
      }
      await doc.set(data, SetOptions(merge: true));
    } catch (_) {}
  }

  void dispose() {
    _authSub?.cancel();
  }
}
