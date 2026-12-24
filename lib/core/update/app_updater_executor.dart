import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_update_service.dart';

/// ينفّذ تحميل التحديث وتطبيقه: تثبيت ذاتي على Android، وتحديث ذاتي على
/// Windows، وفتح رابط التحميل على macOS.
class AppUpdaterExecutor {
  AppUpdaterExecutor({
    http.Client? client,
    UpdatePlatform Function()? platformProvider,
    Future<bool> Function(Uri uri)? urlOpener,
    Directory Function()? tempRootProvider,
    Future<Directory> Function()? androidCacheDirProvider,
    Future<Object?> Function(String method, Object? arguments)?
    androidUpdaterInvoker,
    String? executablePath,
    int? currentProcessId,
    void Function(int exitCode)? exitApp,
  }) : _client = client ?? http.Client(),
       _platformProvider = platformProvider ?? currentUpdatePlatform,
       _urlOpener = urlOpener ?? _openExternal,
       _tempRootProvider = tempRootProvider ?? (() => Directory.systemTemp),
       _androidCacheDirProvider =
           androidCacheDirProvider ?? _defaultAndroidUpdatesDir,
       _androidUpdaterInvoker = androidUpdaterInvoker ?? _invokeAndroidUpdater,
       _executablePath = executablePath ?? Platform.resolvedExecutable,
       _currentProcessId = currentProcessId ?? pid,
       _exitApp = exitApp ?? exit;

  static const MethodChannel _updaterChannel = MethodChannel(
    'com.noorapp.noor/updater',
  );

  final http.Client _client;
  final UpdatePlatform Function() _platformProvider;
  final Future<bool> Function(Uri uri) _urlOpener;
  final Directory Function() _tempRootProvider;
  final Future<Directory> Function() _androidCacheDirProvider;
  final Future<Object?> Function(String method, Object? arguments)
  _androidUpdaterInvoker;
  final String _executablePath;
  final int _currentProcessId;
  final void Function(int exitCode) _exitApp;

  UpdatePlatform get platform => _platformProvider();

  static Future<bool> _openExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static Future<Object?> _invokeAndroidUpdater(
    String method,
    Object? arguments,
  ) => _updaterChannel.invokeMethod<Object?>(method, arguments);

  /// مجلد cache/updates على أندرويد حيث يشارك FileProvider ملف APK.
  static Future<Directory> _defaultAndroidUpdatesDir() async {
    final cache = await getTemporaryDirectory();
    return Directory('${cache.path}${Platform.pathSeparator}updates');
  }

  /// [onProgress] يعطي 0..1، أو قيمة سالبة عندما يكون الحجم غير معروف.
  Future<void> applyUpdate(
    AppUpdateInfo update, {
    required void Function(double progress) onProgress,
  }) async {
    switch (_platformProvider()) {
      case UpdatePlatform.windows:
        await _applyWindowsUpdate(update, onProgress);
      case UpdatePlatform.android:
        await _applyAndroidUpdate(update, onProgress);
      case UpdatePlatform.macOS:
      case UpdatePlatform.unsupported:
        await _openDownloadInBrowser(update);
    }
  }

