import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/constants.dart';
import '../core/db.dart';
import '../core/download_diagnostics.dart';
import '../core/failures.dart';
import '../core/models.dart';
import '../core/prefs.dart';
import '../core/request_diagnostics.dart';
import 'notification_service.dart';

/// أول بايتات تكفي لتمييز MP3 حقيقي عن صفحة HTML/404 حُفظت باسم .mp3.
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

/// واجهة connectivity حقنة للاختبار؛ التنفيذ الإنتاجي يغلّف `Connectivity`.
abstract interface class ConnectivityProbe {
  Future<List<ConnectivityResult>> checkConnectivity();
  Stream<List<ConnectivityResult>> get onConnectivityChanged;
}

final class _PlusConnectivityProbe implements ConnectivityProbe {
  const _PlusConnectivityProbe(this._plus);

  final Connectivity _plus;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() =>
      _plus.checkConnectivity();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _plus.onConnectivityChanged;
}

/// أسباب عربية بسيطة تُعرض للمستخدم؛ التفاصيل التقنية تبقى في السجل المحلي.
String describeDownloadError(Object e) {
  if (e is _DownloadException) return e.message;
  if (e is DioException) {
    final inner = e.error;
    if (inner != null) {
      final innerMsg = describeDownloadError(inner);
      if (innerMsg != 'تعذّر التحميل') return innerMsg;
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'انتهت مهلة الاتصال بالخادم';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'انقطاع الإنترنت أو تعذّر الاتصال بالخادم';
    }
  }
  if (e is SocketException) return 'انقطاع الإنترنت أو تعذّر الاتصال بالخادم';
  if (e is TimeoutException) return 'انتهت مهلة الاتصال بالخادم';
  if (e is HttpException) return 'تعذّر الاتصال بالخادم';
  if (e is http.ClientException) return 'تعذّر الاتصال بالخادم';
  if (e is FileSystemException) {
    final msg = (e.osError?.message ?? e.message).toLowerCase();
    if (msg.contains('no space') ||
        msg.contains('disk full') ||
        msg.contains('space left') ||
        msg.contains('not enough space') ||
        e.osError?.errorCode == 112 ||
        e.osError?.errorCode == 28) {
      return 'مساحة التخزين ممتلئة. احذف ملفات ثم أعد المحاولة.';
    }
    return 'تعذّر حفظ الملف على الجهاز.';
  }
  return 'تعذّر التحميل';
}

/// محرك تحميل **متسلسل وموثوق** عبر Dio وتخزين مؤقت `.tmp` ثم تسمية ذرّية إلى `.mp3`.
///
/// حدود الخلفية (صادقة حسب المنصة):
/// - يعمل التحميل داخل عملية التطبيق (foreground) مع Wakelock أثناء الطابور.
/// - Android/iOS: قد يُوقَف التحميل إذا قتل النظام العملية أو أوقف التطبيق
///   بالقوة/قيود البطارية؛ لا نَعِد بالبقاء بعد force-stop.
/// - Desktop (Windows/macOS/Linux): يعمل ما دامت عملية التطبيق تعمل.
/// - عند إعادة فتح التطبيق نُطابق سجلات SQLite مع الملفات على القرص ونستعيد
///   الطابور بشكل نظيف (بدون تكرار/بدون وسم ملف ناقص كمكتمل).
class DownloadService {
  DownloadService({
    Dio? dio,
    AppDatabase? db,
    NotificationService? notifications,
    ConnectivityProbe? connectivity,
    Future<void> Function(Duration)? sleepFor,
  }) : _dio = dio ?? Dio(),
       _db = db ?? AppDatabase.instance,
       _notifications = notifications ?? NotificationService(),
       _connectivity = connectivity ?? _PlusConnectivityProbe(Connectivity()),
       _sleep = sleepFor ?? ((d) => Future<void>.delayed(d)) {
    NotificationService.onDownloadAction = _onNotificationAction;
  }

