import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/api.dart';
import '../core/constants.dart';
import '../core/db.dart';
import '../core/download_diagnostics.dart';
import '../core/failures.dart';
import '../core/models.dart';
import '../core/prefs.dart';

/// أول وحدتين/ثلاث بايتات تكفي لتمييز MP3 حقيقي عن صفحة HTML أو رد 404
/// حُفظ باسم .mp3. لا نفحص المحتوى الصوتي ولا نعدّل التلاوة.
bool isMp3Bytes(List<int> bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0x49 &&
      bytes[1] == 0x44 &&
      bytes[2] == 0x33) {
    return true; // ID3 tag
  }
  return bytes.length >= 2 &&
      bytes[0] == 0xFF &&
      (bytes[1] & 0xE0) == 0xE0; // MPEG frame sync
}

/// طابور تحميل حقيقي في الخلفية على Android وiOS عبر background_downloader.
/// الحالة تُخزَّن في sqflite، وتُستأنف تلقائيًا عند فتح التطبيق.
class DownloadService {
  DownloadService({ApiClient? api, AppDatabase? db})
    : _api = api ?? ApiClient(),
      _db = db ?? AppDatabase.instance;

  final ApiClient _api;
  final AppDatabase _db;
  AppDatabase get database => _db;
  final Map<String, Transfer> _transfers = {};
  bool _started = false;

  /// تحديثات التقدّم/Built-in notifications.
  final StreamController<DownloadItem> changes =
      StreamController<DownloadItem>.broadcast();

  /// تشخيص مفصّل لكل حالة مهمة، محفوظ محليًا ولا يُرسل لأي جهة.
  Future<void> recordDiagnostic({
    required String taskId,
    required String status,
    required String url,
    String? exceptionType,
    int? httpCode,
    String? location,
    required String detail,
  }) async {
    final value = DownloadDiagnostic(
      taskId: taskId,
      at: DateTime.now(),
      status: status,
      exceptionType: exceptionType,
      httpCode: httpCode,
      url: url,
      location: location,
      detail: detail,
    );
    developer.log(value.display, name: 'NoorDownloads', level: 1000);
    try {
      await _db.saveDownloadDiagnostic(value);
    } catch (_) {
      // التشخيص لا يجب أن يوقف التحميل نفسه.
    }
  }

  Future<List<DownloadDiagnostic>> diagnosticsFor([String? taskId]) =>
      _db.downloadDiagnostics(taskId: taskId);

  Future<void> clearDiagnostics() => _db.clearDownloadDiagnostics();

  Future<void> _recordFailureProbe(DownloadItem item, String status) async {
    final probe = await probeDownloadUrl(item.url);
    await recordDiagnostic(
      taskId: item.id,
      status: 'probe-$status',
      url: item.url,
      httpCode: probe.headStatus ?? probe.getStatus,
      location: probe.location,
      detail: probe.toString(),
    );
  }

  Future<void> init() async {
    if (_started) return;
    _started = true;
    FileDownloader().start(autoCleanDatabase: true);
    await FileDownloader().configure(
      globalConfig: const [(Config.requestTimeout, Duration(seconds: 100))],
    );
    FileDownloader().configureNotificationForGroup(
      FileDownloader.defaultGroup,
      running: const TaskNotification(
        'جارٍ تحميل سورة',
        '{displayName} — {progress}',
      ),
      complete: const TaskNotification(
        'اكتمل التحميل',
        '{displayName} أصبحت متاحة بدون إنترنت',
      ),
      error: const TaskNotification(
        'فشل التحميل',
        'تعذّر تحميل {displayName} — افتح التطبيق لإعادة المحاولة',
      ),
      paused: const TaskNotification('توقّف التحميل', '{displayName}'),
      canceled: const TaskNotification('أُلغي التحميل', '{displayName}'),
      progressBar: true,
    );
    await setWifiOnly(await AppPrefs.wifiOnly());
    await resumeQueue();
  }

