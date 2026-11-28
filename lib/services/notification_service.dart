import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/constants.dart';
import '../core/prefs.dart';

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
  NotificationService();

  /// معرّفات أزرار الإشعار النهائي تُمرَّر إلى التطبيق دون فتح أي نص ديني أو سر.
  static const String retryAction = 'download_retry';
  static const String detailsAction = 'download_details';

  static const int downloadProgressId = 770010;
  static const int downloadSummaryId = 770002;

  /// تُسجَّل مرة واحدة من DownloadService؛ لا تُخزَّن أي بيانات في الإشعار.
  static void Function(String action)? onDownloadAction;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    _safeSetLocalZone();

    const android = AndroidInitializationSettings('@drawable/ic_stat_noor');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: false,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin),
      onDidReceiveNotificationResponse: (response) {
        final action = response.actionId;
        if (action != null &&
            (action == retryAction || action == detailsAction)) {
          onDownloadAction?.call(action);
        }
      },
    );

    if (Platform.isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } else if (Platform.isIOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: false, sound: true);
    }
    _ready = true;
  }

  void _safeSetLocalZone() {
    try {
      final name = DateTime.now().timeZoneName;
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      try {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      } catch (_) {
        // يبقى UTC؛ التحذير لا يمنع عمل التطبيق.
      }
    }
  }

  Future<void> scheduleDay({
    required DateTime now,
    required Map<String, DateTime> timings,
    Map<String, DateTime>? tomorrowTimings,
  }) async {
    await init();
    await _plugin.cancelAll();

    for (final key in kActualPrayers) {
      if (!await AppPrefs.notificationEnabled(key)) continue;
      var time = timings[key];
      if (time == null) continue;
      if (time.isBefore(now)) {
        time = tomorrowTimings?[key] ?? time.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        id: kActualPrayers.indexOf(key) + 1,
        title: 'حان وقت ${kPrayerNamesAr[key]}',
        body: 'حيّ على الصلاة، حيّ على الفلاح',
        scheduledDate: tz.TZDateTime.from(time, tz.local),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'noor_prayers',
            'مواقيت الصلاة',
            channelDescription: 'تنبيهات الأذان',
            importance: Importance.max,
            priority: Priority.high,
            icon: 'ic_stat_noor',
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: key,
      );
    }
  }

  /// معرّف إشعار واحد لتوقف تحميل المصحف لعدم توفر الإنترنت.
  static const int mushafStoppedNotificationId = 770001;

  /// إشعار ملخّص واحد عند توقف طابور التحميل لعدم الاتصال؛ لا إغراق لكل سورة.
  Future<void> showMushafStopped(int done, int total) async {
    await init();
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

  Future<void> cancelAll() => _plugin.cancelAll();
}
