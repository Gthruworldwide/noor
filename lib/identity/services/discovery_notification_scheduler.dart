/// جدولة محلية لإشعارات الهوية/الاكتشاف. قناة ومعرّفات منفصلة عن الأذان
/// والإشعارات الفلكية السابقة؛ لا تُلغي تنبيهات الآخرين ولا تُرسل بيانات للخادم.
library;

import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../discovery/services/daily_discovery_service.dart';
import '../../discovery/services/discovery_notification_planner.dart';
import '../repositories/identity_repository.dart';

class DiscoveryNotificationScheduler {
  DiscoveryNotificationScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    this.planner = const DiscoveryNotificationPlanner(),
    this.firstId = 3000,
    this.lastId = 3099,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final DiscoveryNotificationPlanner planner;
  final int firstId;
  final int lastId;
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
    }
    _ready = true;
  }

  void _safeSetLocalZone() {
    try {
      tz.setLocalLocation(tz.getLocation(DateTime.now().timeZoneName));
    } on Object {
      try {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      } on Object {
        // يبقى UTC؛ بقية الميزات لا تتوقف على الإشعارات.
      }
    }
  }

  /// يعيد ما جرى جدولته فعلًا؛ لا يدّعي جدولة تنبيه لم يُقبل على الجهاز.
  Future<List<PlannedReminder>> sync({
    required IdentityRepository identityRepository,
    required DailyDiscoveryService discoveryService,
    DateTime? now,
  }) async {
    final moment = now ?? DateTime.now();
    final identity = await identityRepository.load();
    final feed = await discoveryService.load(now: moment);
    final reminders = planner.plan(identity: identity, feed: feed, now: moment);
    // تنبيهات الصلاة يديرها NotificationService القائم، ولا نكررها هنا.
    final scheduled = reminders
        .where((reminder) => reminder.channel != 'prayer')
        .take(lastId - firstId + 1)
        .toList(growable: false);
    if (scheduled.isEmpty) return scheduled;

    await init();
    for (var id = firstId; id <= lastId; id++) {
      await _plugin.cancel(id: id);
    }
    for (var index = 0; index < scheduled.length; index++) {
      final reminder = scheduled[index];
      await _plugin.zonedSchedule(
        id: firstId + index,
        title: reminder.titleAr,
        body: reminder.bodyAr,
        scheduledDate: tz.TZDateTime.from(reminder.scheduledLocal, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'noor_daily_discovery',
            'اكتشاف نور اليومي',
            channelDescription: 'تذكيرات محلية حسب اختياراتك ووقت الراحة',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            icon: 'ic_stat_noor',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: reminder.eventId ?? reminder.channel,
      );
    }
    return scheduled;
  }

  Future<void> cancelAll() async {
    await init();
    for (var id = firstId; id <= lastId; id++) {
      await _plugin.cancel(id: id);
    }
  }
}
