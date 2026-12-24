/// جدولة محلية لإشعارات الفلك. يستخدم قناة مستقلة عن إشعارات الأذان، ويُلغي
/// فقط معرّفات الفلك المحجوزة حتى لا تمسّ تنبيهات الصلاة. لا يُرسل أي شيء للخادم.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/prefs.dart';
import '../../services/device_timezone.dart';
import '../../services/notification_service.dart';
import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import 'astronomy_notification_planner.dart';
import 'astronomy_notification_types.dart';

const NotificationDetails _kAstroNotificationDetails = NotificationDetails(
  android: AndroidNotificationDetails(
    'noor_astronomy',
    'إشعارات الفلك',
    channelDescription: 'تنبيهات أحداث الرصد الموثّقة',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    icon: 'ic_stat_noor',
  ),
  iOS: DarwinNotificationDetails(),
);

class AstronomyNotificationScheduler {
  AstronomyNotificationScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    this._planner = const AstronomyNotificationPlanner(),
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final AstronomyNotificationPlanner _planner;
  bool _ready = false;
  bool _unsupported = false;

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
      await applyDeviceTimezone();

      final platformType = FlutterLocalNotificationsPlatform
          .instance
          .runtimeType
          .toString();
      final isMockPlatform = !platformType.contains('MethodChannel');
      if (isMockPlatform) {
        _ready = true;
        return;
      }

      const android = AndroidInitializationSettings('@drawable/ic_stat_noor');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: false,
        requestSoundPermission: true,
      );
      const linux = LinuxInitializationSettings(defaultActionName: 'فتح');
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: android,
          iOS: darwin,
          macOS: darwin,
          linux: linux,
        ),
        onDidReceiveNotificationResponse: NotificationService.handleResponse,
      );
      _ready = true;
    } on MissingPluginException {
      _unsupported = true;
    } catch (_) {
      _unsupported = true;
    }
  }

  /// يعيد الإشعارات التي جرى جدولتها فعلًا، لعرضها للمستخدم دون ادّعاء أكثر.
  Future<List<AstroNotice>> sync({
    required AstronomyRepository repository,
    DateTime? now,
    int days = 30,
  }) async {
    final moment = now ?? DateTime.now();
    final enabled = <String, bool>{
      for (final category in kAstroNotificationCategories)
        category.key: await AppPrefs.astroNotificationEnabled(category.key),
    };
    final events = await repository.upcomingEvents(now: moment, days: days);
    final notices = _planner.plan(
      events: events,
      enabledCategories: enabled,
      now: moment,
      days: days,
    );

    await init();
    if (!_ready) return notices;
    // لا نستخدم cancelAll لأنه قد يُلغي تنبيهات الأذان أيضًا.
    for (var id = _planner.firstId; id <= _planner.lastId; id++) {
      await _plugin.cancel(id: id);
    }
    for (final notice in notices) {
      await _plugin.zonedSchedule(
        id: notice.notificationId,
        title: notice.titleAr,
        body: notice.bodyAr,
        scheduledDate: tz.TZDateTime.from(notice.remindAtLocal, tz.local),
        notificationDetails: _kAstroNotificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: notice.eventId,
      );
    }
    return notices;
  }

  /// تذكير حدث واحد من متصفح السنة. يستخدم معرّفًا محجوزًا للتذكيرات الفردية
  /// ولا يُلغي الجدولة الجماعية ولا تنبيهات الأذان أو الاكتشاف.
  Future<AstroNotice?> remind({required SkyEvent event, DateTime? now}) async {
    final notice = _planner.noticeFor(
      event: event,
      now: now ?? DateTime.now(),
      notificationId: _planner.adHocIdFor(event.id),
    );
    if (notice == null) return null;
    await init();
    if (!_ready) return notice;
    // إعادة الضغط على «ذكّرني» تُحدّث نفس المعرّف فقط؛ لا cancelAll هنا.
    await _plugin.cancel(id: notice.notificationId);
    await _plugin.zonedSchedule(
      id: notice.notificationId,
      title: notice.titleAr,
      body: notice.bodyAr,
      scheduledDate: tz.TZDateTime.from(notice.remindAtLocal, tz.local),
      notificationDetails: _kAstroNotificationDetails,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: notice.eventId,
    );
    return notice;
  }
}
