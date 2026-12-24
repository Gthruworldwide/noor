import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/constants.dart';
import '../core/prefs.dart';
import 'device_timezone.dart';

/// نص إشعار التقدم الجماعي: سورة واحدة تُحدَّث، بلا إشعار لكل سورة.
String downloadProgressTitle(int done, int total) =>
    'جارٍ تحميل المصحف: $done من $total';

/// نص الإشعار النهائي بلغة بسيطة، بلا مصطلحات تقنية.
String downloadSummaryTitle(int failed) => 'تعذّر تحميل $failed سور';

String downloadSummaryBody(int done, int total) =>
    'تم حفظ $done من $total سورة';

const String kDownloadRetryActionLabel = 'إعادة المحاولة';
const String kDownloadDetailsActionLabel = 'التفاصيل';

/// إشعارات الأذان محليًا بالكامل (بدون أي إرسال للخادم).
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    this.timezoneReader,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// معرّفات أزرار الإشعار النهائي تُمرَّر إلى التطبيق دون فتح أي نص ديني أو سر.
  static const String retryAction = 'download_retry';
  static const String detailsAction = 'download_details';

  /// يُستدعى عند ضغط أي إشعار؛ الحمولة تُوجَّه إلى التنقل في DI.
  static void Function(String? payload)? onPayload;

  static const int downloadProgressId = 770010;
  static const int downloadSummaryId = 770002;

  /// تُسجَّل مرة واحدة من DownloadService؛ لا تُخزَّن أي بيانات في الإشعار.
  static void Function(String action)? onDownloadAction;

  final FlutterLocalNotificationsPlugin _plugin;
  final DeviceTimezoneReader? timezoneReader;
  bool _ready = false;
  bool _unsupported = false;
  bool _mockPlatform = false;

  bool get _supportsNotifications =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (_ready || _unsupported) return;
    if (!_supportsNotifications) {
      _unsupported = true;
      return;
    }
    try {
      tzdata.initializeTimeZones();
      await _applyTimezone();

      // In tests, a mock FlutterLocalNotificationsPlatform may be injected.
      // Skip real plugin initialization to keep mock behavior intact.
      final platformType = FlutterLocalNotificationsPlatform
          .instance
          .runtimeType
          .toString();
      final isMockPlatform = !platformType.contains('MethodChannel');

      if (isMockPlatform) {
        _mockPlatform = true;
        _ready = true;
        return;
      }

      const android = AndroidInitializationSettings('@drawable/ic_stat_noor');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: false,
        requestSoundPermission: true,
      );
      final linux = LinuxInitializationSettings(defaultActionName: 'فتح');
      await _plugin.initialize(
        settings: InitializationSettings(
          android: android,
          iOS: darwin,
          macOS: darwin,
          linux: linux,
        ),
        onDidReceiveNotificationResponse: handleResponse,
      );

      if (Platform.isAndroid) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.requestNotificationsPermission();
        await androidPlugin?.requestExactAlarmsPermission();
      } else if (Platform.isIOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: false, sound: true);
      }
      _ready = true;
    } on MissingPluginException {
      _unsupported = true;
    } catch (_) {
      _unsupported = true;
    }
  }

  /// معالج واحد مشترك بين كل خدمات الإشعارات حتى لا يتجاوز آخر initialize
  /// معرّفات التنقل أو أزرار التحميل.
  static void handleResponse(NotificationResponse response) {
    final action = response.actionId;
    if (action != null && (action == retryAction || action == detailsAction)) {
      onDownloadAction?.call(action);
    }
    final payload = response.payload;
    if (payload != null) onPayload?.call(payload);
  }

  /// تطبيق آمن للمنطقة الزمنية المُعطاة، مع رجوع إلى قراءة الجهاز.
  Future<void> applyTimezone(String iana) async {
    try {
      tz.setLocalLocation(tz.getLocation(iana));
    } catch (_) {
      await _applyTimezone();
    }
  }

  Future<void> _applyTimezone() async {
    final zone = await resolveDeviceTimezone(reader: timezoneReader);
    try {
      tz.setLocalLocation(tz.getLocation(zone));
    } catch (_) {
      //resolveDeviceTimezone يضمن معرّفًا صالحًا؛ لا شيء آخر نفعله هنا.
    }
  }

  /// معرّفات الأذان المحجوزة: 1..5 فقط. باقي المعرّفات لا تُمسّ هنا.
  static int prayerNotificationId(int index) => index + 1;

  Future<void> scheduleDay({
    required DateTime now,
    required Map<String, DateTime> timings,
    Map<String, DateTime>? tomorrowTimings,
  }) async {
    await init();
    if (!_ready) return;
    // لا cancelAll: معرّفات التحميل والاكتشاف والفلك مستقلة ويجب أن تبقى.
    for (var index = 0; index < kActualPrayers.length; index++) {
      final id = prayerNotificationId(index);
      if (_mockPlatform) {
        await FlutterLocalNotificationsPlatform.instance.cancel(id: id);
      } else {
        await _plugin.cancel(id: id);
      }
    }

    for (final key in kActualPrayers) {
      if (!await AppPrefs.notificationEnabled(key)) continue;
      var time = timings[key];
      if (time == null) continue;
      if (time.isBefore(now)) {
        time = tomorrowTimings?[key] ?? time.add(const Duration(days: 1));
      }

      final id = prayerNotificationId(kActualPrayers.indexOf(key));
      final scheduledDate = tz.TZDateTime.from(time, tz.local);
      final title = 'حان وقت ${kPrayerNamesAr[key]}';
      const body = 'حيّ على الصلاة، حيّ على الفلاح';
      try {
        if (_mockPlatform) {
          await FlutterLocalNotificationsPlatform.instance.zonedSchedule(
            id: id,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            payload: key,
          );
        } else {
          await _plugin.zonedSchedule(
            id: id,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'noor_prayers',
                'مواقيت الصلاة',
                channelDescription: 'تنبيهات الأذان',
                importance: Importance.max,
                priority: Priority.high,
                icon: 'ic_stat_noor',
                sound: const RawResourceAndroidNotificationSound('adhan'),
              ),
              iOS: const DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            payload: key,
          );
        }
      } catch (_) {
        // Platform/mock initialization mismatch: skip this notification.
      }
    }
  }

  /// معرّف إشعار واحد لتوقف تحميل المصحف لعدم توفر الإنترنت.
  static const int mushafStoppedNotificationId = 770001;

  /// إشعار ملخّص واحد عند توقف طابور التحميل لعدم الاتصال؛ لا إغراق لكل سورة.
  Future<void> showMushafStopped(int done, int total) async {
    await init();
    if (!_ready) return;
    await _plugin.cancel(id: mushafStoppedNotificationId);
    await _plugin.show(
      id: mushafStoppedNotificationId,
      title: 'توقف التحميل',
      body: 'توقف التحميل لعدم توفر الإنترنت — تم تحميل $done من $total سورة',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'noor_downloads',
          'التحميلات',
          channelDescription: 'إشعارات تحميل المصحف',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: 'ic_stat_noor',
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// إشعار تقدم واحد هادئ (Single Notification ID)، تحديث كل ≤2 ثانية،
  /// onlyAlertOnce، بلا صوت/اهتزاز، قناة أقل أهمية.
  Future<void> showDownloadProgress({
    required int id,
    required String title,
    required String body,
    required int progress,
    required int max,
  }) async {
    await init();
    if (!_ready) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'noor_downloads_progress',
          'تقدم التحميل',
          channelDescription: 'تقدم تحميل المصحف',
          channelShowBadge: false,
          importance: Importance.low,
          priority: Priority.low,
          icon: 'ic_stat_noor',
          onlyAlertOnce: true,
          playSound: false,
          enableVibration: false,
          ongoing: true,
          showProgress: true,
          maxProgress: max,
          progress: progress,
        ),
        iOS: const DarwinNotificationDetails(
          presentSound: false,
          presentBanner: false,
          presentBadge: false,
        ),
      ),
    );
  }

  /// إشعار تقدّم واحد للدفعة كلها، يُحدَّث عند اكتمال كل سورة فقط.
  Future<void> showBatchDownloadProgress({
    required int done,
    required int total,
  }) async {
    await showDownloadProgress(
      id: downloadProgressId,
      title: downloadProgressTitle(done, total),
      body: 'الرجاء الانتظار',
      progress: done,
      max: total < 1 ? 1 : total,
    );
  }

  Future<void> cancelDownloadProgress(int id) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// إشعار واحد عند التوقف/الفشل بعد إلغاء التقدم.
  Future<void> showDownloadStopped({
    required int id,
    required String title,
    required String body,
  }) async {
    await init();
    if (!_ready) return;
    await _plugin.cancel(id: id);
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'noor_downloads',
          'التحميلات',
          channelDescription: 'إشعارات تحميل المصحف',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: 'ic_stat_noor',
          onlyAlertOnce: true,
          playSound: false,
          enableVibration: false,
          ongoing: false,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// إشعار نهائي واحد يلخّص الدفعة، فيه زرا «إعادة المحاولة» و«التفاصيل».
  /// على iOS تُفتح شاشة التحميلات لأن أزرار الإشعار تحتاج فئة إشعار مسجّلة.
  Future<void> showDownloadSummary({
    required int failed,
    required int done,
    required int total,
  }) async {
    await init();
    if (!_ready) return;
    await cancelDownloadProgress(downloadProgressId);
    await cancelDownloadProgress(downloadSummaryId);
    await _plugin.show(
      id: downloadSummaryId,
      title: downloadSummaryTitle(failed),
      body: downloadSummaryBody(done, total),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'noor_downloads',
          'التحميلات',
          channelDescription: 'إشعارات تحميل المصحف',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: 'ic_stat_noor',
          onlyAlertOnce: true,
          actions: [
            AndroidNotificationAction(
              retryAction,
              kDownloadRetryActionLabel,
              showsUserInterface: true,
            ),
            AndroidNotificationAction(
              detailsAction,
              kDownloadDetailsActionLabel,
              showsUserInterface: true,
            ),
          ],
        ),
        iOS: DarwinNotificationDetails(
          presentSound: false,
          presentBanner: true,
          presentBadge: false,
        ),
      ),
    );
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
  }
}
