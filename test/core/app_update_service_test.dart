import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/core/prefs.dart';
import 'package:noor/core/update/app_update_service.dart';
import 'package:noor/core/update/app_updater_executor.dart';

const _releaseAssets = [
  {
    'name': 'Noor-Windows-x64.zip',
    'browser_download_url': 'https://github.com/Gthruworldwide/noor/releases/download/v1.1.1/Noor-Windows-x64.zip',
    'size': 30201625,
  },
  {
    'name': 'Noor-macOS.zip',
    'browser_download_url': 'https://github.com/Gthruworldwide/noor/releases/download/v1.1.1/Noor-macOS.zip',
    'size': 12345678,
  },
  {
    'name': 'Noor-Android.apk',
    'browser_download_url': 'https://github.com/Gthruworldwide/noor/releases/download/v1.1.1/Noor-Android.apk',
    'size': 85000000,
  },
];

String _releaseJson({
  String tag = 'v1.1.1',
  String body = 'Improvements and fixes',
  List<Map<String, Object?>> assets = _releaseAssets,
}) {
  return jsonEncode({
    'tag_name': tag,
    'body': body,
    'html_url': 'https://github.com/Gthruworldwide/noor/releases/tag/$tag',
    'assets': assets,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SemVer comparison', () {
    test('orders patch, minor and major versions numerically', () {
      expect(compareSemVer('1.1.0', '1.1.1'), -1);
      expect(compareSemVer('1.1.1', '1.1.0'), 1);
      expect(compareSemVer('1.1.0', '1.1.0'), 0);
      expect(compareSemVer('1.10.0', '1.9.9'), 1);
      expect(compareSemVer('2.0.0', '1.99.99'), 1);
    });

    test('accepts v prefix and ignores build metadata', () {
      expect(compareSemVer('v1.2.3', '1.2.3'), 0);
      expect(compareSemVer('1.2.3+5', '1.2.3+9'), 0);
      expect(compareSemVer('V1.2.4', 'v1.2.3'), 1);
    });

    test('handles pre-release identifiers by SemVer rules', () {
      expect(compareSemVer('1.1.0-beta', '1.1.0'), -1);
      expect(compareSemVer('1.1.0-alpha', '1.1.0-beta'), -1);
      expect(compareSemVer('1.1.0-beta.2', '1.1.0-beta.10'), -1);
      expect(compareSemVer('1.1.0-rc.1', '1.1.0-rc.1'), 0);
    });

    test('isNewerVersion reports only newer valid versions', () {
      expect(isNewerVersion('1.1.1', '1.1.0'), isTrue);
      expect(isNewerVersion('v1.1.0', '1.1.0'), isFalse);
      expect(isNewerVersion('1.0.9', '1.1.0'), isFalse);
      expect(isNewerVersion('not-a-version', '1.1.0'), isFalse);
    });

    test('rejects invalid versions', () {
      expect(() => compareSemVer('1.x.0', '1.1.0'), throwsFormatException);
      expect(() => compareSemVer('1.1.0', ''), throwsFormatException);
    });
  });

  group('Platform asset selection', () {
    const assets = [
      UpdateAsset(
        name: 'Noor-macOS.zip',
        downloadUrl: 'https://example.com/Noor-macOS.zip',
        sizeBytes: 10,
      ),
      UpdateAsset(
        name: 'Noor-Windows-x64.zip',
        downloadUrl: 'https://example.com/Noor-Windows-x64.zip',
        sizeBytes: 20,
      ),
      UpdateAsset(
        name: 'Noor-Android.apk',
        downloadUrl: 'https://example.com/Noor-Android.apk',
        sizeBytes: 30,
      ),
    ];

    test('selects the right asset for each platform', () {
      expect(
        AppUpdateService.selectAsset(assets, UpdatePlatform.windows)?.name,
        'Noor-Windows-x64.zip',
      );
      expect(
        AppUpdateService.selectAsset(assets, UpdatePlatform.android)?.name,
        'Noor-Android.apk',
      );
      expect(
        AppUpdateService.selectAsset(assets, UpdatePlatform.macOS)?.name,
        'Noor-macOS.zip',
      );
      expect(
        AppUpdateService.selectAsset(assets, UpdatePlatform.unsupported),
        isNull,
      );
    });

    test('returns null when no matching platform asset exists', () {
      const onlyMac = [
        UpdateAsset(
          name: 'Noor-macOS.zip',
          downloadUrl: 'https://example.com/Noor-macOS.zip',
        ),
      ];
      expect(
        AppUpdateService.selectAsset(onlyMac, UpdatePlatform.windows),
        isNull,
      );
      expect(
        AppUpdateService.selectAsset(onlyMac, UpdatePlatform.android),
        isNull,
      );
    });

    test('ignores non-HTTPS asset URLs', () {
      const insecure = [
        UpdateAsset(
          name: 'Noor-Windows-x64.zip',
          downloadUrl: 'http://example.com/Noor-Windows-x64.zip',
        ),
      ];
      expect(
        AppUpdateService.selectAsset(insecure, UpdatePlatform.windows),
        isNull,
      );
    });
  });

  group('AppUpdateService checks', () {
    test('returns update details when a newer version exists', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response(
          _releaseJson(),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final written = <int>[];
      final now = DateTime(2026, 12, 24, 12);
      final service = AppUpdateService(
        client: client,
        currentVersionProvider: () async => '1.1.0',
        dataSaverProvider: () async => false,
        lastCheckProvider: () async => null,
        lastCheckWriter: (ms) async => written.add(ms),
        now: () => now,
        platformProvider: () => UpdatePlatform.windows,
      );

      final result = await service.checkForUpdate(manual: false);

      expect(result.hasUpdate, isTrue);
      expect(result.skipped, isFalse);
      expect(result.update!.version, '1.1.1');
      expect(result.update!.tagName, 'v1.1.1');
      expect(result.update!.releaseNotes, 'Improvements and fixes');
      expect(result.update!.asset!.name, 'Noor-Windows-x64.zip');
      expect(result.update!.asset!.downloadUrl, startsWith('https://'));
      expect(result.update!.asset!.sizeBytes, 30201625);
      expect(requests, hasLength(1));
      expect(
        requests.single.url.toString(),
        AppUpdateService.latestReleaseApiUrl,
      );
      expect(requests.single.url.scheme, 'https');
      expect(requests.single.headers['User-Agent'], 'Noor-App');
      expect(written, [now.millisecondsSinceEpoch]);
    });

    test('reports no update when release is same or older', () async {
      final client = MockClient(
        (_) async => http.Response(_releaseJson(tag: 'v1.1.0'), 200),
      );
      final service = AppUpdateService(
        client: client,
        currentVersionProvider: () async => '1.1.0',
        dataSaverProvider: () async => false,
        lastCheckProvider: () async => null,
        lastCheckWriter: (_) async {},
        platformProvider: () => UpdatePlatform.windows,
      );

      final result = await service.checkForUpdate(manual: false);
      expect(result.hasUpdate, isFalse);
      expect(result.update, isNull);
    });

    test('automatic check is skipped when data saver is enabled', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response(_releaseJson(), 200);
      });
      final written = <int>[];
      final service = AppUpdateService(
        client: client,
        currentVersionProvider: () async => '1.1.0',
        dataSaverProvider: () async => true,
        lastCheckProvider: () async => null,
        lastCheckWriter: (ms) async => written.add(ms),
        platformProvider: () => UpdatePlatform.windows,
      );

      final result = await service.checkForUpdate(manual: false);
      expect(result.skippedByDataSaver, isTrue);
      expect(result.hasUpdate, isFalse);
      expect(calls, 0);
      expect(written, isEmpty);

      // Manual check ignores data saver.
      final manual = await service.checkForUpdate(manual: true);
      expect(manual.hasUpdate, isTrue);
      expect(calls, 1);
      expect(written, hasLength(1));
    });

    test('automatic check runs at most once every 12 hours', () async {
      final now = DateTime(2026, 12, 24, 12);
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response(_releaseJson(), 200);
      });
      var lastCheck = now
          .subtract(const Duration(hours: 1))
          .millisecondsSinceEpoch;
      final service = AppUpdateService(
        client: client,
        currentVersionProvider: () async => '1.1.0',
        dataSaverProvider: () async => false,
        lastCheckProvider: () async => lastCheck,
        lastCheckWriter: (ms) async => lastCheck = ms,
        now: () => now,
        platformProvider: () => UpdatePlatform.macOS,
      );

      final throttled = await service.checkForUpdate(manual: false);
      expect(throttled.skippedByThrottle, isTrue);
      expect(throttled.hasUpdate, isFalse);
      expect(calls, 0);

      // Older than 12 hours allows an automatic check.
      lastCheck = now
          .subtract(const Duration(hours: 13))
          .millisecondsSinceEpoch;
      final allowed = await service.checkForUpdate(manual: false);
      expect(allowed.skippedByThrottle, isFalse);
      expect(allowed.hasUpdate, isTrue);
      expect(allowed.update!.asset!.name, 'Noor-macOS.zip');
      expect(calls, 1);
      expect(lastCheck, now.millisecondsSinceEpoch);

      // Manual check bypasses the throttle.
      final manual = await service.checkForUpdate(manual: true);
      expect(manual.hasUpdate, isTrue);
      expect(calls, 2);
    });

    test('throws AppUpdateException on HTTP and parse failures', () async {
      final failing = AppUpdateService(
        client: MockClient((_) async => http.Response('error', 500)),
        currentVersionProvider: () async => '1.1.0',
        dataSaverProvider: () async => false,
        lastCheckProvider: () async => null,
        lastCheckWriter: (_) async {},
        platformProvider: () => UpdatePlatform.windows,
      );
      await expectLater(
        failing.checkForUpdate(manual: true),
        throwsA(isA<AppUpdateException>()),
      );

      final malformed = AppUpdateService(
        client: MockClient((_) async => http.Response('not json', 200)),
        currentVersionProvider: () async => '1.1.0',
        dataSaverProvider: () async => false,
        lastCheckProvider: () async => null,
        lastCheckWriter: (_) async {},
        platformProvider: () => UpdatePlatform.windows,
      );
      await expectLater(
        malformed.checkForUpdate(manual: true),
        throwsA(isA<AppUpdateException>()),
      );
    });
  });

  group('Android installer flow', () {
    test(
      'downloads the APK into cache/updates with progress and installs it',
      () async {
        final temp = await Directory.systemTemp.createTemp('noor_android_upd_');
        addTearDown(() async {
          if (await temp.exists()) await temp.delete(recursive: true);
        });
        final apkBytes = utf8.encode('fake-apk-data');
        var requests = 0;
        final client = MockClient((request) async {
          requests++;
          return http.Response.bytes(
            apkBytes,
            200,
            headers: {'content-length': '${apkBytes.length}'},
          );
        });
        final calls = <(String, Object?)>[];
        final executor = AppUpdaterExecutor(
          client: client,
          platformProvider: () => UpdatePlatform.android,
          androidCacheDirProvider: () async => Directory(
            '${temp.path}${Platform.pathSeparator}cache'
            '${Platform.pathSeparator}updates',
          ),
          androidUpdaterInvoker: (method, arguments) async {
            calls.add((method, arguments));
            return 'started';
          },
        );
        final update = AppUpdateInfo(
          version: '1.1.1',
          tagName: 'v1.1.1',
          releaseNotes: 'notes',
          releaseUrl:
              'https://github.com/Gthruworldwide/noor/releases/tag/v1.1.1',
          asset: UpdateAsset(
            name: 'Noor-Android.apk',
            downloadUrl: 'https://github.com/Gthruworldwide/noor/releases/download/v1.1.1/Noor-Android.apk',
            sizeBytes: apkBytes.length,
          ),
        );

        final progress = <double>[];
        await executor.applyUpdate(update, onProgress: progress.add);

        expect(requests, 1);
        expect(progress, isNotEmpty);
        expect(progress.first, 0);
        expect(progress.last, 1.0);
        final apk = File(
          '${temp.path}${Platform.pathSeparator}cache'
          '${Platform.pathSeparator}updates'
          '${Platform.pathSeparator}Noor-Android.apk',
        );
        expect(await apk.exists(), isTrue);
        expect(await apk.readAsBytes(), apkBytes);
        expect(calls, hasLength(1));
        expect(calls.single.$1, 'installApk');
        final arguments = calls.single.$2! as Map;
        expect(arguments['path'], apk.path);
      },
    );

    test(
      'permission requirement is surfaced and retry reuses the downloaded APK',
      () async {
        final temp = await Directory.systemTemp.createTemp(
          'noor_android_perm_',
        );
        addTearDown(() async {
          if (await temp.exists()) await temp.delete(recursive: true);
        });
        final apkBytes = utf8.encode('fake-apk-data');
        var requests = 0;
        var nativeResult = 'permission_required';
        final client = MockClient((_) async {
          requests++;
          return http.Response.bytes(
            apkBytes,
            200,
            headers: {'content-length': '${apkBytes.length}'},
          );
        });
        final executor = AppUpdaterExecutor(
          client: client,
          platformProvider: () => UpdatePlatform.android,
          androidCacheDirProvider: () async =>
              Directory('${temp.path}${Platform.pathSeparator}updates'),
          androidUpdaterInvoker: (_, _) async => nativeResult,
        );
        final update = AppUpdateInfo(
          version: '1.1.1',
          tagName: 'v1.1.1',
          releaseNotes: '',
          releaseUrl:
              'https://github.com/Gthruworldwide/noor/releases/tag/v1.1.1',
          asset: UpdateAsset(
            name: 'Noor-Android.apk',
            downloadUrl: 'https://github.com/Gthruworldwide/noor/releases/download/v1.1.1/Noor-Android.apk',
            sizeBytes: apkBytes.length,
          ),
        );

        await expectLater(
          executor.applyUpdate(update, onProgress: (_) {}),
          throwsA(
            isA<AppUpdateException>().having(
              (error) => error.code,
              'code',
              AppUpdateException.installPermissionRequired,
            ),
          ),
        );
        expect(requests, 1);

        nativeResult = 'started';
        await executor.applyUpdate(update, onProgress: (_) {});
        expect(requests, 1);
      },
    );
  });

  test('last update check timestamp is persisted in preferences', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await AppPrefs.lastUpdateCheckAt(), isNull);
    await AppPrefs.setLastUpdateCheckAt(1766550000000);
    expect(await AppPrefs.lastUpdateCheckAt(), 1766550000000);
  });
}
