import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/constants.dart';
import '../core/prefs.dart';

/// إشعارات الأذان محليًا بالكامل (بدون أي إرسال للخادم).
class NotificationService {
  NotificationService();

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

  Future<void> cancelAll() => _plugin.cancelAll();
}