  Future<void> _applyAndroidUpdate(
    AppUpdateInfo update,
    void Function(double progress) onProgress,
  ) async {
    final asset = update.asset;
    if (asset == null || !asset.name.toLowerCase().endsWith('.apk')) {
      throw const AppUpdateException('No Android update package found');
    }
    final uri = Uri.tryParse(asset.downloadUrl);
    if (uri == null || uri.scheme != 'https') {
      throw const AppUpdateException('Update link must use HTTPS');
    }

    final updatesDir = await _androidCacheDirProvider();
    await updatesDir.create(recursive: true);
    final apkFile = File(
      '${updatesDir.path}${Platform.pathSeparator}Noor-Android.apk',
    );

    // عند إعادة المحاولة بعد منح إذن التثبيت نعيد استخدام نفس الملف
    // إذا طابق حجمه المعلن، فلا نعيد تنزيل الحزمة كاملة.
    final expectedSize = asset.sizeBytes;
    final alreadyDownloaded =
        expectedSize != null &&
        expectedSize > 0 &&
        await apkFile.exists() &&
        await apkFile.length() == expectedSize;

    if (alreadyDownloaded) {
      onProgress(1);
    } else {
      onProgress(0);
      await for (final progress in downloadToFile(
        url: uri,
        destination: apkFile,
        totalBytes: expectedSize,
      )) {
        onProgress(progress);
      }
    }

    onProgress(1);
    final Object? result;
    try {
      result = await _androidUpdaterInvoker('installApk', <String, Object>{
        'path': apkFile.path,
      });
    } on PlatformException catch (error) {
      throw AppUpdateException(
        'Could not start the Android installer',
        cause: error,
      );
    }
    if (result == 'started') return;
    if (result == AppUpdateException.installPermissionRequired) {
      throw const AppUpdateException(
        'Install permission required',
        code: AppUpdateException.installPermissionRequired,
      );
    }
    throw AppUpdateException(
      'Unexpected Android installer result: ${result ?? 'null'}',
    );
  }

