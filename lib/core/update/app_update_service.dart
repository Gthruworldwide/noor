import 'dart:async';
import 'dart:convert';
import 'dart:developer' show log;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../app_version.dart';
import '../prefs.dart';

/// المنصة التي نختار لها حزمة التحديث المناسبة.
enum UpdatePlatform { windows, android, macOS, unsupported }

UpdatePlatform currentUpdatePlatform() {
  if (Platform.isWindows) return UpdatePlatform.windows;
  if (Platform.isAndroid) return UpdatePlatform.android;
  if (Platform.isMacOS) return UpdatePlatform.macOS;
  return UpdatePlatform.unsupported;
}

class AppUpdateException implements Exception {
  const AppUpdateException(this.message, {this.cause, this.code});

  /// يحتاج التطبيق إلى إذن تثبيت التطبيقات من إعدادات أندرويد.
  static const String installPermissionRequired = 'permission_required';

  final String message;
  final Object? cause;
  final String? code;

  @override
  String toString() => 'AppUpdateException: $message';
}

class UpdateAsset {
  const UpdateAsset({
    required this.name,
    required this.downloadUrl,
    this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int? sizeBytes;
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.tagName,
    required this.releaseNotes,
    required this.releaseUrl,
    required this.asset,
  });

  final String version;
  final String tagName;
  final String releaseNotes;
  final String releaseUrl;
  final UpdateAsset? asset;

  int? get sizeBytes => asset?.sizeBytes;
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    this.update,
    this.skippedByDataSaver = false,
    this.skippedByThrottle = false,
  });

  final String currentVersion;
  final AppUpdateInfo? update;
  final bool skippedByDataSaver;
  final bool skippedByThrottle;

  bool get hasUpdate => update != null;
  bool get skipped => skippedByDataSaver || skippedByThrottle;
}

class _SemVer {
  const _SemVer(this.major, this.minor, this.patch, this.prerelease);

  final int major;
  final int minor;
  final int patch;
  final List<String> prerelease;
}

_SemVer? _parseSemVer(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return null;
  if (value.startsWith('v') || value.startsWith('V')) {
    value = value.substring(1);
  }
  final plus = value.indexOf('+');
  if (plus >= 0) value = value.substring(0, plus);
  var prerelease = <String>[];
  final dash = value.indexOf('-');
  if (dash >= 0) {
    final pre = value.substring(dash + 1);
    if (pre.isEmpty) return null;
    prerelease = pre.split('.');
    if (prerelease.any((part) => part.isEmpty)) return null;
    value = value.substring(0, dash);
  }
  final parts = value.split('.');
  if (parts.isEmpty || parts.length > 3) return null;
  final numbers = <int>[];
  for (final part in parts) {
    if (!RegExp(r'^\d+$').hasMatch(part)) return null;
    numbers.add(int.parse(part));
  }
  while (numbers.length < 3) {
    numbers.add(0);
  }
  return _SemVer(numbers[0], numbers[1], numbers[2], prerelease);
}

int _comparePrerelease(List<String> a, List<String> b) {
  if (a.isEmpty && b.isEmpty) return 0;
  if (a.isEmpty) return 1;
  if (b.isEmpty) return -1;
  final length = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < length; i++) {
    final left = a[i];
    final right = b[i];
    final leftNumber = int.tryParse(left);
    final rightNumber = int.tryParse(right);
    int cmp;
    if (leftNumber != null && rightNumber != null) {
      cmp = leftNumber.compareTo(rightNumber);
    } else if (leftNumber != null) {
      cmp = -1;
    } else if (rightNumber != null) {
      cmp = 1;
    } else {
      cmp = left.compareTo(right);
    }
    if (cmp != 0) return cmp < 0 ? -1 : 1;
  }
  if (a.length == b.length) return 0;
  return a.length < b.length ? -1 : 1;
}