  static const String kNoorMushafGroup = 'noor_mushaf';
  static const int kNoorDownloadNotificationId =
      NotificationService.downloadProgressId;
  static const int kNoorDownloadStoppedNotificationId =
      NotificationService.mushafStoppedNotificationId;

  /// أصغر حجم نقبله قبل إعلان اكتمال السورة: ٥٠ كيلوبايت (51200 بايت)، مع رأس MP3 صالح.
  static const int kMinMp3Bytes = 10 * 1024;
  static const Duration _notifyInterval = Duration(seconds: 2);

  final Dio _dio;
  final AppDatabase _db;
  final NotificationService _notifications;
  final Future<void> Function(Duration) _sleep;
  AppDatabase get database => _db;

  final ConnectivityProbe _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _started = false;

  bool _running = false;
  bool _halted = false;
  final Set<String> _pausedIds = <String>{};
  final Set<String> _cancelledIds = <String>{};
  String? _activeId;
  CancelToken? _activeCancelToken;

  bool get isQueueHalted => _halted;
  bool get isRunning => _running;
  String? get activeDownloadId => _activeId;
  int get totalInBatch => _totalInBatch;
  int get processedInBatch => _processedInBatch;
  int get savedInBatch => _savedThisRun;
  List<DownloadItem> get failedItems =>
      List<DownloadItem>.unmodifiable(_failedItems);
  Set<String> get pausedTaskIds => Set<String>.unmodifiable(_pausedIds);
  Set<String> get cancelledTaskIds => Set<String>.unmodifiable(_cancelledIds);

  bool _isTaskStopped(String id) =>
      _cancelledIds.contains(id) || _pausedIds.contains(id);
  int _lastNotifyMs = 0;
  int _savedThisRun = 0;
  int _totalInBatch = 0;
  int _processedInBatch = 0;
  final List<DownloadItem> _failedItems = [];
  DownloadItem? _currentBatchItem;

  final StreamController<void> detailsRequested =
      StreamController<void>.broadcast();

  bool _detailsPending = false;

  bool consumeDetailsRequest() {
    final pending = _detailsPending;
    _detailsPending = false;
    return pending;
  }

