/// جدولة محلية لإشعارات الفلك. يستخدم قناة مستقلة عن إشعارات الأذان، ويُلغي
/// فقط معرّفات الفلك المحجوزة حتى لا تمسّ تنبيهات الصلاة. لا يُرسل أي شيء للخادم.
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/prefs.dart';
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
    );
    _ready = true;
  }

  void _safeSetLocalZone() {
    try {
      tz.setLocalLocation(tz.getLocation(DateTime.now().timeZoneName));
    } catch (_) {
      try {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      } catch (_) {
        // يبقى UTC؛ التنبيه لا يمنع بقية الميزات.
      }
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