  Future<void> setWifiOnly(bool enabled) async {
    await AppPrefs.setWifiOnly(enabled);
    await FileDownloader().requireWiFi(
      enabled ? RequireWiFi.forAllTasks : RequireWiFi.forNoTasks,
      rescheduleRunningTasks: true,
    );
  }

  /// إعادة ربط كل المهام غير المكتملة عند فتح التطبيق.
  Future<void> resumeQueue() async {
    final items = await _db.downloads();
    final pending = items
        .where(
          (i) =>
              i.status == DownloadStatus.queued ||
              i.status == DownloadStatus.downloading ||
              i.status == DownloadStatus.failed,
        )
        .toList();
    for (final item in pending) {
      await _start(item, retriesLeft: AppConstants.maxDownloadRetries);
    }
    if (pending.isNotEmpty) await WakelockPlus.enable();
  }

  /// الحجم قبل البدء عبر طلبات HEAD متوازية على دفعات صغيرة.
  /// نُعيد null إن لم يرسل الخادم Content-Length لأي ملف: لا نخترع تقديرًا.
  Future<int?> estimateTotalBytes(List<({String url, int surah})> files) async {
    var total = 0;
    for (var i = 0; i < files.length; i += 12) {
      final slice = files.skip(i).take(12);
      final sizes = await Future.wait(
        slice.map((f) => _api.contentLength(f.url)),
      );
      for (final s in sizes) {
        if (s == null) return null;
        total += s;
      }
    }
    return total;
  }

  /// يضيف المصحف كاملًا للطابور ويبدأ التنفيذ في الخلفية.
  Future<List<DownloadItem>> enqueueMushaf({
    required String reciterKey,
    required String reciterName,
    required int moshafId,
    required List<int> surahNumbers,
    required String Function(int surah) urlFor,
  }) async {
    if (!await _api.hasInternet()) throw const NetworkFailure();

    final items = <DownloadItem>[];
    for (final s in surahNumbers) {
      final item = DownloadItem(
        id: '${reciterKey}_${moshafId}_$s',
        reciterKey: reciterKey,
        moshafId: moshafId,
        reciterName: reciterName,
        surahNumber: s,
        url: urlFor(s),
      );
      items.add(item);
    }
    await _db.saveDownloads(items);
    for (final item in items) {
      await _start(item, retriesLeft: AppConstants.maxDownloadRetries);
    }
    await WakelockPlus.enable();
    return items;
  }

  Future<void> _start(DownloadItem item, {required int retriesLeft}) async {
    final task = DownloadTask(
      url: item.url,
      filename: '${item.id}.mp3',
      directory: 'noor/${item.reciterKey}/$moshafDir(item.moshafId)',
      baseDirectory: BaseDirectory.applicationDocuments,
      updates: Updates.statusAndProgress,
      retries: retriesLeft,
      allowPause: true,
      displayName: 'سورة ${item.surahNumber} — ${item.reciterName}',
      metaData: '${item.reciterKey}|${item.moshafId}|${item.surahNumber}',
      taskId: item.id,
      transferHints: const {TransferHint.userInitiated, TransferHint.largeFile},
    );

    final transfer = await FileDownloader().transfers.getOrStart(task);
    _transfers[item.id] = transfer;

    transfer.progressNotifier.addListener(() {
      final p = transfer.progressNotifier.value ?? 0;
      if (p <= 0 || p >= 1) return;
      final updated = item..progress = p;
      updated.status = DownloadStatus.downloading;
      _persistAndNotify(updated);
    });

    transfer.statusNotifier.addListener(() {
      final status = transfer.statusNotifier.value;
      final exception = transfer.exception;
      final httpCode = exception is TaskHttpException
          ? exception.httpResponseCode
          : null;
      unawaited(
        recordDiagnostic(
          taskId: item.id,
          status: status.name,
          url: item.url,
          exceptionType: exception?.exceptionType,
          httpCode: httpCode,
          detail: exception?.description ?? '',
        ),
      );
      if (status.isFinalState && status != TaskStatus.complete) {
        unawaited(_recordFailureProbe(item, status.name));
      }
      if (status == TaskStatus.paused) {
        final updated = item..status = DownloadStatus.paused;
        _persistAndNotify(updated);
      }
    });

    // لا نحظر الطابور: كل سورة مهمة مستقلة.
    unawaited(_finishWhenDone(item, transfer));
  }

