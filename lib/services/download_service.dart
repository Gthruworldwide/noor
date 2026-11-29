import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/api.dart';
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

/// أسباب عربية بسيطة تُعرض للمستخدم؛ التفاصيل التقنية تبقى في السجل المحلي.
String describeDownloadError(Object e) {
  if (e is _DownloadException) return e.message;
  if (e is SocketException) return 'انقطاع الإنترنت أو تعذّر الاتصال بالخادم';
  if (e is TimeoutException) return 'انتهت مهلة الاتصال بالخادم';
  if (e is http.ClientException) return 'تعذّر الاتصال بالخادم';
  return 'تعذّر التحميل';
}

/// محرك تحميل **متسلسل وموثوق بـ Dart HTTP** (لا WorkManager/background_downloader،
/// ولا 114 مهمة متوازية). سورة واحدة تلو الأخرى؛ فشل سورة لا يوقف الدفعة،
/// ويُعاد المحاولة ثلاث مرات بفاصل متزايد قبل تسجيلها في الملخّص النهائي.
///
/// الحفظ في التخزين الداخلي `recitations/<reciterId>/<NNN>.mp3` (لا أذونات تخزين).
/// `.part` مؤقت ثم التحقق (حجم ≥ 50 KB + رأس MP3 صالح) قبل `.mp3`،
/// دون رفض الملف لمجرد اختلاف طوله عن Content-Length الذي أرسله الخادم.
/// السور المحمّلة مسبقًا تُتخطّى. الحالة تُخزَّن محليًا في sqflite.
class DownloadService {
  DownloadService({
    ApiClient? api,
    AppDatabase? db,
    NotificationService? notifications,
    http.Client? httpClient,
    Future<void> Function(Duration)? sleepFor,
  }) : _api = api ?? ApiClient(),
       _db = db ?? AppDatabase.instance,
       _notifications = notifications ?? NotificationService(),
       _http = httpClient ?? http.Client(),
       _sleep = sleepFor ?? ((d) => Future<void>.delayed(d)) {
    NotificationService.onDownloadAction = _onNotificationAction;
  }

  /// إشعار واحد فقط للتحميل الجاري (Single Notification ID).
  static const String kNoorMushafGroup = 'noor_mushaf';
  static const int kNoorDownloadNotificationId =
      NotificationService.downloadProgressId;
  static const int kNoorDownloadStoppedNotificationId =
      NotificationService.mushafStoppedNotificationId;
  // الاسم القديم للتوافق.
  static const String kNoorMushafNotificationId = 'noor_mushaf_download';

  /// أصغر حجم نقبله قبل إعلان اكتمال السورة: ٥٠ كيلوبايت، مع رأس MP3 صالح.
  static const int kMinMp3Bytes = 50 * 1024;
  static const Duration _requestTimeout = Duration(seconds: 100);
  static const Duration _notifyInterval = Duration(seconds: 2);

  final ApiClient _api;
  final AppDatabase _db;
  final NotificationService _notifications;
  final http.Client _http;
  final Future<void> Function(Duration) _sleep;
  AppDatabase get database => _db;

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _started = false;

  bool _running = false;
  bool _halted = false; // توقف فوري عند أول فشل
  bool _cancelRequested = false;
  int _lastNotifyMs = 0;
  int _savedThisRun = 0;
  int _totalInBatch = 0;
  int _processedInBatch = 0;
  final List<DownloadItem> _failedItems = [];
  DownloadItem? _currentBatchItem;

  /// زر «التفاصيل» في الإشعار النهائي يفتح شاشة التحميلات.
  final StreamController<void> detailsRequested =
      StreamController<void>.broadcast();

  /// إذا ضُغط الزر والتطبيق مغلق، يُفتح الذهاب إلى التحميلات عند العودة.
  bool _detailsPending = false;

  bool consumeDetailsRequest() {
    final pending = _detailsPending;
    _detailsPending = false;
    return pending;
  }

  /// تحديثات التقدّم للواجهة.
  final StreamController<DownloadItem> changes =
      StreamController<DownloadItem>.broadcast();

  /// تشخيص محلي لا يُرسل لأي جهة (لا يوقف التحميل).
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
    // نفس الخطأ يظهر في شاشة التشخيص العامة مع اسم المضيف فقط،
    // حتى لو تعذّر فتح قاعدة بيانات التنزيلات أو كانت الشاشة أخرى.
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

