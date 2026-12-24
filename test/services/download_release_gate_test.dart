import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      const <ConnectivityResult>[ConnectivityResult.wifi];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream<List<ConnectivityResult>>.empty();
}

class _MockDioAdapter implements HttpClientAdapter {
  _MockDioAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }
}

List<int> _mp3Bytes() => <int>[
  0x49,
  0x44,
  0x33,
  ...List<int>.filled(60 * 1024, 0),
];

Future<void> _waitUntil(Future<bool> Function() condition) async {
  for (var i = 0; i < 300; i++) {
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
    temp = await Directory.systemTemp.createTemp('noor_download_gate_test');
    PathProviderPlatform.instance = _FakePathProvider(temp);
    SharedPreferences.setMockInitialValues(<String, Object>{'wifi_only': true});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    db = AppDatabase.instance;
    await db.db;
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = previousPlatform;
    NotificationService.onDownloadAction = null;
    await db.close();
    for (var attempt = 0; attempt < 20 && temp.existsSync(); attempt++) {
      try {
        temp.deleteSync(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    }
  });

  DownloadService buildService(Dio dio) => DownloadService(
    dio: dio,
    db: db,
    notifications: NotificationService(),
    connectivity: const _WifiProbe(),
    sleepFor: (_) async {},
  );

  test('downloads a valid mp3 via Dio and saves to target', () async {
    final target = File('${temp.path}/recitations/reciterA/001.mp3');
    await target.parent.create(recursive: true);

    final dio = Dio();
    dio.httpClientAdapter = _MockDioAdapter((options) async {
      final bytes = _mp3Bytes();
      return ResponseBody.fromBytes(
        bytes,
        200,
        headers: <String, List<String>>{
          'content-length': ['${bytes.length}'],
        },
      );
    });

    final service = buildService(dio);
    addTearDown(service.dispose);

    final ok = await service.downloadSurah(
      reciterKey: 'reciterA',
      reciterName: 'تجربة',
      moshafId: 1,
      surah: 1,
      url: 'https://example.invalid/001.mp3',
    );

    expect(ok, isTrue);
    expect(await target.exists(), isTrue);
    expect(await target.length(), greaterThan(DownloadService.kMinMp3Bytes));
  });

  test(
    'cancel is isolated: other queued surah continues, queue never halts',
    () async {
      final gate = Completer<void>();
      final seen = <String>[];
      final dio = Dio();
      dio.httpClientAdapter = _MockDioAdapter((options) async {
        final surah = Uri.parse(options.uri.toString()).pathSegments.last;
        seen.add(surah);
        if (surah == '002.mp3') await gate.future;
        final bytes = _mp3Bytes();
        return ResponseBody.fromBytes(
          bytes,
          200,
          headers: <String, List<String>>{
            'content-length': ['${bytes.length}'],
          },
        );
      });

      final service = buildService(dio);
      addTearDown(service.dispose);

      await service.enqueueMushaf(
        reciterKey: 'reciterB',
        reciterName: 'تجربة',
        moshafId: 2,
        surahNumbers: const <int>[1, 2],
        urlFor: (s) =>
            'https://example.invalid/${s.toString().padLeft(3, '0')}.mp3',
      );

      await _waitUntil(() async => seen.isNotEmpty);
      await service.cancel('reciterB_2_2');
      expect(service.isQueueHalted, isFalse);
      expect(service.cancelledTaskIds, contains('reciterB_2_2'));
      if (!gate.isCompleted) gate.complete();

      await _waitUntil(() async {
        final items = await db.downloads();
        return items.any(
          (i) => i.id == 'reciterB_2_1' && i.status == DownloadStatus.done,
        );
      });
      expect(service.isQueueHalted, isFalse);
    },
  );

  test('pause and resume touch only the specified task', () async {
    final first = DownloadItem(
      id: 'reciterC_3_1',
      reciterKey: 'reciterC',
      moshafId: 3,
      reciterName: 'تجربة',
      surahNumber: 1,
      url: 'https://example.invalid/001.mp3',
    );
    final second = DownloadItem(
      id: 'reciterC_3_2',
      reciterKey: 'reciterC',
      moshafId: 3,
      reciterName: 'تجربة',
      surahNumber: 2,
      url: 'https://example.invalid/002.mp3',
    );
    await db.saveDownload(first);
    await db.saveDownload(second);

    final dio = Dio();
    dio.httpClientAdapter = _MockDioAdapter(
      (options) async => ResponseBody.fromString('bad', 404),
    );
    final service = buildService(dio);
    addTearDown(service.dispose);

    await service.pause(first.id);
    expect(service.isQueueHalted, isFalse);
    expect(service.pausedTaskIds, <String>{first.id});
    final paused = (await db.downloads()).where((i) => i.id == first.id).single;
    expect(paused.status, DownloadStatus.paused);
    expect(
      (await db.downloads()).where((i) => i.id == second.id).single.status,
      DownloadStatus.queued,
    );

    await service.resume(first.id);
    expect(service.pausedTaskIds, isEmpty);
    expect(service.isQueueHalted, isFalse);
  });

  test(
    'cancel deletes the canonical MP3 even when localPath is empty',
    () async {
      final canonical = File('${temp.path}/recitations/reciterD/005.mp3');
      await canonical.parent.create(recursive: true);
      await canonical.writeAsBytes(_mp3Bytes());
      final tmp = File('${canonical.path}.tmp');
      await tmp.writeAsBytes(<int>[0x49, 0x44, 0x33]);

      await db.saveDownload(
        DownloadItem(
          id: 'reciterD_4_5',
          reciterKey: 'reciterD',
          moshafId: 4,
          reciterName: 'تجربة',
          surahNumber: 5,
          url: 'https://example.invalid/005.mp3',
          localPath: '',
        ),
      );

      final dio = Dio();
      dio.httpClientAdapter = _MockDioAdapter(
        (options) async => ResponseBody.fromBytes([], 200),
      );
      final service = buildService(dio);
      addTearDown(service.dispose);
      await service.cancel('reciterD_4_5');

      expect(await canonical.exists(), isFalse);
      expect(await tmp.exists(), isFalse);
      expect(
        (await db.downloads()).where((i) => i.id == 'reciterD_4_5'),
        isEmpty,
      );
      expect(service.isQueueHalted, isFalse);
    },
  );
}