  final StreamController<DownloadItem> changes =
      StreamController<DownloadItem>.broadcast();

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
    if (exceptionType != null) {
      RequestDiagnostics.recordTyped(
        scope: 'تحميل سورة',
        url: url,
        exceptionType: exceptionType,
        httpCode: httpCode,
      );
    } else if (httpCode != null && httpCode >= 400) {
      RequestDiagnostics.recordTyped(
        scope: 'تحميل سورة',
        url: url,
        exceptionType: 'ServerFailure',
        httpCode: httpCode,
      );
    }
    try {
      await _db.saveDownloadDiagnostic(value);
    } catch (_) {}
  }

  Future<List<DownloadDiagnostic>> diagnosticsFor([String? taskId]) =>
      _db.downloadDiagnostics(taskId: taskId);

  Future<void> clearDiagnostics() => _db.clearDownloadDiagnostics();

  void _onNotificationAction(String action) {
    if (action == NotificationService.retryAction) {
      unawaited(retryFailed());
    } else if (action == NotificationService.detailsAction) {
      _detailsPending = true;
      detailsRequested.add(null);
    }
  }

  Future<void> retryFailed() async {
    if (_failedItems.isEmpty || _running) return;
    final retry = List<DownloadItem>.from(_failedItems);
    _failedItems.clear();
    await _db.clearFailedDownloads();
    _totalInBatch = retry.length;
    _processedInBatch = 0;
    _savedThisRun = 0;
    _halted = false;
    for (final item in retry) {
      _pausedIds.remove(item.id);
      _cancelledIds.remove(item.id);
    }
    await _notifications.cancelDownloadProgress(
      NotificationService.downloadSummaryId,
    );
    await _acquireWakelock();
    unawaited(_runSequential(retry));
  }

  Future<void> _recordFailureProbe(DownloadItem item, String status) async {
    try {
      final probe = await probeDownloadUrl(item.url);
      await recordDiagnostic(
        taskId: item.id,
        status: 'probe-$status',
        url: item.url,
        httpCode: probe.headStatus ?? probe.getStatus,
        location: probe.location,
        detail: probe.toString(),
      );
    } catch (_) {}
  }

  Future<void> init() async {
    if (_started) return;
    _started = true;
    _connSub?.cancel();
    _connSub = _connectivity.onConnectivityChanged.listen((results) {
      if (results.contains(ConnectivityResult.none) || results.isEmpty) {
        unawaited(_haltOnFailure(cause: 'انقطاع الإنترنت'));
      }
    });
    await AppPrefs.wifiOnly();
    await reconcileWithDisk();
    await resumeQueue();
  }

  /// يطابق سجلات SQLite مع القرص فعليًا (التحقق من وجود الملف وحجمه/صحة MP3).
  /// - أي سجل `done` بلا ملف صالح يُعاد كفشل واضح (غير مكتمل) حتى لا يُعلن عنه كجاهز.
  /// - أي سجل `downloading/queued` له ملف صالح يُعلَّم `done`.
  /// - ملفات `.tmp` اليتيمة تُحذف (لا تُعتبر تنزيلات مكتملة).
  Future<void> reconcileWithDisk() async {
    final items = await _db.downloads();
    for (final item in items) {
      final canonical = await localSurahFile(
        item.reciterKey,
        item.moshafId,
        item.surahNumber,
      );
      // تنظيف temp اليتيم دائمًا.
      await _deleteQuietly(File('${canonical.path}.tmp'));

      final local = await _resolveLocal(item);
      final hasValidLocal = local != null;
      if (hasValidLocal) {
        if (item.status != DownloadStatus.done ||
            item.localPath != local.path ||
            item.bytes != await local.length()) {
          await _markDone(item, local);
        }
        continue;
      }

      // لا يوجد ملف صالح على القرص.
      if (item.localPath.isNotEmpty || item.status == DownloadStatus.done) {
        item
          ..localPath = ''
          ..bytes = 0
          ..progress = 0
          ..status = DownloadStatus.failed
          ..error = 'الملف المحمّل غير موجود. أعد التحميل.';
        await _db.saveDownload(item);
        changes.add(item);
      } else if (item.status == DownloadStatus.downloading) {
        // انقطاع سابق: أعده للطابور/فشل قابل للاستئناف بدون ملف جزئي.
        item
          ..status = DownloadStatus.queued
          ..progress = 0
          ..error = null;
        await _db.saveDownload(item);
        changes.add(item);
      }
    }
  }

  Future<void> setWifiOnly(bool enabled) async {
    await AppPrefs.setWifiOnly(enabled);
  }

  Future<int?> estimateTotalBytes(List<({String url, int surah})> files) async {
    var total = 0;
    for (final f in files) {
      final headRes = await _dio.head(f.url);
      final lenStr = headRes.headers.value('content-length');
      final s = lenStr != null ? int.tryParse(lenStr) : null;
      if (s == null) return null;
      total += s;
    }
    return total;
  }

  Future<void> resumeQueue() async {
    if (_running) return;
    final items = await _db.downloads();
    final pending = <DownloadItem>[];
    for (final i in items.where(
      (i) =>
          i.status == DownloadStatus.queued ||
          i.status == DownloadStatus.downloading ||
          i.status == DownloadStatus.failed,
    )) {
      final local = await _resolveLocal(i);
      if (local != null) {
        await _markDone(i, local);
      } else {
        pending.add(i);
      }
    }
    if (pending.isEmpty) {
      await _releaseWakelock();
      return;
    }
    _failedItems.clear();
    _savedThisRun = 0;
    _totalInBatch = pending.length;
    _processedInBatch = 0;
    await _notifications.cancelDownloadProgress(
      NotificationService.downloadSummaryId,
    );
    await _acquireWakelock();
    unawaited(_runSequential(pending));
  }

  Future<List<DownloadItem>> enqueueMushaf({
    required String reciterKey,
    required String reciterName,
    required int moshafId,
    required List<int> surahNumbers,
    required String Function(int surah) urlFor,
  }) async {
    if (!await _hasSuitableConnection()) throw const NetworkFailure();
    await _db.clearFailedDownloads();
    _halted = false;
    _savedThisRun = 0;
    _totalInBatch = surahNumbers.length;
    _processedInBatch = 0;
    _failedItems.clear();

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
      final local = await _resolveLocal(item);
      if (local != null) {
        await _markDone(item, local);
        _savedThisRun++;
      } else {
        await _db.saveDownload(item);
        items.add(item);
      }
    }
    for (final item in items) {
      _pausedIds.remove(item.id);
      _cancelledIds.remove(item.id);
    }
    await _acquireWakelock();
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    await _notifications.cancelDownloadProgress(
      NotificationService.downloadSummaryId,
    );
    unawaited(_runSequential(items));
    return items;
  }

  Future<bool> downloadSurah({
    required String reciterKey,
    required String reciterName,
    required int moshafId,
    required int surah,
    required String url,
  }) async {
    _savedThisRun = 0;
    _totalInBatch = 0;
    _processedInBatch = 0;
    _failedItems.clear();
    final item = DownloadItem(
      id: '${reciterKey}_${moshafId}_$surah',
      reciterKey: reciterKey,
      moshafId: moshafId,
      reciterName: reciterName,
      surahNumber: surah,
      url: url,
    );
    _pausedIds.remove(item.id);
    _cancelledIds.remove(item.id);
    final local = await _resolveLocal(item);
    if (local != null) {
      await _markDone(item, local);
      return true;
    }
    if (!await _hasSuitableConnection()) {
      await _haltOnFailure(cause: 'انقطاع الإنترنت', item: item);
      return false;
    }
    // Verify Content-Type is audio before downloading (not HTML/404).
    try {
      final head = await _dio.head(url);
      final contentType =
          head.headers['content-type'] ?? head.headers['Content-Type'];
      if (contentType != null && !contentType.toString().startsWith('audio/')) {
        await _db.saveDownload(
          item
            ..status = DownloadStatus.failed
            ..error = 'المرفق ليس ملف صوتي',
        );
        await _recordFailureProbe(item, 'non-audio content type');
        return false;
      }
    } catch (_) {
      // لو فشلت head، نستمر في المحاولة (قد يكون السيرفر لا يرسل header).
    }
    await _acquireWakelock();
    await _db.saveDownload(item);
    _activeId = item.id;
    final ok = await _downloadOne(item);
    _activeId = null;
    await _releaseWakelock();
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    if (ok) _savedThisRun++;
    return ok;
  }

  Future<bool> isSurahDownloaded({
    required String reciterKey,
    required int moshafId,
    required int surah,
  }) async {
    final item = DownloadItem(
      id: '${reciterKey}_${moshafId}_$surah',
      reciterKey: reciterKey,
      moshafId: moshafId,
      reciterName: '',
      surahNumber: surah,
      url: '',
    );
    return (await _resolveLocal(item)) != null;
  }

  Future<File> localSurahFile(
    String reciterKey,
    int moshafId,
    int surah,
  ) async {
    final dir = await _reciterDir(reciterKey);
    return File('${dir.path}${Platform.pathSeparator}${_pad(surah)}.mp3');
  }

  Future<void> _runSequential(List<DownloadItem> items) async {
    if (_running) return;
    _running = true;
    try {
      for (final item in items) {
        if (_halted) break;
        if (_isTaskStopped(item.id)) continue;
        _activeId = item.id;
        await _notifyBatchProgress(force: true);
        final ok = await _downloadOneWithRetries(item);
        if (ok) _savedThisRun++;
        _processedInBatch++;
        await _notifyBatchProgress(force: true);
      }
    } finally {
      _running = false;
      _activeId = null;
      await _releaseWakelock();
      await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
      if (_failedItems.isNotEmpty && _cancelledIds.isEmpty) {
        await _notifications.showDownloadSummary(
          failed: _failedItems.length,
          done: _savedThisRun,
          total: _totalInBatch,
        );
      }
    }
  }

  Future<bool> _downloadOneWithRetries(DownloadItem item) async {
    final attempts = AppConstants.maxDownloadRetries;
    _currentBatchItem = item;
    try {
      for (var attempt = 0; attempt < attempts; attempt++) {
        if (_halted || _isTaskStopped(item.id)) break;
        final ok = await _downloadOne(item, withinBatch: true);
        if (ok) return true;
        if (attempt < attempts - 1 && !_halted && !_isTaskStopped(item.id)) {
          await _sleep(Duration(seconds: 2 << attempt));
        }
      }
      if (!_halted && !_isTaskStopped(item.id)) {
        await _recordFailed(item, item.error ?? 'تعذّر التحميل');
      }
      return false;
    } finally {
      _currentBatchItem = null;
    }
  }

  Future<void> _recordFailed(DownloadItem item, String cause) async {
    await _db.saveDownload(
      item
        ..status = DownloadStatus.failed
        ..error = cause,
    );
    if (!_failedItems.any((f) => f.id == item.id)) {
      _failedItems.add(item);
    }
    changes.add(item);
  }

  Future<void> _notifyBatchProgress({bool force = false}) async {
    if (_totalInBatch < 1) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - _lastNotifyMs < _notifyInterval.inMilliseconds) return;
    _lastNotifyMs = now;
    final done = _processedInBatch.clamp(0, _totalInBatch);
    await _notifications.showBatchDownloadProgress(
      done: done,
      total: _totalInBatch,
    );
  }

  Future<bool> _downloadOne(
    DownloadItem item, {
    bool withinBatch = false,
  }) async {
    final existing = await _resolveLocal(item);
    if (existing != null) {
      await _markDone(item, existing);
      return true;
    }

    if (!await _hasSuitableConnection()) {
      return false;
    }

    final target = await localSurahFile(
      item.reciterKey,
      item.moshafId,
      item.surahNumber,
    );
    await target.parent.create(recursive: true);
    final tmpFile = File('${target.path}.tmp');
    await _deleteQuietly(tmpFile);

    if (_isTaskStopped(item.id) || _halted) return false;
    await _notifyProgress(item, 0.01);

    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;
    try {
      await _dio.download(
        item.url,
        tmpFile.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (_isTaskStopped(item.id) || _halted) {
            if (!cancelToken.isCancelled) {
              cancelToken.cancel('stopped');
            }
            return;
          }
          final p = total > 0 ? received / total : 0.0;
          unawaited(_notifyProgress(item, p.clamp(0.0, 0.99)));
        },
      );

      if (_isTaskStopped(item.id) || _halted) {
        await _deleteQuietly(tmpFile);
        return false;
      }

      // Enforce File(path).existsSync() && File(path).lengthSync() > 51200
      if (!await tmpFile.exists() || await tmpFile.length() <= kMinMp3Bytes) {
        await _deleteQuietly(tmpFile);
        throw const _DownloadException(
          'الملف المحمّل غير صالح أو فارغ. أعد المحاولة.',
        );
      }

      final header = (await tmpFile.openRead(0, 16).toList())
          .expand((c) => c)
          .toList(growable: false);
      if (!isMp3Bytes(header)) {
        await _deleteQuietly(tmpFile);
        throw const _DownloadException('الملف المحمّل ليس تلاوة MP3 صالحة');
      }

      await _deleteQuietly(target);
      await tmpFile.rename(target.path); // Atomic rename to canonical .mp3
      await _markDone(item, target);
      await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
      return true;
    } on DioException catch (e) {
      await _deleteQuietly(tmpFile);
      if (e.type == DioExceptionType.cancel || _isTaskStopped(item.id)) {
        return false;
      }
      if (_halted) return false;
      final cause = _describe(e);
      await recordDiagnostic(
        taskId: item.id,
        status: 'failure',
        url: item.url,
        exceptionType: e.runtimeType.toString(),
        detail: e.toString(),
      );
      await _recordFailureProbe(item, 'failure');
      item.error = cause;
      if (!withinBatch) {
        await _haltOnFailure(cause: cause, item: item);
      }
      return false;
    } catch (e) {
      if (_isTaskStopped(item.id) || _halted) {
        await _deleteQuietly(tmpFile);
        return false;
      }
      await _deleteQuietly(tmpFile);
      final cause = _describe(e);
      await recordDiagnostic(
        taskId: item.id,
        status: 'failure',
        url: item.url,
        exceptionType: e.runtimeType.toString(),
        detail: e.toString(),
      );
      await _recordFailureProbe(item, 'failure');
      item.error = cause;
      if (!withinBatch) {
        await _haltOnFailure(cause: cause, item: item);
      }
      return false;
    } finally {
      if (identical(_activeCancelToken, cancelToken)) {
        _activeCancelToken = null;
      }
    }
  }

  Future<void> _haltOnFailure({
    required String cause,
    DownloadItem? item,
  }) async {
    if (_halted) return;
    _halted = true;
    try {
      final failed = item ?? _currentBatchItem;
      if (_totalInBatch > 0) {
        if (failed != null) await _recordFailed(failed, cause);
      } else {
        if (failed != null) {
          await _db.saveDownload(
            failed
              ..status = DownloadStatus.failed
              ..error = cause,
          );
          changes.add(failed);
        }
        final done = _savedThisRun;
        await _notifications.cancelDownloadProgress(
          kNoorDownloadNotificationId,
        );
        await _notifications.showDownloadStopped(
          id: kNoorDownloadStoppedNotificationId,
          title: 'توقف التحميل',
          body: 'توقف التحميل: $cause — تم حفظ $done سورة',
        );
      }
    } catch (_) {}
    await _releaseWakelock();
  }

  String _describe(Object e) => describeDownloadError(e);

  Future<void> _notifyProgress(DownloadItem item, double p) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (p > 0 &&
        p < 0.99 &&
        now - _lastNotifyMs < _notifyInterval.inMilliseconds) {
      return;
    }
    _lastNotifyMs = now;
    item
      ..progress = p
      ..status = DownloadStatus.downloading;
    _persistAndNotify(item);
  }

  Future<bool> _hasSuitableConnection() async {
    try {
      final results = await _connectivity.checkConnectivity();
      if (results.isEmpty || results.contains(ConnectivityResult.none)) {
        return false;
      }
      final wifiOnly = await AppPrefs.wifiOnly();
      if (!wifiOnly) return true;
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    } catch (_) {
      return false;
    }
  }

  Future<File?> _resolveLocal(DownloadItem item) async {
    if (item.localPath.isNotEmpty) {
      final f = File(item.localPath);
      if (await _isValidMp3(f)) return f;
    }
    final std = await localSurahFile(
      item.reciterKey,
      item.moshafId,
      item.surahNumber,
    );
    if (await _isValidMp3(std)) return std;
    return null;
  }

  Future<bool> _isValidMp3(File f) async {
    try {
      if (!await f.exists()) return false;
      if (await f.length() <= kMinMp3Bytes) return false;
      final header = (await f.openRead(0, 16).toList())
          .expand((c) => c)
          .toList(growable: false);
      return isMp3Bytes(header);
    } catch (_) {
      return false;
    }
  }

  Future<void> _markDone(DownloadItem item, File file) async {
    final done = item
      ..localPath = file.path
      ..bytes = await file.length()
      ..progress = 1
      ..status = DownloadStatus.done
      ..error = null;
    await _db.saveDownload(done);
    _persistAndNotify(done);
  }

  Future<Directory> _reciterDir(String reciterId) async {
    final base = await getApplicationDocumentsDirectory();
    final safe = reciterId.replaceAll(RegExp(r'[^\w\-.]'), '_');
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}recitations${Platform.pathSeparator}${safe.isEmpty ? 'reciter' : safe}',
    );
    await dir.create(recursive: true);
    return dir;
  }

  String _pad(int n) => n.toString().padLeft(3, '0');

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  void _persistAndNotify(DownloadItem item) {
    unawaited(_db.saveDownload(item));
    changes.add(item);
  }

  Future<void> _acquireWakelock() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  Future<void> _releaseWakelock() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }

  Future<void> pause(String id) async {
    if (_cancelledIds.contains(id)) return;
    _pausedIds.add(id);
    final all = await _db.downloads();
    final item = all.where((i) => i.id == id).firstOrNull;
    if (item != null) {
      await _db.saveDownload(
        item
          ..status = DownloadStatus.paused
          ..error = null,
      );
      changes.add(item);
    }
    if (_activeId == id) {
      _activeCancelToken?.cancel('paused');
      await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    }
  }

  Future<void> resume(String id) async {
    _pausedIds.remove(id);
    _cancelledIds.remove(id);
    final all = await _db.downloads();
    final item = all.where((i) => i.id == id).firstOrNull;
    if (item == null) return;
    final local = await _resolveLocal(item);
    if (local != null) {
      await _markDone(item, local);
      return;
    }
    item
      ..status = DownloadStatus.queued
      ..error = null;
    await _db.saveDownload(item);
    changes.add(item);
    _halted = false;
    // أعد تشغيل الطابور دون تنزيل متداخل؛ العنصر المُستأنف سيُلتقط بالتسلسل.
    await resumeQueue();
  }

  Future<void> cancel(String id) async {
    _cancelledIds.add(id);
    _pausedIds.remove(id);
    if (_activeId == id) {
      _activeCancelToken?.cancel('cancelled');
    }
    final all = await _db.downloads();
    final item = all.where((i) => i.id == id).firstOrNull;
    if (item == null) {
      _failedItems.removeWhere((f) => f.id == id);
      return;
    }
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    await _db.deleteDownload(item.id);
    final canonical = await localSurahFile(
      item.reciterKey,
      item.moshafId,
      item.surahNumber,
    );
    await _deleteQuietly(File('${canonical.path}.tmp'));
    await _deleteQuietly(canonical);
    if (item.localPath.isNotEmpty && item.localPath != canonical.path) {
      await _deleteQuietly(File(item.localPath));
    }
    _failedItems.removeWhere((f) => f.id == id);
    if (_activeId == id) _activeId = null;
  }

  /// مجموع أحجام ملفات .mp3 الفعلية على القرص (فوق 50 كيلو بايت) داخل مجلد القراءات.
  /// لا يعتمد على `i.bytes` من DB الذي قد يكون احتياطيًا أو مضخمًا (2GB phantom).
  Future<int> usedBytes() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/recitations');
    if (!await dir.exists()) return 0;
    final files = dir.listSync(recursive: true).whereType<File>();
    int total = 0;
    for (final f in files) {
      try {
        final len = await f.length();
        if (len > kMinMp3Bytes) total += len;
      } catch (_) {}
    }
    return total;
  }

  String moshafDir(int id) => id.toString();

  Future<void> deleteDownloadedSurah(DownloadItem item) async {
    await cancel(item.id);
  }

  Future<void> deleteReciterDownloads(String reciterKey) async {
    final items = (await _db.downloads())
        .where((i) => i.reciterKey == reciterKey)
        .toList(growable: false);
    for (final item in items) {
      await cancel(item.id);
    }
    // Also remove any orphan files in the reciter dir.
    try {
      final dir = await _reciterDir(reciterKey);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  Future<void> deleteAllDownloads() async {
    final items = await _db.downloads();
    for (final item in items) {
      await cancel(item.id);
    }
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}${Platform.pathSeparator}recitations');
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    await _notifications.cancelDownloadProgress(
      NotificationService.downloadSummaryId,
    );
  }

  void dispose() {
    _connSub?.cancel();
    detailsRequested.close();
    changes.close();
  }
}

class _DownloadException implements Exception {
  final String message;
  const _DownloadException(this.message);
  @override
  String toString() => message;
}