  Future<void> _openDownloadInBrowser(AppUpdateInfo update) async {
    final raw = update.asset?.downloadUrl ?? update.releaseUrl;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'https') {
      throw const AppUpdateException('Update link must use HTTPS');
    }
    final opened = await _urlOpener(uri);
    if (!opened) {
      throw const AppUpdateException('Could not open the download link');
    }
  }

  /// تحميل ملف مع بث نسبة التقدم؛ يتحقق من الحجم عند توفره ويمنع الروابط غير المشفرة.
  Stream<double> downloadToFile({
    required Uri url,
    required File destination,
    int? totalBytes,
  }) async* {
    if (url.scheme != 'https') {
      throw const AppUpdateException('Update download must use HTTPS');
    }
    if (await destination.exists()) {
      await destination.delete();
    }
    await destination.parent.create(recursive: true);

    final request = http.Request('GET', url);
    request.headers['User-Agent'] = 'Noor-Updater';
    late final http.StreamedResponse response;
    try {
      response = await _client
          .send(request)
          .timeout(const Duration(seconds: 15));
    } catch (error) {
      throw AppUpdateException('Could not start update download', cause: error);
    }
    if (response.statusCode != 200) {
      throw AppUpdateException(
        'Update download failed (${response.statusCode})',
      );
    }

    final expected = response.contentLength ?? totalBytes;
    final sink = destination.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 30),
      )) {
        sink.add(chunk);
        received += chunk.length;
        if (expected != null && expected > 0) {
          yield (received / expected).clamp(0.0, 1.0);
        } else {
          yield -1;
        }
      }
      await sink.flush();
      await sink.close();
    } catch (error) {
      try {
        await sink.close();
      } catch (_) {}
      try {
        if (await destination.exists()) await destination.delete();
      } catch (_) {}
      if (error is AppUpdateException) rethrow;
      throw AppUpdateException('Update download interrupted', cause: error);
    }

    if (received == 0) {
      try {
        await destination.delete();
      } catch (_) {}
      throw const AppUpdateException('Downloaded update is empty');
    }
    if (expected != null && expected > 0 && received != expected) {
      try {
        await destination.delete();
      } catch (_) {}
      throw const AppUpdateException('Downloaded update size mismatch');
    }
    yield 1.0;
  }

  Future<void> _applyWindowsUpdate(
    AppUpdateInfo update,
    void Function(double progress) onProgress,
  ) async {
    final asset = update.asset;
    if (asset == null) {
      throw const AppUpdateException('No Windows update package found');
    }
    final uri = Uri.tryParse(asset.downloadUrl);
    if (uri == null || uri.scheme != 'https') {
      throw const AppUpdateException('Update link must use HTTPS');
    }

    final tempRoot = _tempRootProvider();
    final workDir = Directory(
      '${tempRoot.path}${Platform.pathSeparator}'
      'noor_update_${DateTime.now().microsecondsSinceEpoch}',
    );
    await workDir.create(recursive: true);

    final zipFile = File(
      '${workDir.path}${Platform.pathSeparator}${asset.name}',
    );
    final extractDir = Directory(
      '${workDir.path}${Platform.pathSeparator}extracted',
    );
    var scriptLaunched = false;
    try {
      onProgress(0);
      await for (final progress in downloadToFile(
        url: uri,
        destination: zipFile,
        totalBytes: asset.sizeBytes,
      )) {
        onProgress(progress);
      }

      await extractDir.create(recursive: true);
      try {
        await extractFileToDisk(
          zipFile.path,
          extractDir.path,
          throwOnError: true,
          maxSize: 1024 * 1024 * 1024,
        );
      } catch (error) {
        throw AppUpdateException(
          'Could not extract update package',
          cause: error,
        );
      }

      final extractedExe = File(
        '${extractDir.path}${Platform.pathSeparator}noor.exe',
      );
      if (!await extractedExe.exists()) {
        throw const AppUpdateException(
          'Update package does not contain noor.exe',
        );
      }

      final targetDir = File(_executablePath).parent;
      final targetExe = File(
        '${targetDir.path}${Platform.pathSeparator}noor.exe',
      );
      if (!await targetExe.exists()) {
        throw const AppUpdateException(
          'Could not locate the installed noor.exe',
        );
      }

      final script = _buildWindowsApplyScript(
        sourceDir: extractDir.path,
        targetDir: targetDir.path,
        targetExe: targetExe.path,
        processId: _currentProcessId,
      );
      final scriptFile = File(
        '${workDir.path}${Platform.pathSeparator}apply_update.ps1',
      );
      await scriptFile.writeAsBytes(<int>[
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode(script),
      ], flush: true);
      try {
        await zipFile.delete();
      } catch (_) {}

      onProgress(1);
      await Process.start(
        'powershell.exe',
        <String>[
          '-NoProfile',
          '-ExecutionPolicy',
          'Bypass',
          '-WindowStyle',
          'Hidden',
          '-File',
          scriptFile.path,
        ],
        mode: ProcessStartMode.detached,
        workingDirectory: workDir.path,
      );
      scriptLaunched = true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      _exitApp(0);
    } catch (error) {
      if (!scriptLaunched) {
        try {
          await workDir.delete(recursive: true);
        } catch (_) {}
      }
      if (error is AppUpdateException) rethrow;
      throw AppUpdateException('Could not prepare the update', cause: error);
    }
  }

  String _buildWindowsApplyScript({
    required String sourceDir,
    required String targetDir,
    required String targetExe,
    required int processId,
  }) {
    String quote(String value) => value.replaceAll("'", "''");
    return '''
\$ErrorActionPreference = 'Stop'
\$processId = $processId
\$deadline = (Get-Date).AddSeconds(120)
while ((Get-Process -Id \$processId -ErrorAction SilentlyContinue) -and ((Get-Date) -lt \$deadline)) {
  Start-Sleep -Milliseconds 300
}
if (Get-Process -Id \$processId -ErrorAction SilentlyContinue) {
  Remove-Item -LiteralPath '${quote(sourceDir)}' -Recurse -Force -ErrorAction SilentlyContinue
  exit 1
}
Start-Sleep -Milliseconds 600
try {
  Copy-Item -Path (Join-Path '${quote(sourceDir)}' '*') -Destination '${quote(targetDir)}' -Recurse -Force
} catch {
  Remove-Item -LiteralPath '${quote(sourceDir)}' -Recurse -Force -ErrorAction SilentlyContinue
  exit 1
}
Start-Process -FilePath '${quote(targetExe)}' -WorkingDirectory '${quote(targetDir)}'
Remove-Item -LiteralPath '${quote(sourceDir)}' -Recurse -Force -ErrorAction SilentlyContinue
''';
  }
}
