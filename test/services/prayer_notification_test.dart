import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:noor/core/constants.dart';
import 'package:noor/services/notification_service.dart';

/// منصة إشعارات وهمية تسجّل المعرّفات فقط، بلا قنوات أصلية.
class _RecordingPlatform extends FlutterLocalNotificationsPlatform {
  final List<int> cancelled = <int>[];
  final List<int> scheduled = <int>[];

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
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TargetPlatform? previousPlatform;
  late _RecordingPlatform platform;

  setUp(() async {
    previousPlatform = debugDefaultTargetPlatformOverride;
    // Runs as mobile platform; plugin is mocked via FlutterLocalNotificationsPlatform.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    platform = _RecordingPlatform();
    FlutterLocalNotificationsPlatform.instance = platform;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = previousPlatform;
    NotificationService.onPayload = null;
    NotificationService.onDownloadAction = null;
  });

  test(
    'scheduleDay cancels only prayer ids and preserves digest 3000',
    () async {
      final now = DateTime(2026, 11, 30, 12);
      final timings = <String, DateTime>{
        for (final key in kActualPrayers)
          key: now.add(Duration(hours: 1 + kActualPrayers.indexOf(key))),
      };

      final service = NotificationService(
        timezoneReader: () async => 'Africa/Cairo',
      );
      await service.scheduleDay(now: now, timings: timings);

      expect(platform.cancelled, isNot(contains(-1)));
      expect(platform.cancelled, <int>[1, 2, 3, 4, 5]);
      expect(platform.cancelled, isNot(contains(3000)));
      expect(
        platform.cancelled,
        isNot(contains(NotificationService.downloadProgressId)),
      );
      expect(
        platform.cancelled,
        isNot(contains(NotificationService.downloadSummaryId)),
      );
      expect(platform.scheduled, <int>[1, 2, 3, 4, 5]);
    },
  );

  test('shared response handler passes digest payload to navigation', () {
    String? received;
    NotificationService.onPayload = (payload) => received = payload;

    NotificationService.handleResponse(
      const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: 'daily_digest:2026-11-30',
      ),
    );

    expect(received, 'daily_digest:2026-11-30');
  });

  test('shared response handler preserves download actions', () {
    String? action;
    NotificationService.onDownloadAction = (value) => action = value;

    NotificationService.handleResponse(
      const NotificationResponse(
        notificationResponseType:
            NotificationResponseType.selectedNotificationAction,
        actionId: NotificationService.retryAction,
      ),
    );

    expect(action, NotificationService.retryAction);
  });
}
