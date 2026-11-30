/// ينسّق إعادة جدولة إشعارات الصلاة عند تغيّر الإعدادات أو المنطقة الزمنية.
///
/// لا يُلغي هذا التنسيق أي إشعار آخر؛ كل الإلغاءات تتم داخل
/// `NotificationService.scheduleDay` على معرّفات الصلاة المحجوزة فقط.
library;

import 'dart:async';

import '../core/constants.dart';
import 'device_timezone.dart';
import 'notification_service.dart';
import 'prayer_service.dart';

class PrayerNotificationCoordinator {
  PrayerNotificationCoordinator({
    required this.notifications,
    required this.prayerService,
    this.timezoneReader,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final NotificationService notifications;
  final PrayerService prayerService;
  final DeviceTimezoneReader? timezoneReader;
  final DateTime Function() _now;

  String? _lastTimezone;
  Timer? _timezoneTimer;

  /// يُعيد جدولة اليوم والغد بعد قراءة المنطقة الزمنية الحقيقية للجهاز.
  Future<void> sync() async {
    final zone = await resolveDeviceTimezone(
      reader: timezoneReader,
      now: _now(),
    );
    await notifications.applyTimezone(zone);
    _lastTimezone = zone;

    final location =
        await prayerService.cachedOrLocate() ??
        (lat: AppConstants.cairoLatitude, lng: AppConstants.cairoLongitude);
    final moment = _now();
    final today = prayerService.timesFor(location.lat, location.lng, moment);
    final tomorrow = prayerService.timesFor(
      location.lat,
      location.lng,
      moment.add(const Duration(days: 1)),
    );

    final timings = <String, DateTime>{};
    final tomorrowTimings = <String, DateTime>{};
    for (final key in kActualPrayers) {
      final todayValue = prayerService.timeOf(today, key);
      if (todayValue != null) timings[key] = todayValue;
      final tomorrowValue = prayerService.timeOf(tomorrow, key);
      if (tomorrowValue != null) tomorrowTimings[key] = tomorrowValue;
    }

    await notifications.scheduleDay(
      now: moment,
      timings: timings,
      tomorrowTimings: tomorrowTimings,
    );
  }

  /// يُعاد الجدولة فقط إذا تغيّرت المنطقة الزمنية فعليًا.
  Future<void> syncIfTimezoneChanged() async {
    final zone = await resolveDeviceTimezone(
      reader: timezoneReader,
      now: _now(),
    );
    if (zone == _lastTimezone) return;
    await sync();
  }

  /// فحص خفيف كل دقيقة؛ لا يعتمد على إذن إضافي ولا يوقف الواجهة.
  void startMonitoring() {
    _timezoneTimer ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(syncIfTimezoneChanged()),
    );
  }

  void stopMonitoring() {
    _timezoneTimer?.cancel();
    _timezoneTimer = null;
  }
}
