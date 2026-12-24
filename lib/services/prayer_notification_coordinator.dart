/// ينسّق إعادة جدولة إشعارات الصلاة عند تغيّر الإعدادات أو المنطقة الزمنية.
///
/// لا يُلغي هذا التنسيق أي إشعار آخر؛ كل الإلغاءات تتم داخل
/// `NotificationService.scheduleDay` على معرّفات الصلاة المحجوزة فقط.
library;

import 'dart:async';
import 'dart:convert';

import '../core/constants.dart';
import '../core/prefs.dart';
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

  String? _lastSignature;
  Timer? _timezoneTimer;

  /// يُعيد جدولة اليوم والغد بعد قراءة المنطقة الزمنية الحقيقية للجهاز.
  /// لا يطلب إذن الموقع؛ يعتمد آخر موقع محفوظ أو احتياطي القاهرة.
  Future<void> sync() async {
    await prayerService.loadSettings();
    final zone = await resolveDeviceTimezone(
      reader: timezoneReader,
      now: _now(),
    );
    await notifications.applyTimezone(zone);

    final location = await prayerService.locateDetailed(
      allowPermissionRequest: false,
    );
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
    _lastSignature = await _signature(zone: zone, moment: moment);
  }

  /// يُعاد الجدولة عند تغيّر المنطقة الزمنية أو اليوم المحلي أو إزاحة DST
  /// أو الموقع أو إعدادات المدرسة/التعديلات.
  Future<void> syncIfNeeded() async {
    final zone = await resolveDeviceTimezone(
      reader: timezoneReader,
      now: _now(),
    );
    final signature = await _signature(zone: zone, moment: _now());
    if (signature == _lastSignature) return;
    await sync();
  }

  /// توافق خلفي: الاسم القديم كان يفحص المنطقة الزمنية فقط.
  Future<void> syncIfTimezoneChanged() => syncIfNeeded();

  /// فحص خفيف كل دقيقة؛ لا يعتمد على إذن إضافي ولا يوقف الواجهة.
  void startMonitoring() {
    _timezoneTimer ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(syncIfNeeded()),
    );
  }

  void stopMonitoring() {
    _timezoneTimer?.cancel();
    _timezoneTimer = null;
  }

  Future<String> _signature({
    required String zone,
    required DateTime moment,
  }) async {
    final location = await prayerService.cachedLocation();
    final asrSchool = await AppPrefs.asrSchool();
    final offsets = await AppPrefs.prayerOffsets();
    final offsetKeys = offsets.keys.toList()..sort();
    final normalizedOffsets = {for (final key in offsetKeys) key: offsets[key]};
    final dayKey =
        '${moment.year}-${moment.month.toString().padLeft(2, '0')}-${moment.day.toString().padLeft(2, '0')}';
    final lat = location?.lat.toStringAsFixed(4) ?? 'fallback-lat';
    final lng = location?.lng.toStringAsFixed(4) ?? 'fallback-lng';
    final offsetMinutes = moment.timeZoneOffset.inMinutes;
    return '$zone|$dayKey|$offsetMinutes|$lat|$lng|$asrSchool|${jsonEncode(normalizedOffsets)}';
  }
}
