import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:noor/core/constants.dart';
import 'package:noor/core/prefs.dart';
import 'package:noor/services/notification_service.dart';
import 'package:noor/services/prayer_notification_coordinator.dart';
import 'package:noor/services/prayer_service.dart';

class _RecordingPlatform extends FlutterLocalNotificationsPlatform {
  final List<int> cancelled = <int>[];
  final List<Map<String, Object?>> scheduled = <Map<String, Object?>>[];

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
    scheduled.add({'id': id, 'payload': payload, 'when': scheduledDate});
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

  group('PrayerService', () {
    test(
      'Egyptian method + Asr school + offsets are applied consistently',
      () async {
        final service = PrayerService();
        await AppPrefs.setAsrSchool('shafi');
        await AppPrefs.setPrayerOffsets({});
        await service.loadSettings();

        final date = DateTime(2026, 1, 15);
        final base = service.timesFor(30.0444, 31.2357, date);

        await AppPrefs.setPrayerOffsets({'asr': 10, 'fajr': -2});
        await service.loadSettings();
        final adjusted = service.timesFor(30.0444, 31.2357, date);

        expect(adjusted.asr.difference(base.asr).inMinutes, 10);
        expect(adjusted.fajr.difference(base.fajr).inMinutes, -2);

        await AppPrefs.setAsrSchool('hanafi');
        await AppPrefs.setPrayerOffsets({});
        await service.loadSettings();
        final hanafi = service.timesFor(30.0444, 31.2357, date);

        // Hanafi Asr is later than Shafi/standard.
        expect(hanafi.asr.isAfter(base.asr), isTrue);
      },
    );
  });

  group('PrayerNotificationCoordinator', () {
    test(
      'location change in same timezone recalculates and reschedules',
      () async {
        await AppPrefs.saveLocation(30.0444, 31.2357); // Cairo
        await AppPrefs.setAsrSchool('shafi');

        final service = PrayerService();
        await service.loadSettings();
        final notifications = NotificationService(
          timezoneReader: () async => 'Africa/Cairo',
        );
        final coordinator = PrayerNotificationCoordinator(
          notifications: notifications,
          prayerService: service,
          timezoneReader: () async => 'Africa/Cairo',
          now: () => DateTime(2026, 6, 1, 8, 0),
        );

        await coordinator.sync();
        expect(platform.scheduled, hasLength(kActualPrayers.length));
        final cairoDhuhr =
            (platform.scheduled.firstWhere(
                      (e) => e['payload'] == 'dhuhr',
                    )['when']
                    as tz.TZDateTime)
                .toLocal();

        // Move to Aswan, same timezone.
        await AppPrefs.saveLocation(24.0889, 32.8998);
        await coordinator.syncIfNeeded();

        expect(platform.scheduled.length, kActualPrayers.length * 2);
        final aswanDhuhr =
            (platform.scheduled.lastWhere(
                      (e) => e['payload'] == 'dhuhr',
                    )['when']
                    as tz.TZDateTime)
                .toLocal();

        expect(aswanDhuhr.isAtSameMomentAs(cairoDhuhr), isFalse);
        // Cairo and Aswan differ in solar time.
        expect(
          aswanDhuhr.difference(cairoDhuhr).inMinutes.abs(),
          greaterThan(5),
        );
      },
    );

    test(
      'Asr school and minute offsets update scheduled prayer times',
      () async {
        await AppPrefs.saveLocation(30.0444, 31.2357);
        await AppPrefs.setAsrSchool('shafi');
        await AppPrefs.setPrayerOffsets({});

        final service = PrayerService();
        final notifications = NotificationService(
          timezoneReader: () async => 'Africa/Cairo',
        );
        final coordinator = PrayerNotificationCoordinator(
          notifications: notifications,
          prayerService: service,
          timezoneReader: () async => 'Africa/Cairo',
          now: () => DateTime(2026, 1, 15, 8, 0),
        );

        await coordinator.sync();
        final shafiAsr =
            (platform.scheduled.firstWhere((e) => e['payload'] == 'asr')['when']
                    as tz.TZDateTime)
                .toLocal();

        await AppPrefs.setAsrSchool('hanafi');
        await coordinator.syncIfNeeded();
        final hanafiAsr =
            (platform.scheduled.lastWhere((e) => e['payload'] == 'asr')['when']
                    as tz.TZDateTime)
                .toLocal();
        expect(hanafiAsr.isAfter(shafiAsr), isTrue);

        await AppPrefs.setPrayerOffsets({'asr': 15});
        await coordinator.syncIfNeeded();
        final offsetAsr =
            (platform.scheduled.lastWhere((e) => e['payload'] == 'asr')['when']
                    as tz.TZDateTime)
                .toLocal();
        expect(offsetAsr.difference(hanafiAsr).inMinutes, 15);
      },
    );

    test('day rollover and DST-offset boundary trigger reschedule', () async {
      await AppPrefs.saveLocation(30.0444, 31.2357);
      await AppPrefs.setAsrSchool('shafi');
      final service = PrayerService();
      final notifications = NotificationService(
        timezoneReader: () async => 'Africa/Cairo',
      );
      var now = DateTime(2026, 1, 15, 8, 0);
      final coordinator = PrayerNotificationCoordinator(
        notifications: notifications,
        prayerService: service,
        timezoneReader: () async => 'Africa/Cairo',
        now: () => now,
      );

      await coordinator.sync();
      final firstCount = platform.scheduled.length;
      expect(firstCount, kActualPrayers.length);

      // same day/timezone/offset: no-op
      await coordinator.syncIfNeeded();
      expect(platform.scheduled.length, firstCount);

      // next day (calendar rollover): must reschedule.
      now = DateTime(2026, 1, 16, 8, 0);
      await coordinator.syncIfNeeded();
      expect(platform.scheduled.length, firstCount * 2);

      // Simulated DST transition: same timezone string, but local offset changes.
      // We model this with two UTC moments around US DST start; coordinator
      // signature includes both day key and timeZoneOffset minutes.
      await AppPrefs.saveLocation(40.7128, -74.0060);
      final dstNotifications = NotificationService(
        timezoneReader: () async => 'America/New_York',
      );
      final dstPlatform = _RecordingPlatform();
      FlutterLocalNotificationsPlatform.instance = dstPlatform;
      var dstNow = DateTime(2026, 3, 8, 6, 30); // before US DST jump
      final dstCoordinator = PrayerNotificationCoordinator(
        notifications: dstNotifications,
        prayerService: service,
        timezoneReader: () async => 'America/New_York',
        now: () => dstNow,
      );
      await dstCoordinator.sync();
      expect(dstPlatform.scheduled.length, kActualPrayers.length);

      // Move past DST boundary (offset changes on local systems observing DST;
      // day boundary also changes in this window). Reschedule must happen.
      dstNow = DateTime(2026, 3, 9, 6, 30);
      await dstCoordinator.syncIfNeeded();
      expect(dstPlatform.scheduled.length, kActualPrayers.length * 2);
    });

    test('repeated syncs are idempotent for prayer notification IDs (no duplicates)', () async {
      await AppPrefs.saveLocation(30.0444, 31.2357);
      final service = PrayerService();
      final notifications = NotificationService(
        timezoneReader: () async => 'Africa/Cairo',
      );
      final coordinator = PrayerNotificationCoordinator(
        notifications: notifications,
        prayerService: service,
        timezoneReader: () async => 'Africa/Cairo',
        now: () => DateTime(2026, 1, 15, 8, 0),
      );

      await coordinator.sync();
      await coordinator.sync();
      await coordinator.sync();

      // Each sync cancels 5 then schedules 5.
      expect(platform.cancelled.where((id) => id != -1).length, 15);
      expect(platform.scheduled.length, 15);
      expect(platform.scheduled.map((e) => e['id']).toSet(), {1, 2, 3, 4, 5});
      expect(platform.cancelled.where((id) => id == -1), isEmpty);
    });
  });

