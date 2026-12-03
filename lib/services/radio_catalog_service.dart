import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

const String kRemoteRadioCatalogUrl =
    'https://gen-lang-client-0162559577.web.app/radio_stations.json';

class RadioStation {
  final String id;
  final String nameAr;
  final String descriptionAr;
  final String url;
  final bool featured;

  const RadioStation({
    required this.id,
    required this.nameAr,
    required this.descriptionAr,
    required this.url,
    required this.featured,
  });

  factory RadioStation.fromJson(Map<String, dynamic> j) => RadioStation(
        id: j['id'] as String? ?? '',
        nameAr: j['nameAr'] as String? ?? '',
        descriptionAr: j['descriptionAr'] as String? ?? '',
        url: j['url'] as String? ?? '',
        featured: j['featured'] == true,
      );

  bool get isValid =>
      id.isNotEmpty && nameAr.isNotEmpty && url.startsWith('https://');
}

class RadioCatalog {
  final int version;
  final List<RadioStation> stations;
  const RadioCatalog({required this.version, required this.stations});

  factory RadioCatalog.fromJson(Map<String, dynamic> j) {
    final stations = (j['stations'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RadioStation.fromJson)
        .where((s) => s.isValid)
        .toList(growable: false);
    return RadioCatalog(
      version: (j['version'] as num?)?.toInt() ?? 1,
      stations: stations,
    );
  }
}

class RadioCatalogService {
  RadioCatalogService({http.Client? client}) : _client = client ?? http.Client();

  static const String assetPath = 'assets/data/quran/radio_stations.json';
  static const String cacheFileName = 'radio_stations_cached.json';
  static const String manifestUrl =
      'https://gen-lang-client-0162559577.web.app/manifest.json';

  final http.Client _client;
  RadioCatalog? _memory;
  Future<RadioCatalog>? _loading;

  Future<RadioCatalog> load() {
    final inFlight = _loading;
    if (inFlight != null) return inFlight;
    final f = _loadInternal();
    _loading = f;
    return f.whenComplete(() => _loading = null);
  }

  Future<RadioCatalog> _loadInternal() async {
    final mem = _memory;
    if (mem != null) return mem;
    try {
      final file = await _cacheFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final catalog = RadioCatalog.fromJson(decoded);
          if (catalog.stations.isNotEmpty) {
            _memory = catalog;
            _backgroundRemoteSync(localVersion: catalog.version, hasCache: true);
            return catalog;
          }
        }
      }
    } catch (_) {}
    final catalog = await _loadAsset();
    _memory = catalog;
    _backgroundRemoteSync(localVersion: catalog.version, hasCache: false);
    return catalog;
  }

  Future<RadioCatalog> _loadAsset() async {
    final raw = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return RadioCatalog.fromJson(decoded);
  }

  Future<File> _cacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}${Platform.pathSeparator}$cacheFileName');
  }

  void _backgroundRemoteSync({required int localVersion, required bool hasCache}) {
    Future<void>(() async {
      try {
        int remoteV = localVersion;
        bool shouldFetch = !hasCache;
        final mUri = Uri.tryParse(manifestUrl);
        if (mUri != null && mUri.isScheme('https')) {
          final mRes = await _client.get(mUri).timeout(const Duration(seconds: 5));
          if (mRes.statusCode == 200) {
            final mDec = jsonDecode(mRes.body);
            if (mDec is Map<String, dynamic>) {
              remoteV = (mDec['radio_v'] as num?)?.toInt() ?? localVersion;
              if (remoteV > localVersion) shouldFetch = true;
            }
          }
        }
        if (!shouldFetch) return;
        final cUri = Uri.tryParse(kRemoteRadioCatalogUrl);
        if (cUri == null || !cUri.isScheme('https')) return;
        final res = await _client.get(cUri).timeout(const Duration(seconds: 5));
        if (res.statusCode != 200) return;
        final decoded = jsonDecode(res.body);
        if (decoded is! Map<String, dynamic>) return;
        final remote = RadioCatalog.fromJson(decoded);
        if (remote.stations.isEmpty) return;
        final file = await _cacheFile();
        await file.writeAsString(jsonEncode(decoded), flush: true);
        _memory = remote;
      } catch (_) {
        // silent: offline-first
      }
    });
  }
}