  /// إعادة المحاولة من الإشعار النهائي: تُعيد جدولة السور التي أخفقت فقط.
  Future<void> retryFailed() async {
    if (_failedItems.isEmpty || _running) return;
    final retry = List<DownloadItem>.from(_failedItems);
    _failedItems.clear();
    await _db.clearFailedDownloads();
    _totalInBatch = retry.length;
    _processedInBatch = 0;
    _savedThisRun = 0;
    _halted = false;
    _cancelRequested = false;
    await _notifications.cancelDownloadProgress(
      NotificationService.downloadSummaryId,
    );
    await WakelockPlus.enable();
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
    // اكتشاف انقطاع الإنترنت → إيقاف فوري + إشعار واحد.
    _connSub?.cancel();
    _connSub = _connectivity.onConnectivityChanged.listen((results) {
      if (results.contains(ConnectivityResult.none) || results.isEmpty) {
        unawaited(_haltOnFailure(cause: 'انقطاع الإنترنت', httpCode: null));
      }
    });
    // لا FileDownloader/WorkManager. Wi-Fi افتراضيًا كتفضيل للمستخدم فقط.
    await AppPrefs.wifiOnly();
    await resumeQueue();
  }

  /// محفوظ للتوافق مع الإعدادات؛ لا يحجز Wi-Fi بالقوة لأن المحرك Dart مباشر.
  Future<void> setWifiOnly(bool enabled) async {
    await AppPrefs.setWifiOnly(enabled);
  }

  /// الحجم قبل البدء عبر HEAD. null إن غاب Content-Length: لا نخترع تقديرًا.
  Future<int?> estimateTotalBytes(List<({String url, int surah})> files) async {
    var total = 0;
    for (final f in files) {
      final s = await _api.contentLength(f.url);
      if (s == null) return null;
      total += s;
    }
    return total;
  }

