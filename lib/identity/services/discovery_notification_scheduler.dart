/// جدولة محلية لإشعارات الهوية/الاكتشاف. قناة ومعرّفات منفصلة عن الأذان
/// والإشعارات الفلكية السابقة؛ لا تُلغي تنبيهات الآخرين ولا تُرسل بيانات للخادم.
library;

import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../discovery/models/daily_digest_settings.dart';
import '../../discovery/services/daily_discovery_engine.dart';
import '../../discovery/services/daily_discovery_service.dart';
import '../../discovery/services/discovery_notification_planner.dart';
import '../../services/device_timezone.dart';
import '../../services/notification_service.dart';
import '../repositories/identity_repository.dart';

class DiscoveryNotificationScheduler {
  DiscoveryNotificationScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    this.planner = const DiscoveryNotificationPlanner(),
    this.firstId = 3000,
    this.lastId = 3099,
    this.timezoneReader,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final DeviceTimezoneReader? timezoneReader;
  final DiscoveryNotificationPlanner planner;
  final int firstId;
  final int lastId;
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await applyDeviceTimezone(reader: timezoneReader);
    const android = AndroidInitializationSettings('@drawable/ic_stat_noor');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: false,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin),
      onDidReceiveNotificationResponse: NotificationService.handleResponse,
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

  /// يعيد ما جرى جدولته فعلًا؛ لا يدّعي جدولة تنبيه لم يُقبل على الجهاز.
  ///
  /// P1: إشعار واحد مجمع (combined) يوميًا الساعة `digest.hour:digest.minute`
  /// بتوقيت الجهاز المحلي (الافتراض 07:00). يجمع مقتطفات من الأقسام المفعّلة
  /// (`religious`, `astronomy`, `historical`, `scientific`). تنبيهات الصلاة
  /// وأحداث الرصد الدقيقة يديرها خدمات منفصلة ولا تُكرّر هنا. **يُلغي الإشعارات
  /// القديمة أولًا دائمًا، حتى عند كون قائمة المحتوى فارغة.**
  Future<List<PlannedReminder>> sync({
    required IdentityRepository identityRepository,
    required DailyDiscoveryService discoveryService,
    DateTime? now,
  }) async {
    final moment = now ?? DateTime.now();
    final identity = await identityRepository.load();
    final digest = identity.digest;
    final feed = await discoveryService.load(now: moment);

    await init();
    // P1: ألغِ الإشعارات القديمة أولًا؛ لا ترجع قبل الإلغاء.
    for (var id = firstId; id <= lastId; id++) {
      await _plugin.cancel(id: id);
    }

    final snippets = _buildSnippets(feed, digest);
    if (snippets.isEmpty) return const <PlannedReminder>[];

    final scheduledLocal = _nextAt(moment, digest.hour, digest.minute);
    final reminder = PlannedReminder(
      channel: 'daily_digest',
      titleAr: 'اكتشاف نور اليومي',
      bodyAr: snippets.join('\n\n'),
      scheduledLocal: scheduledLocal,
      eventId: 'daily_digest:${_dateStamp(moment)}',
    );
    await _plugin.zonedSchedule(
      id: firstId,
      title: reminder.titleAr,
      body: reminder.bodyAr,
      scheduledDate: tz.TZDateTime.from(reminder.scheduledLocal, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'noor_daily_discovery',
          'اكتشاف نور اليومي',
          channelDescription: 'ملخص يومي مجمع حسب اختياراتك الساعة 07:00',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: 'ic_stat_noor',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: 'daily_digest:${_dateStamp(moment)}',
    );
    return <PlannedReminder>[reminder];
  }

  /// يبني مقتطفات الملخص من الأقسام المفعّلة فقط، بلا نص ديني مخترع.
  List<String> _buildSnippets(DiscoveryFeed feed, DailyDigestSettings digest) {
    final snippets = <String>[];
    final learning = feed.learning;

    if (digest.religious) {
      final islamic = learning.islamicFocus.take(1).toList();
      if (islamic.isNotEmpty) {
        snippets.add('ديني\n${islamic.first}');
      }
    }

    if (digest.astronomy) {
      final primary =
          feed.primary ?? (feed.events.isNotEmpty ? feed.events.first : null);
      final event = primary?.event;
      if (event != null) {
        snippets.add(
          'فلك\n${event.titleAr}\n${event.timeLabelAr}\nالمصدر: ${event.sourceName}',
        );
      }
    }

    if (digest.historical) {
      final historical = learning.historicalClaims.take(1).toList();
      if (historical.isNotEmpty) {
        final c = historical.first;
        snippets.add(
          'تاريخي\n${c.titleAr}\n${c.bodyAr}\nالمصدر: ${c.sourceName}',
        );
      }
    }

    if (digest.scientific) {
      final scientific = learning.scientificClaims.take(1).toList();
      if (scientific.isNotEmpty) {
        final c = scientific.first;
        snippets.add(
          'علمي\n${c.titleAr}\n${c.bodyAr}\nالمصدر: ${c.sourceName}',
        );
      }
    }

    return snippets;
  }

  String _dateStamp(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  /// أول `hour:minute` محلي بعد `now`. الافتراض 07:00 بتوقيت الجهاز.
  DateTime _nextAt(DateTime now, int hour, int minute) {
    var candidate = DateTime(now.year, now.month, now.day, hour, minute);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  Future<void> cancelAll() async {
    await init();
    for (var id = firstId; id <= lastId; id++) {
      await _plugin.cancel(id: id);
    }
  }
}