/// مقارنة SemVer: يرجع -1 إذا كان [a] أقدم، 0 إذا تساوى، 1 إذا كان أحدث.
int compareSemVer(String a, String b) {
  final left = _parseSemVer(a);
  final right = _parseSemVer(b);
  if (left == null) throw FormatException('Invalid semantic version', a);
  if (right == null) throw FormatException('Invalid semantic version', b);
  if (left.major != right.major) return left.major < right.major ? -1 : 1;
  if (left.minor != right.minor) return left.minor < right.minor ? -1 : 1;
  if (left.patch != right.patch) return left.patch < right.patch ? -1 : 1;
  return _comparePrerelease(left.prerelease, right.prerelease);
}

bool isNewerVersion(String latest, String current) {
  try {
    return compareSemVer(latest, current) > 0;
  } catch (_) {
    return false;
  }
}

/// يحوّل وسوم الإصدار مثل `v1.1.1` إلى `1.1.1` للعرض والمقارنة.
String normalizeVersionTag(String tag) {
  final trimmed = tag.trim();
  if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
    return trimmed.substring(1);
  }
  return trimmed;
}

/// يفحص أحدث إصدار على GitHub Releases ويحدد الحزمة المناسبة للمنصة الحالية.
class AppUpdateService {
  AppUpdateService({
    http.Client? client,
    Future<String> Function()? currentVersionProvider,
    Future<bool> Function()? dataSaverProvider,
    Future<int?> Function()? lastCheckProvider,
    Future<void> Function(int milliseconds)? lastCheckWriter,
    DateTime Function()? now,
    UpdatePlatform Function()? platformProvider,
  }) : _client = client ?? http.Client(),
       _currentVersionProvider = currentVersionProvider ?? readAppVersion,
       _dataSaverProvider = dataSaverProvider ?? AppPrefs.radioDataSaver,
       _lastCheckProvider = lastCheckProvider ?? AppPrefs.lastUpdateCheckAt,
       _lastCheckWriter = lastCheckWriter ?? AppPrefs.setLastUpdateCheckAt,
       _now = now ?? DateTime.now,
       _platformProvider = platformProvider ?? currentUpdatePlatform;

  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/Gthruworldwide/noor/releases/latest';
  static const Duration requestTimeout = Duration(seconds: 8);
  static const Duration autoCheckInterval = Duration(hours: 12);
  static const String windowsAssetName = 'Noor-Windows-x64.zip';
  static const String macosAssetName = 'Noor-macOS.zip';

  final http.Client _client;
  final Future<String> Function() _currentVersionProvider;
  final Future<bool> Function() _dataSaverProvider;
  final Future<int?> Function() _lastCheckProvider;
  final Future<void> Function(int milliseconds) _lastCheckWriter;
  final DateTime Function() _now;
  final UpdatePlatform Function() _platformProvider;

  /// يضبطه الفحص التلقائي عند توفر تحديث لتفتح الواجهة الحوار.
  final ValueNotifier<AppUpdateInfo?> availableUpdate =
      ValueNotifier<AppUpdateInfo?>(null);

  Future<String> currentVersion() async {
    try {
      final version = (await _currentVersionProvider()).trim();
      if (version.isNotEmpty) return normalizeVersionTag(version);
    } catch (_) {
      // نسقط إلى الثابت الاحتياطي.
    }
    return kFallbackAppVersion;
  }

  /// [manual] يتجاوز توفير البيانات وحد الـ 12 ساعة عند الضغط اليدوي.
  Future<UpdateCheckResult> checkForUpdate({bool manual = false}) async {
    final current = await currentVersion();
    final now = _now();

    if (!manual) {
      if (await _dataSaverProvider()) {
        return UpdateCheckResult(
          currentVersion: current,
          skippedByDataSaver: true,
        );
      }
      final lastMs = await _lastCheckProvider();
      if (lastMs != null) {
        final last = DateTime.fromMillisecondsSinceEpoch(lastMs);
        if (!now.isBefore(last) && now.difference(last) < autoCheckInterval) {
          return UpdateCheckResult(
            currentVersion: current,
            skippedByThrottle: true,
          );
        }
      }
    }

    await _lastCheckWriter(now.millisecondsSinceEpoch);
    final release = await _fetchLatestRelease();
    final tag = (release['tag_name'] as Object?)?.toString().trim() ?? '';
    if (tag.isEmpty) {
      throw const AppUpdateException('Missing release tag_name');
    }
    final latest = normalizeVersionTag(tag);
    if (_parseSemVer(latest) == null) {
      throw const AppUpdateException('Invalid release tag');
    }
    if (!isNewerVersion(latest, current)) {
      return UpdateCheckResult(currentVersion: current);
    }

    final releaseUrl =
        (release['html_url'] as Object?)?.toString().trim() ?? '';
    final notes = (release['body'] as Object?)?.toString() ?? '';
    final assets = _parseAssets(release['assets']);
    final asset = selectAsset(assets, _platformProvider());
    return UpdateCheckResult(
      currentVersion: current,
      update: AppUpdateInfo(
        version: latest,
        tagName: tag,
        releaseNotes: notes,
        releaseUrl: releaseUrl,
        asset: asset,
      ),
    );
  }

