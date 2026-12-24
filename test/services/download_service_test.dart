import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:noor/core/db.dart';
import 'package:noor/core/models.dart';
import 'package:noor/services/download_service.dart';
import 'package:noor/services/notification_service.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);
  final Directory root;
  @override
  Future<String?> getApplicationDocumentsPath() async => root.path;
}

class _NoopNotificationPlatform extends FlutterLocalNotificationsPlatform {
  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    String? payload,
  }) async {}
  @override
  Future<void> cancel({required int id}) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required tz.TZDateTime scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {}
}

class _WifiProbe implements ConnectivityProbe {
  const _WifiProbe();
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => const [
    ConnectivityResult.wifi,
  ];
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream<List<ConnectivityResult>>.empty();
}

class _NoneProbe implements ConnectivityProbe {
  const _NoneProbe();
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => const [
    ConnectivityResult.none,
  ];
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream<List<ConnectivityResult>>.empty();
}

class _MockDioAdapter implements HttpClientAdapter {
  _MockDioAdapter(this.handler);
  final Future<ResponseBody> Function(
    RequestOptions options,
    Future<void>? cancelFuture,
  )
  handler;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options, cancelFuture);
  }
}

List<int> _mp3Bytes() => <int>[
  0x49,
  0x44,
  0x33,
  ...List<int>.filled(60 * 1024, 0),
];
List<int> _corruptBytes() => <int>[
  0x3C,
  0x68,
  0x74,
  0x6D,
  0x6C,
  ...List<int>.filled(60 * 1024, 0),
];

