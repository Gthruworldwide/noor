import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../core/constants.dart';
import '../core/failures.dart';
import '../core/prefs.dart';

bool get _supportsDeviceLocation =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// حساب المواقيت محليًا بالكامل عبر adhan_dart بطريقة الهيئة المصرية.
/// تعيد الحزمة الأوقات بصيغة UTC، لذا نحولها إلى وقت الجهاز قبل العرض.
class PrayerService {
  PrayerService();

  Madhab _madhab = Madhab.shafi;
  Map<String, int> _savedOffsets = const {};

  /// تُستدعى مرة عند تشغيل التطبيق، وبعد تغيير الإعدادات.
  Future<void> loadSettings() async {
    final school = await AppPrefs.asrSchool();
    _madhab = school == 'hanafi' ? Madhab.hanafi : Madhab.shafi;

    final raw = await AppPrefs.prayerOffsets();
    _savedOffsets = {
      for (final entry in raw.entries)
        if (prayerKeyToEnum(entry.key) != null && entry.value.abs() <= 60)
          entry.key: entry.value,
    };
  }

  Prayer? prayerKeyToEnum(String key) {
    switch (key) {
      case 'fajr':
        return Prayer.fajr;
      case 'sunrise':
        return Prayer.sunrise;
      case 'dhuhr':
        return Prayer.dhuhr;
      case 'asr':
        return Prayer.asr;
      case 'maghrib':
        return Prayer.maghrib;
      case 'isha':
        return Prayer.isha;
      default:
        return null;
    }
  }

  CalculationParameters parametersFor({
    Madhab? madhab,
    Map<String, int>? offsets,
    required Coordinates coordinates,
  }) {
    final params = CalculationMethodParameters.egyptian()
      ..madhab = madhab ?? _madhab
      ..highLatitudeRule = HighLatitudeRule.recommended(coordinates);

    final allOffsets = <String, int>{..._savedOffsets, ...?offsets};
    for (final entry in allOffsets.entries) {
      final prayer = prayerKeyToEnum(entry.key);
      if (prayer != null) params.adjustments[prayer] = entry.value;
    }
    return params;
  }

  PrayerTimes timesFor(
    double lat,
    double lng,
    DateTime date, {
    Madhab? madhab,
    Map<String, int>? offsets,
  }) {
    final coordinates = Coordinates(lat, lng);
    return PrayerTimes(
      coordinates: coordinates,
      date: date,
      calculationParameters: parametersFor(
        coordinates: coordinates,
        madhab: madhab,
        offsets: offsets,
      ),
      precision: false,
    );
  }

  PrayerTimes today(double lat, double lng) =>
      timesFor(lat, lng, DateTime.now());

  PrayerTimes tomorrow(double lat, double lng) =>
      timesFor(lat, lng, DateTime.now().add(const Duration(days: 1)));

  DateTime? timeOf(PrayerTimes times, String key) {
    final value = switch (key) {
      'fajr' => times.fajr,
      'sunrise' => times.sunrise,
      'dhuhr' => times.dhuhr,
      'asr' => times.asr,
      'maghrib' => times.maghrib,
      'isha' => times.isha,
      _ => null,
    };
    return value?.toLocal();
  }

  /// نبحث في اليوم والغد حتى لا يتجمّد العدّاد بعد العشاء.
  /// [now] قابل للحقن للاختبار؛ الافتراضي وقت الجهاز الحالي.
  ({String key, DateTime time})? nextPrayer(
    PrayerTimes today,
    PrayerTimes tomorrow, {
    DateTime? now,
  }) {
    now ??= DateTime.now();
    ({String key, DateTime time})? best;
    for (final day in [today, tomorrow]) {
      for (final key in kActualPrayers) {
        final time = timeOf(day, key);
        if (time != null &&
            time.isAfter(now) &&
            (best == null || time.isBefore(best.time))) {
          best = (key: key, time: time);
        }
      }
    }
    return best;
  }

  /// الموقع من الجهاز، مع تخزين آخر إحداثيات للعمل بدون إنترنت.
  /// يطلب الإذن فقط عند [requestPermission] صراحةً لتجنب الإزعاج المتكرر.
  Future<({double lat, double lng})> locate({
    bool requestPermission = true,
  }) async {
    if (!_supportsDeviceLocation) {
      throw const PermissionFailure(
        what: 'خدمات الموقع غير متاحة على هذا الجهاز',
      );
    }
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        throw const PermissionFailure(what: 'خدمات الموقع');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const PermissionFailure(what: 'الموقع');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          // بدون حد زمني قد يبقى الطلب معلّقًا داخل مبنى بلا GPS.
          timeLimit: Duration(seconds: 15),
        ),
      );
      final loc = (lat: pos.latitude, lng: pos.longitude);
      await AppPrefs.saveLocation(loc.lat, loc.lng);
      return loc;
    } on MissingPluginException {
      throw const PermissionFailure(what: 'خدمات الموقع');
    }
  }

  Future<({double lat, double lng})?> cachedLocation() =>
      AppPrefs.lastLocation();

  Future<({double lat, double lng})?> cachedOrLocate() async {
    final detailed = await locateDetailed();
    return (lat: detailed.lat, lng: detailed.lng);
  }

  /// مثل [cachedOrLocate] لكنها توضّح هل استُخدم موقع القاهرة/6 أكتوبر الاحتياطي.
  ///
  /// لا تطلب إذن الموقع تلقائيًا إلا عند [allowPermissionRequest] لتجنب تكرار
  /// الطلب عند كل إعادة بناء/انتقال. يستخدم المنسق والمزامنة المسار غير الطلبي.
  Future<({double lat, double lng, bool fallback})> locateDetailed({
    bool allowPermissionRequest = false,
  }) async {
    final cached = await AppPrefs.lastLocation();
    if (cached != null) {
      return (lat: cached.lat, lng: cached.lng, fallback: false);
    }
    if (!allowPermissionRequest) {
      return (
        lat: AppConstants.fallbackLatitude,
        lng: AppConstants.fallbackLongitude,
        fallback: true,
      );
    }
    try {
      final loc = await locate(requestPermission: true);
      return (lat: loc.lat, lng: loc.lng, fallback: false);
    } on MissingPluginException {
      return (
        lat: AppConstants.fallbackLatitude,
        lng: AppConstants.fallbackLongitude,
        fallback: true,
      );
    } catch (_) {
      // أفضل تقدير افتراضي لمصر (القاهرة/6 أكتوبر) حتى يتوفر GPS.
      return (
        lat: AppConstants.fallbackLatitude,
        lng: AppConstants.fallbackLongitude,
        fallback: true,
      );
    }
  }

  /// زاوية القبلة من الشمال الحقيقي (0..360) من مكتبة adhan_dart.
  static double qiblaBearing(double lat, double lng) =>
      Qibla.qibla(Coordinates(lat, lng));
}