  /// فحص صامت بعد الإقلاع: لا يرمي أخطاء ولا يعرض شيئًا إن لم يوجد تحديث.
  Future<void> checkOnStartup() async {
    try {
      final result = await checkForUpdate(manual: false);
      if (result.update != null) {
        availableUpdate.value = result.update;
      }
    } catch (error) {
      log(
        'update check skipped · type=${error.runtimeType}',
        name: 'NoorUpdate',
      );
    }
  }

  void consumeAvailableUpdate() {
    availableUpdate.value = null;
  }

  Future<Map<String, dynamic>> _fetchLatestRelease() async {
    final uri = Uri.parse(latestReleaseApiUrl);
    if (uri.scheme != 'https') {
      throw const AppUpdateException('Update check must use HTTPS');
    }
    try {
      final response = await _client
          .get(
            uri,
            headers: const <String, String>{
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Noor-App',
              'X-GitHub-Api-Version': '2022-11-28',
            },
          )
          .timeout(requestTimeout);
      if (response.statusCode != 200) {
        throw AppUpdateException('GitHub API returned ${response.statusCode}');
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const AppUpdateException('Unexpected release payload');
      }
      return decoded;
    } on AppUpdateException {
      rethrow;
    } on TimeoutException catch (error) {
      throw AppUpdateException('Update check timed out', cause: error);
    } on SocketException catch (error) {
      throw AppUpdateException('Network unavailable', cause: error);
    } on FormatException catch (error) {
      throw AppUpdateException('Malformed release JSON', cause: error);
    } catch (error) {
      throw AppUpdateException('Update check failed', cause: error);
    }
  }

  static List<UpdateAsset> _parseAssets(Object? raw) {
    if (raw is! List) return const <UpdateAsset>[];
    final assets = <UpdateAsset>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final name = item['name']?.toString().trim() ?? '';
      final url = item['browser_download_url']?.toString().trim() ?? '';
      if (name.isEmpty || url.isEmpty) continue;
      final uri = Uri.tryParse(url);
      if (uri == null || uri.scheme != 'https') continue;
      final rawSize = item['size'];
      final size = rawSize is num ? rawSize.toInt() : int.tryParse('$rawSize');
      assets.add(UpdateAsset(name: name, downloadUrl: url, sizeBytes: size));
    }
    return assets;
  }

  /// يختار ملف الإصدار المطابق للمنصة مع اشتراط HTTPS.
  static UpdateAsset? selectAsset(
    List<UpdateAsset> assets,
    UpdatePlatform platform,
  ) {
    bool secure(UpdateAsset asset) =>
        Uri.tryParse(asset.downloadUrl)?.scheme == 'https';
    switch (platform) {
      case UpdatePlatform.windows:
        for (final asset in assets) {
          if (asset.name.toLowerCase() == windowsAssetName.toLowerCase() &&
              secure(asset)) {
            return asset;
          }
        }
        return null;
      case UpdatePlatform.android:
        for (final asset in assets) {
          if (asset.name.toLowerCase().endsWith('.apk') && secure(asset)) {
            return asset;
          }
        }
        return null;
      case UpdatePlatform.macOS:
        for (final asset in assets) {
          if (asset.name.toLowerCase() == macosAssetName.toLowerCase() &&
              secure(asset)) {
            return asset;
          }
        }
        return null;
      case UpdatePlatform.unsupported:
        return null;
    }
  }
}