Future<void> _waitUntil(Future<bool> Function() condition) async {
  for (var i = 0; i < 400; i++) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('condition was not met before timeout');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late AppDatabase db;
  late TargetPlatform? previousPlatform;

  setUp(() async {
    previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
    FlutterLocalNotificationsPlatform.instance = _NoopNotificationPlatform();
    temp = await Directory.systemTemp.createTemp('noor_download_svc_test');
    PathProviderPlatform.instance = _FakePathProvider(temp);
    SharedPreferences.setMockInitialValues(<String, Object>{'wifi_only': true});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = AppDatabase.instance;
    await db.db;
    await (await db.db).delete('downloads');
    final recDir = Directory(
      '${temp.path}${Platform.pathSeparator}recitations',
    );
    if (await recDir.exists()) await recDir.delete(recursive: true);
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = previousPlatform;
    NotificationService.onDownloadAction = null;
  });

  DownloadService makeService({
    required Future<ResponseBody> Function(
      RequestOptions options,
      Future<void>? cancelFuture,
    )
    handler,
    ConnectivityProbe connectivity = const _WifiProbe(),
  }) {
    final dio = Dio()..httpClientAdapter = _MockDioAdapter(handler);
    return DownloadService(
      dio: dio,
      db: db,
      notifications: NotificationService(),
      connectivity: connectivity,
      sleepFor: (_) async {},
    );
  }

  test('valid download is staged as .tmp then atomically promoted to canonical mp3', () async {
    final service = makeService(
      handler: (options, _) async {
        return ResponseBody.fromBytes(
          _mp3Bytes(),
          200,
          headers: {
            Headers.contentLengthHeader: [_mp3Bytes().length.toString()],
          },
        );
      },
    );

    final ok = await service.downloadSurah(
      reciterKey: 'husary',
      reciterName: 'الحصري',
      moshafId: 1,
      surah: 1,
      url: 'https://example.com/001.mp3',
    );

    expect(ok, isTrue);
    final canonical = await service.localSurahFile('husary', 1, 1);
    final tmp = File('${canonical.path}.tmp');
    expect(await canonical.exists(), isTrue);
    expect(await tmp.exists(), isFalse);
    expect(await canonical.length(), greaterThan(DownloadService.kMinMp3Bytes));

    final rows = await db.downloads(reciterKey: 'husary', moshafId: 1);
    expect(rows, hasLength(1));
    expect(rows.first.status, DownloadStatus.done);
    expect(rows.first.localPath, canonical.path);
  });

  test(
    'corrupt/empty download is never marked done and temp is cleaned',
    () async {
      final service = makeService(
        handler: (options, _) async {
          return ResponseBody.fromBytes(
            _corruptBytes(),
            200,
            headers: {
              Headers.contentLengthHeader: [_corruptBytes().length.toString()],
            },
          );
        },
      );

      final ok = await service.downloadSurah(
        reciterKey: 'husary',
        reciterName: 'الحصري',
        moshafId: 1,
        surah: 2,
        url: 'https://example.com/002.mp3',
      );

      expect(ok, isFalse);
      final canonical = await service.localSurahFile('husary', 1, 2);
      expect(await canonical.exists(), isFalse);
      expect(await File('${canonical.path}.tmp').exists(), isFalse);

      final rows = await db.downloads(reciterKey: 'husary', moshafId: 1);
      expect(rows, hasLength(1));
      expect(rows.first.status, DownloadStatus.failed);
      expect(rows.first.localPath, isEmpty);
      expect(rows.first.error, isNotNull);
    },
  );

  test('startup reconcile clears done status when file is missing and recovers interrupted task', () async {
    final missingDone = DownloadItem(
      id: 'husary_1_1',
      reciterKey: 'husary',
      moshafId: 1,
      reciterName: 'الحصري',
      surahNumber: 1,
      url: 'https://example.com/001.mp3',
      localPath:
          '${temp.path}${Platform.pathSeparator}recitations${Platform.pathSeparator}husary${Platform.pathSeparator}001.mp3',
      status: DownloadStatus.done,
      bytes: 99999,
      progress: 1,
    );
    await db.saveDownload(missingDone);

    final interrupted = DownloadItem(
      id: 'husary_1_2',
      reciterKey: 'husary',
      moshafId: 1,
      reciterName: 'الحصري',
      surahNumber: 2,
      url: 'https://example.com/002.mp3',
      localPath: '',
      status: DownloadStatus.downloading,
      bytes: 0,
      progress: 0.3,
    );
    await db.saveDownload(interrupted);
    final interruptedCanonical = File(
      '${temp.path}${Platform.pathSeparator}recitations${Platform.pathSeparator}husary${Platform.pathSeparator}002.mp3',
    );
    await interruptedCanonical.parent.create(recursive: true);
    final orphanTmp = File('${interruptedCanonical.path}.tmp');
    await orphanTmp.writeAsBytes(const [1, 2, 3]);

    final service = makeService(
      handler: (options, _) async {
        return ResponseBody.fromBytes(
          _mp3Bytes(),
          200,
          headers: {
            Headers.contentLengthHeader: [_mp3Bytes().length.toString()],
          },
        );
      },
    );
    await service.reconcileWithDisk();

    final rows = await db.downloads(reciterKey: 'husary', moshafId: 1);
    final row1 = rows.firstWhere((r) => r.surahNumber == 1);
    final row2 = rows.firstWhere((r) => r.surahNumber == 2);

    expect(row1.status, DownloadStatus.failed);
    expect(row1.localPath, isEmpty);
    expect(row1.error, contains('غير موجود'));

    expect(row2.status, DownloadStatus.queued);
    expect(row2.localPath, isEmpty);
    expect(await orphanTmp.exists(), isFalse);
  });

  test('canceling a single surah preserves remaining queue items', () async {
    final startedFirst = Completer<void>();
    final allowFirstCancel = Completer<void>();

    final service = makeService(
      handler: (options, cancelFuture) async {
        final url = options.uri.toString();
        if (url.endsWith('001.mp3')) {
          if (!startedFirst.isCompleted) startedFirst.complete();
          // انتظر حتى يُلغى الطلب.
          if (cancelFuture != null) {
            await Future.any(<Future<void>>[
              cancelFuture,
              allowFirstCancel.future,
            ]);
          } else {
            await allowFirstCancel.future;
          }
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.cancel,
          );
        }
        return ResponseBody.fromBytes(
          _mp3Bytes(),
          200,
          headers: {
            Headers.contentLengthHeader: [_mp3Bytes().length.toString()],
          },
        );
      },
    );

    unawaited(
      service.enqueueMushaf(
        reciterKey: 'husary',
        reciterName: 'الحصري',
        moshafId: 1,
        surahNumbers: const [1, 2, 3],
        urlFor: (s) =>
            'https://example.com/${s.toString().padLeft(3, '0')}.mp3',
      ),
    );

    await startedFirst.future;
    await _waitUntil(() async => service.activeDownloadId == 'husary_1_1');
    await service.cancel('husary_1_1');
    // أطلق الطلب المعلق حتى يكتمل مسار الإلغاء في المحول الوهمي.
    if (!allowFirstCancel.isCompleted) allowFirstCancel.complete();

    await _waitUntil(() async {
      final rows = await db.downloads(reciterKey: 'husary', moshafId: 1);
      final done2 = rows
          .where((r) => r.surahNumber == 2 && r.status == DownloadStatus.done)
          .isNotEmpty;
      final done3 = rows
          .where((r) => r.surahNumber == 3 && r.status == DownloadStatus.done)
          .isNotEmpty;
      return done2 && done3;
    });

    final rows = await db.downloads(reciterKey: 'husary', moshafId: 1);
    expect(rows.where((r) => r.surahNumber == 1), isEmpty); // cancelled+deleted
    expect(
      rows.firstWhere((r) => r.surahNumber == 2).status,
      DownloadStatus.done,
    );
    expect(
      rows.firstWhere((r) => r.surahNumber == 3).status,
      DownloadStatus.done,
    );
  });

  test('network drop and disk-full map to clear Arabic errors', () async {
    final netService = makeService(
      connectivity: const _NoneProbe(),
      handler: (options, _) async => ResponseBody.fromBytes(_mp3Bytes(), 200),
    );
    final netOk = await netService.downloadSurah(
      reciterKey: 'husary',
      reciterName: 'الحصري',
      moshafId: 1,
      surah: 10,
      url: 'https://example.com/010.mp3',
    );
    expect(netOk, isFalse);
    final netRows = await db.downloads(reciterKey: 'husary', moshafId: 1);
    final netItem = netRows.firstWhere((r) => r.surahNumber == 10);
    expect(netItem.status, DownloadStatus.failed);
    expect(netItem.error, contains('الإنترنت'));

    final diskService = makeService(
      handler: (options, _) async {
        throw const FileSystemException(
          'No space left on device',
          '',
          OSError('No space left on device', 28),
        );
      },
    );
    final diskOk = await diskService.downloadSurah(
      reciterKey: 'husary',
      reciterName: 'الحصري',
      moshafId: 1,
      surah: 11,
      url: 'https://example.com/011.mp3',
    );
    expect(diskOk, isFalse);
    final diskRows = await db.downloads(reciterKey: 'husary', moshafId: 1);
    final diskItem = diskRows.firstWhere((r) => r.surahNumber == 11);
    expect(diskItem.status, DownloadStatus.failed);
    expect(diskItem.error, contains('مساحة التخزين ممتلئة'));
    final canonical = await diskService.localSurahFile('husary', 1, 11);
    expect(await canonical.exists(), isFalse);
    expect(await File('${canonical.path}.tmp').exists(), isFalse);
  });
}