  group('Cairo fallback and permission restraint', () {
    test('locateDetailed returns Cairo fallback without prompting when no cached location', () async {
      final service = PrayerService();
      final result = await service.locateDetailed(
        allowPermissionRequest: false,
      );

      expect(result.fallback, isTrue);
      expect(result.lat, closeTo(AppConstants.fallbackLatitude, 0.0001));
      expect(result.lng, closeTo(AppConstants.fallbackLongitude, 0.0001));
    });

    test('locateDetailed uses cached location and is not fallback', () async {
      await AppPrefs.saveLocation(24.0889, 32.8998);
      final service = PrayerService();
      final result = await service.locateDetailed(
        allowPermissionRequest: false,
      );

      expect(result.fallback, isFalse);
      expect(result.lat, closeTo(24.0889, 0.0001));
      expect(result.lng, closeTo(32.8998, 0.0001));
    });

    test(
      'coordinator sync does not require location permission prompt path',
      () async {
        // No cached location: should still schedule using fallback, no permission request.
        await AppPrefs.setAsrSchool('shafi');
        final service = PrayerService();
        final notifications = NotificationService(
          timezoneReader: () async => 'Africa/Cairo',
        );
        final coordinator = PrayerNotificationCoordinator(
          notifications: notifications,
          prayerService: service,
          timezoneReader: () async => 'Africa/Cairo',
          now: () => DateTime(2026, 1, 15, 8, 0),
        );

        await coordinator.sync();

        // Scheduled using fallback coordinates (Cairo) deterministically.
        expect(platform.scheduled, hasLength(kActualPrayers.length));
        expect(platform.scheduled.map((e) => e['id']).toSet(), {1, 2, 3, 4, 5});
      },
    );
  });
}