  /// إعادة التشغيل المحلي: كل سورة محلية صالحة موجودة → done، الباقي متسلسل.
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
      // إن كان الملف المحلي صالحًا نؤرشفه ولا نعيد التحميل.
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
    await WakelockPlus.enable();
    unawaited(_runSequential(pending));
  }

  /// يضيف المصحف كاملًا ويبدأ **تحميلًا متسلسلًا** سورة سورة.
  Future<List<DownloadItem>> enqueueMushaf({
    required String reciterKey,
    required String reciterName,
    required int moshafId,
    required List<int> surahNumbers,
    required String Function(int surah) urlFor,
  }) async {
    // P1: فحص اتصال فعلي قبل بدء الدفعة؛ Wi‑Fi ليس إنترنت ولا يُفترض إنترنت.
    if (!await _api.hasInternet()) throw const NetworkFailure();
    if (!await _hasSuitableConnection()) throw const NetworkFailure();
    // دفعة جديدة: لا تظهر حالات الفشل القديمة في الإشعار النهائي.
    await _db.clearFailedDownloads();
    _cancelRequested = false;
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
      // تخطّي السور المحمّلة مسبقًا تلقائيًا.
      final local = await _resolveLocal(item);
      if (local != null) {
        await _markDone(item, local);
        _savedThisRun++;
      } else {
        await _db.saveDownload(item);
        items.add(item);
      }
    }
    await WakelockPlus.enable();
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    await _notifications.cancelDownloadProgress(
      NotificationService.downloadSummaryId,
    );
    unawaited(_runSequential(items));
    return items;
  }

  /// تحميل سورة واحدة بضغطة (زر فردي). true عند اكتمال حفظها.
  Future<bool> downloadSurah({
    required String reciterKey,
    required String reciterName,
    required int moshafId,
    required int surah,
    required String url,
  }) async {
    _cancelRequested = false;
    _halted = false;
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
    final local = await _resolveLocal(item);
    if (local != null) {
      await _markDone(item, local);
      return true;
    }
    if (!await _api.hasInternet() || !await _hasSuitableConnection()) {
      await _haltOnFailure(
        cause: 'انقطاع الإنترنت',
        httpCode: null,
        item: item,
      );
      return false;
    }
    await WakelockPlus.enable();
    await _db.saveDownload(item);
    final ok = await _downloadOne(item);
    await _releaseWakelock();
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    if (ok) _savedThisRun++;
    return ok;
  }

  /// هل السورة محمّلة محليًا بملف صالح؟ (يُفحص القرص أولًا).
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

  /// مسار الملف المحلي المتوقع `recitations/<reciterId>/<NNN>.mp3`.
  Future<File> localSurahFile(
    String reciterKey,
    int moshafId,
    int surah,
  ) async {
    final dir = await _reciterDir(reciterKey);
    return File('${dir.path}${Platform.pathSeparator}${_pad(surah)}.mp3');
  }

  // ---------------- المحرك المتسلسل ----------------

  Future<void> _runSequential(List<DownloadItem> items) async {
    if (_running) return;
    _running = true;
    try {
      for (final item in items) {
        if (_halted || _cancelRequested) break;
        await _notifyBatchProgress(force: true);
        final ok = await _downloadOneWithRetries(item);
        if (ok) _savedThisRun++;
        _processedInBatch++;
        await _notifyBatchProgress(force: true);
      }
    } finally {
      _running = false;
      await _releaseWakelock();
      await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
      // إشعار نهائي واحد فقط عند وجود سور فاشلة، بلا إشعار لكل سورة.
      if (_failedItems.isNotEmpty && !_cancelRequested) {
        await _notifications.showDownloadSummary(
          failed: _failedItems.length,
          done: _savedThisRun,
          total: _totalInBatch,
        );
      }
    }
  }

  /// ثلاث محاولات لكل سورة: ثانيتان ثم أربع ثم ثمانٍ، دون إيقاف الدفعة.
  Future<bool> _downloadOneWithRetries(DownloadItem item) async {
    final attempts = AppConstants.maxDownloadRetries;
    _currentBatchItem = item;
    try {
      for (var attempt = 0; attempt < attempts; attempt++) {
        if (_halted || _cancelRequested) break;
        final ok = await _downloadOne(item, withinBatch: true);
        if (ok) return true;
        if (attempt < attempts - 1 && !_halted && !_cancelRequested) {
          await _sleep(Duration(seconds: 2 << attempt));
        }
      }
      if (!_halted && !_cancelRequested) {
        await _recordFailed(item, item.error ?? 'تعذّر التحميل');
      }
      return false;
    } finally {
      _currentBatchItem = null;
    }
  }

  /// تسجيل فشل سورة داخل الدفعة بلا إشعار منفصل ولا إيقاف للطابور.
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

  /// إشعار واحد مستمر للدفعة، يُحدَّث عند اكتمال كل سورة لا لكل سورة على حدة.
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
    // تخطّي السور المحمّلة مسبقًا.
    final existing = await _resolveLocal(item);
    if (existing != null) {
      await _markDone(item, existing);
      return true;
    }

    // P1: فحص اتصال فعلي قبل بدء كل مهمة؛ Wi‑Fi only مُطبَّق لا مجرد حفظ.
    if (!await _hasSuitableConnection()) {
      return false;
    }

    final target = await localSurahFile(
      item.reciterKey,
      item.moshafId,
      item.surahNumber,
    );
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');
    await _deleteQuietly(part);

    await _notifyProgress(item, 0);

    try {
      final request = http.Request('GET', Uri.parse(item.url))
        ..followRedirects = true
        ..maxRedirects = 5
        ..headers['User-Agent'] = 'NoorApp/1.0 (Android)'
        ..headers['Accept'] = 'audio/*,*/*';
      final streamed = await _http.send(request).timeout(_requestTimeout);

      await recordDiagnostic(
        taskId: item.id,
        status: 'http',
        url: item.url,
        httpCode: streamed.statusCode,
        location: streamed.headers['location'],
        detail:
            'content-type=${streamed.headers['content-type']} content-length=${streamed.contentLength}',
      );

      if (streamed.statusCode != 200) {
        await _drainQuietly(streamed.stream);
        throw _DownloadException(
          'تعذّر الاتصال بالخادم',
          httpCode: streamed.statusCode,
        );
      }
      // نقبل أي نوع استجابة صوتية؛ لا نرفض content-type، نتحقق لاحقًا من MP3.

      final expectedLength = streamed.contentLength;
      final sink = part.openWrite();
      var received = 0;
      try {
        await for (final chunk in streamed.stream) {
          if (_cancelRequested || _halted) {
            await sink.close();
            await _deleteQuietly(part);
            throw const _DownloadException('أُلغي التحميل');
          }
          sink.add(chunk);
          received += chunk.length;
          final total = expectedLength;
          final p = total != null && total > 0 ? received / total : 0.0;
          await _notifyProgress(item, p.clamp(0.0, 0.99));
        }
      } finally {
        await sink.close();
      }

      // التحقق قبل إعادة التسمية إلى .mp3.
      final len = await part.length();
      if (len < kMinMp3Bytes) {
        await _deleteQuietly(part);
        throw const _DownloadException('الملف المحمّل غير صالح. أعد المحاولة.');
      }
      final header = (await part.openRead(0, 16).toList())
          .expand((c) => c)
          .toList(growable: false);
      if (!isMp3Bytes(header)) {
        await _deleteQuietly(part);
        throw const _DownloadException('الملف المحمّل ليس تلاوة MP3 صالحة');
      }
      // لا نرفض ملفًا مكتملًا لمجرد اختلاف Content-Length: الخادم قد يرسل
      // قيمة من ذاكرة التخزين المؤقت أو يغيّر طول الوحدة الصوتية.
      // المعيار المعتمد: الحجم الأدنى + رأس MP3، وكلاهما تحقق أعلاه.

      await _deleteQuietly(target);
      await part.rename(target.path); // .part → .mp3 بعد التحقق
      await _markDone(item, target);
      await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
      return true;
    } catch (e) {
      await _deleteQuietly(part);
      final code = e is _DownloadException ? e.httpCode : null;
      final cause = _describe(e);
      await recordDiagnostic(
        taskId: item.id,
        status: 'failure',
        url: item.url,
        exceptionType: e.runtimeType.toString(),
        httpCode: code,
        detail: e.toString(),
      );
      await _recordFailureProbe(item, 'failure');
      item.error = cause;
      if (!withinBatch) {
        await _haltOnFailure(cause: cause, httpCode: code, item: item);
      }
      return false;
    }
  }

  /// في الدفعة لا نُصدر إشعارًا منفصلًا؛ الملخّص النهائي يكفي.
  /// خارج الدفعة (تحميل سورة واحدة) نُظهر إشعار توقف واحدًا بالسبب.
  Future<void> _haltOnFailure({
    required String cause,
    required int? httpCode,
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

  /// تحديث الواجهة فقط؛ الإشعار الجماعي يُدار في `_notifyBatchProgress`.
  Future<void> _notifyProgress(DownloadItem item, double p) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (p > 0 &&
        p < 0.99 &&
        now - _lastNotifyMs < _notifyInterval.inMilliseconds) {
      return; // تحديث كل ثانيتين كحد أقصى
    }
    _lastNotifyMs = now;
    item
      ..progress = p
      ..status = DownloadStatus.downloading;
    _persistAndNotify(item);
  }

  /// P1: فحص اتصال فعلي عبر connectivity_plus. لا نعتبر Wi‑Fi = إنترنت.
  /// عند `wifiOnly` نطلب Wi‑Fi (أو Ethernet)؛ وإلا نكتفي بعدم `none`.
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
    // 1) المسار المحفوظ في db إن كان صالحًا.
    if (item.localPath.isNotEmpty) {
      final f = File(item.localPath);
      if (await _isValidMp3(f)) return f;
    }
    // 2) المسار القياسي recitations/<reciterId>/<NNN>.mp3.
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

  Future<void> _drainQuietly(Stream<List<int>> s) async {
    try {
      await s.drain<void>();
    } catch (_) {}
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

  Future<void> _releaseWakelock() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }

  Future<void> pause(String id) async {
    _cancelRequested = true; // محرك متسلسل بسيط: يوقف بعد الحالي
  }

  Future<void> resume(String id) async {
    final all = await _db.downloads();
    final item = all.where((i) => i.id == id).firstOrNull;
    if (item == null) return;
    final local = await _resolveLocal(item);
    if (local != null) {
      await _markDone(item, local);
      return;
    }
    _cancelRequested = false;
    _halted = false;
    await _downloadOne(item);
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
  }

  Future<void> cancel(String id) async {
    _cancelRequested = true;
    _halted = true;
    final all = await _db.downloads();
    final item = all.where((i) => i.id == id).firstOrNull;
    if (item == null) return;
    await _notifications.cancelDownloadProgress(kNoorDownloadNotificationId);
    // P1: إلغاء فردي يحذف السجل المحدد فقط، لا كل تنزيلات القارئ/المصحف.
    await _db.deleteDownload(item.id);
    final path = item.localPath;
    if (path.isNotEmpty) await _deleteQuietly(File(path));
  }

  Future<int> usedBytes() async {
    final items = await _db.downloads();
    return items.fold<int>(0, (sum, i) => sum + i.bytes);
  }

  String moshafDir(int id) => id.toString();

  void dispose() {
    _connSub?.cancel();
    _http.close();
    detailsRequested.close();
    changes.close();
  }
}

class _DownloadException implements Exception {
  final String message;
  final int? httpCode;
  const _DownloadException(this.message, {this.httpCode});
  @override
  String toString() => message;
}
