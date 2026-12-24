import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:noor/core/constants.dart';
import 'package:noor/core/prefs.dart';
import 'package:noor/services/daily_notification_service.dart';
import 'package:noor/services/notification_service.dart';

class _RecordingPlatform extends FlutterLocalNotificationsPlatform {
  final List<int> cancelled = <int>[];
  final List<int> scheduled = <int>[];
  final List<tz.TZDateTime> scheduledDates = <tz.TZDateTime>[];
  final List<String?> bodies = <String?>[];
  final List<String?> titles = <String?>[];

  @override
  Future<void> cancel({required int id}) async {
    cancelled.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelled.add(-1);
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required tz.TZDateTime scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    scheduled.add(id);
    scheduledDates.add(scheduledDate);
    bodies.add(body);
    titles.add(title);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TargetPlatform? previousPlatform;
  late _RecordingPlatform platform;

  setUp(() async {
    previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await AppPrefs.instance;
    await prefs.clear();
    platform = _RecordingPlatform();
    FlutterLocalNotificationsPlatform.instance = platform;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = previousPlatform;
  });

  group('DailyNotificationPlanner', () {
    const planner = DailyNotificationPlanner();

    test('builds summary only for enabled categories', () {
      final plan = planner.buildPlan(
        now: DateTime(2026, 11, 29, 6, 0),
        time: '07:00',
        enabledCategories: const {
          'religious': true,
          'astronomical': false,
          'historical': true,
          'scientific': false,
        },
        content: const DailyNotificationContent(
          religious: 'آية اليوم من سورة البقرة',
          astronomical: 'حدث فلكي: اكتمال القمر',
          historical: 'التقويم المصري القديم',
          scientific: 'الشعرى اليمانية',
        ),
      );

      expect(plan, isNotNull);
      expect(plan!.id, DailyNotificationPlan.notificationId);
      expect(plan.title, 'ملخص نور اليومي');
      expect(plan.body, contains('ديني: آية اليوم من سورة البقرة'));
      expect(plan.body, contains('تاريخي: التقويم المصري القديم'));
      expect(plan.body, isNot(contains('فلكي:')));
      expect(plan.body, isNot(contains('علمي:')));
    });

    test('returns null when all categories are disabled', () {
      final plan = planner.buildPlan(
        now: DateTime(2026, 11, 29, 6, 0),
        time: '07:00',
        enabledCategories: const {
          'religious': false,
          'astronomical': false,
          'historical': false,
          'scientific': false,
        },
        content: const DailyNotificationContent(),
      );

      expect(plan, isNull);
    });

    test('uses next day when configured time already passed', () {
      final plan = planner.buildPlan(
        now: DateTime(2026, 11, 29, 8, 30),
        time: '07:00',
        enabledCategories: const {'religious': true},
        content: const DailyNotificationContent(religious: 'ذكر'),
      );

      expect(plan, isNotNull);
      expect(plan!.scheduledAtLocal, DateTime(2026, 11, 30, 7, 0));
    });

    test('uses same day when configured time is in the future', () {
      final plan = planner.buildPlan(
        now: DateTime(2026, 11, 29, 6, 30),
        time: '07:00',
        enabledCategories: const {'religious': true},
        content: const DailyNotificationContent(religious: 'ذكر'),
      );

      expect(plan, isNotNull);
      expect(plan!.scheduledAtLocal, DateTime(2026, 11, 29, 7, 0));
    });
  });

  group('DailyNotificationService', () {
    test(
      'uses deterministic ID and does not duplicate on repeated startup sync',
      () async {
        await AppPrefs.setDailyNotificationEnabled('historical', true);
        await AppPrefs.setDailyNotificationTime('07:00');

        final service = DailyNotificationService(
          plugin: FlutterLocalNotificationsPlugin(),
          timezoneReader: () async => 'Africa/Cairo',
          now: () => DateTime(2026, 11, 29, 6, 0),
          astronomyRepository: null,
        );

        final first = await service.sync();
        final second = await service.sync();

        expect(first.supported, isTrue);
        expect(first.scheduled, isTrue);
        expect(second.supported, isTrue);
        // second call is a no-op by signature: no duplicate schedule.
        expect(platform.scheduled, [DailyNotificationPlan.notificationId]);
        expect(
          platform.cancelled
              .where((id) => id == DailyNotificationPlan.notificationId)
              .length,
          1,
        );
      },
    );

    test('reschedules when time, categories, or timezone change', () async {
      await AppPrefs.setDailyNotificationEnabled('historical', true);
      await AppPrefs.setDailyNotificationEnabled('scientific', false);
      await AppPrefs.setDailyNotificationTime('07:00');

      var zone = 'Africa/Cairo';
      final service = DailyNotificationService(
        plugin: FlutterLocalNotificationsPlugin(),
        timezoneReader: () async => zone,
        now: () => DateTime(2026, 11, 29, 6, 0),
        astronomyRepository: null,
      );

      await service.sync();
      expect(platform.scheduled, [3000]);

      // time change
      await AppPrefs.setDailyNotificationTime('08:30');
      await service.sync();
      expect(platform.scheduled, [3000, 3000]);
      expect(platform.scheduledDates.last.hour, 8);
      expect(platform.scheduledDates.last.minute, 30);

      // category change
      await AppPrefs.setDailyNotificationEnabled('scientific', true);
      await service.sync();
      expect(platform.scheduled, [3000, 3000, 3000]);
      expect(platform.bodies.last, contains('علمي:'));

      // timezone change
      zone = 'Asia/Riyadh';
      await service.sync(force: true);
      expect(platform.scheduled, [3000, 3000, 3000, 3000]);
    });

    test(
      'cancels only the daily notification when all categories are disabled',
      () async {
        await AppPrefs.setDailyNotificationEnabled('historical', true);
        final service = DailyNotificationService(
          plugin: FlutterLocalNotificationsPlugin(),
          timezoneReader: () async => 'Africa/Cairo',
          now: () => DateTime(2026, 11, 29, 6, 0),
        );
        await service.sync();
        platform.cancelled.clear();
        platform.scheduled.clear();

        await AppPrefs.setDailyNotificationEnabled('historical', false);
        final result = await service.sync(force: true);

        expect(result.supported, isTrue);
        expect(result.scheduled, isFalse);
        expect(result.cancelled, isTrue);
        expect(platform.cancelled, [DailyNotificationPlan.notificationId]);
        expect(platform.cancelled, isNot(contains(-1))); // never cancelAll
        expect(platform.scheduled, isEmpty);
      },
    );

    test('does not touch prayer or astronomy notification IDs', () async {
      await AppPrefs.setDailyNotificationEnabled('historical', true);
      final service = DailyNotificationService(
        plugin: FlutterLocalNotificationsPlugin(),
        timezoneReader: () async => 'Africa/Cairo',
        now: () => DateTime(2026, 11, 29, 6, 0),
      );

      await service.sync();

      final allIds = <int>[...platform.cancelled, ...platform.scheduled];
      // Prayer IDs 1-5 must never be used.
      for (var i = 0; i < kActualPrayers.length; i++) {
        expect(allIds, isNot(contains(i + 1)));
      }
      // Astronomy IDs must never be used.
      for (var id = 2000; id <= 2099; id++) {
        expect(allIds, isNot(contains(id)));
      }
      // Download IDs must never be used.
      expect(allIds, isNot(contains(NotificationService.downloadProgressId)));
      expect(allIds, isNot(contains(NotificationService.downloadSummaryId)));
      expect(
        allIds,
        isNot(contains(NotificationService.mushafStoppedNotificationId)),
      );
      // Only the dedicated daily ID.
      expect(allIds.toSet(), {DailyNotificationPlan.notificationId});
    });

    test('reports unsupported platform honestly', () async {
      await AppPrefs.setDailyNotificationEnabled('historical', true);
      final service = DailyNotificationService(
        plugin: FlutterLocalNotificationsPlugin(),
        timezoneReader: () async => 'Africa/Cairo',
        now: () => DateTime(2026, 11, 29, 6, 0),
        supportsNotifications: () => false,
      );

      final result = await service.sync();

      expect(result.supported, isFalse);
      expect(result.scheduled, isFalse);
      expect(platform.scheduled, isEmpty);
      expect(platform.cancelled, isEmpty);
      expect(result.message, isNotNull);
    });
  });
}
