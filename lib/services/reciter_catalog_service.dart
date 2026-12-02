import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Remote reciter catalog (Firebase Hosting). Background sync only.
const String kRemoteRecitersCatalogUrl =
    'https://gen-lang-client-0162559577.web.app/reciters_catalog.json';

class ReciterCatalogEntry {
  final String id;
  final String nameAr;
  final String styleAr;
  final String baseUrl; // contains {SSS}
  final String verseBaseUrl; // contains {SSSAAA}

  const ReciterCatalogEntry({
    required this.id,
    required this.nameAr,
    required this.styleAr,
    required this.baseUrl,
    required this.verseBaseUrl,
  });

  factory ReciterCatalogEntry.fromJson(Map<String, dynamic> j) => ReciterCatalogEntry(
        id: j['id'] as String? ?? '',
        nameAr: j['nameAr'] as String? ?? '',
        styleAr: j['styleAr'] as String? ?? '',
        baseUrl: j['baseUrl'] as String? ?? '',
        verseBaseUrl: j['verseBaseUrl'] as String? ?? '',
      );

  String surahUrl(int surahNumber) =>
      baseUrl.replaceAll('{SSS}', surahNumber.toString().padLeft(3, '0'));

  String verseUrl(int surahNumber, int ayahNumber) => verseBaseUrl
      .replaceAll('{SSSAAA}',
          '${surahNumber.toString().padLeft(3, '0')}${ayahNumber.toString().padLeft(3, '0')}')
      .replaceAll('{SSS}', surahNumber.toString().padLeft(3, '0'))
      .replaceAll('{AAA}', ayahNumber.toString().padLeft(3, '0'));

  bool get isValid =>
      id.isNotEmpty &&
      baseUrl.startsWith('https://') &&
      baseUrl.contains('{SSS}');
}

class ReciterCatalog {
  final int version;
  final List<ReciterCatalogEntry> reciters;
  const ReciterCatalog({required this.version, required this.reciters});

  factory ReciterCatalog.fromJson(Map<String, dynamic> j) {
    final reciters = (j['reciters'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ReciterCatalogEntry.fromJson)
        .where((e) => e.isValid)
        .toList(growable: false);
    return ReciterCatalog(
      version: (j['version'] as num?)?.toInt() ?? 1,
      reciters: reciters,
    );
  }
}

class ReciterCatalogService {
  ReciterCatalogService({http.Client? client}) : _client = client ?? http.Client();

  static const String assetPath = 'assets/data/quran/reciters_catalog.json';
  static const String cacheFileName = 'reciters_catalog_cached.json';

  final http.Client _client;
  ReciterCatalog? _memory;
  Future<ReciterCatalog>? _loading;

  Future<ReciterCatalog> load() {
    final inFlight = _loading;
    if (inFlight != null) return inFlight;
    final f = _loadInternal();
    _loading = f;
    return f.whenComplete(() => _loading = null);
  }

  Future<ReciterCatalog> _loadInternal() async {
    final mem = _memory;
    if (mem != null) return mem;
    // 1) local cache in app documents (fast, offline-updated)
    try {
      final file = await _cacheFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final catalog = ReciterCatalog.fromJson(decoded);
          if (catalog.reciters.isNotEmpty) {
            _memory = catalog;
            _backgroundRemoteSync(localVersion: catalog.version, hasCache: true);
            return catalog;
          }
        }
      }
    } catch (_) {}
    // 2) bundled asset (instant, zero network)
    final catalog = await _loadAsset();
    _memory = catalog;
    _backgroundRemoteSync(localVersion: catalog.version, hasCache: false);
    return catalog;
  }

  Future<ReciterCatalog> _loadAsset() async {
    final raw = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return ReciterCatalog.fromJson(decoded);
  }

  Future<File> _cacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}${Platform.pathSeparator}$cacheFileName');
  }

  void _backgroundRemoteSync({required int localVersion, required bool hasCache}) {
    final url = kRemoteRecitersCatalogUrl.trim();
    if (url.isEmpty) return;
    // fire-and-forget; never blocks UI/startup
    Future<void>(() async {
      try {
        final uri = Uri.tryParse(url);
        if (uri == null || !uri.isScheme('HTTPS')) return;
        final res = await _client.get(uri).timeout(const Duration(seconds: 5));
        if (res.statusCode != 200) return;
        final decoded = jsonDecode(res.body);
        if (decoded is! Map<String, dynamic>) return;
        final remote = ReciterCatalog.fromJson(decoded);
        if (remote.reciters.isEmpty) return;
        final shouldSave = !hasCache || remote.version > localVersion;
        if (!shouldSave) return;
        final file = await _cacheFile();
        await file.writeAsString(jsonEncode(decoded), flush: true);
        _memory = remote;
      } catch (_) {
        // silent: offline-first
      }
    });
  }
}