  Future<void> _finishWhenDone(DownloadItem item, Transfer transfer) async {
    try {
      final file = await transfer.file;
      if (!await file.exists()) {
        throw const StorageFailure();
      }
      final bytes = await file.length();
      if (bytes <= 0) {
        throw const MessageFailure('الملف الذي تم تنزيله فارغ.');
      }
      final header = (await file.openRead(0, 16).toList())
          .expand((chunk) => chunk)
          .toList(growable: false);
      if (!isMp3Bytes(header)) {
        await _deleteQuietly(file);
        throw const MessageFailure('الملف الذي تم تنزيله ليس تلاوة MP3 صالحة.');
      }
      // الخادم يرسل Content-Length؛ عدم تطابقه يعني ملفًا ناقصًا، فلا يُشغّل.
      // إن لم يرسل الخادم الطول فلا نخترع تقديرًا ونكتفي بفحص الترميز.
      final expected = await _api.contentLength(item.url);
      if (expected != null && bytes != expected) {
        await _deleteQuietly(file);
        throw const MessageFailure(
          'اكتمل التنزيل لكن الملف ناقص. أعد المحاولة.',
        );
      }
      final done = item
        ..localPath = file.path
        ..bytes = bytes
        ..progress = 1
        ..status = DownloadStatus.done
        ..error = null;
      _persistAndNotify(done);
    } catch (e) {
      await recordDiagnostic(
        taskId: item.id,
        status: 'verify',
        url: item.url,
        exceptionType: e is TaskException
            ? e.exceptionType
            : e.runtimeType.toString(),
        httpCode: e is TaskHttpException ? e.httpResponseCode : null,
        detail: e.toString(),
      );
      final failed = item
        ..status = DownloadStatus.failed
        ..error = 'تعذّر التحميل: $e';
      _persistAndNotify(failed);
    } finally {
      _transfers.remove(item.id);
      await _maybeReleaseWakelock();
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  void _persistAndNotify(DownloadItem item) {
    unawaited(_db.saveDownload(item));
    changes.add(item);
  }

  Future<void> _maybeReleaseWakelock() async {
    final remaining = (await _db.downloads()).where(
      (i) =>
          i.status == DownloadStatus.downloading ||
          i.status == DownloadStatus.queued,
    );
    if (remaining.isEmpty) await WakelockPlus.disable();
  }

  Future<void> pause(String id) async {
    final t = _transfers[id];
    if (t != null) await t.pause();
  }

  Future<void> resume(String id) async {
    final t = _transfers[id];
    if (t != null) {
      await t.resume();
    } else {
      final all = await _db.downloads();
      final item = all.where((i) => i.id == id).firstOrNull;
      if (item != null) {
        await _start(item, retriesLeft: AppConstants.maxDownloadRetries);
      }
    }
  }

  Future<void> cancel(String id) async {
    final all = await _db.downloads();
    final item = all.where((i) => i.id == id).firstOrNull;
    if (item == null) return;
    final t = _transfers[id];
    if (t != null) await t.cancel();
    await _db.deleteDownloads(item.reciterKey, item.moshafId);
    final path = item.localPath;
    if (path.isNotEmpty) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  Future<int> usedBytes() async {
    final items = await _db.downloads();
    return items.fold<int>(0, (sum, i) => sum + i.bytes);
  }

  String moshafDir(int id) => id.toString();

  void dispose() {
    changes.close();
  }
}
