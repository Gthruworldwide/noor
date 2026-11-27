/// موقع الرصد للميزة الفلكية. لا يُطلب إذن جديد هنا: نستخدم آخر موقع حفظته
/// شاشة المواقيت، أو القاهرة كتقريب مُعلَن بوضوح عند غيابه.
library;

import '../../core/prefs.dart';

class AstronomyLocation {
  final double latitude;
  final double longitude;
  final String labelAr;
  final bool isDefault;

  const AstronomyLocation({
    required this.latitude,
    required this.longitude,
    required this.labelAr,
    this.isDefault = false,
  });

  static const AstronomyLocation cairo = AstronomyLocation(
    latitude: 30.0444,
    longitude: 31.2357,
    labelAr: 'القاهرة (موقع افتراضي)',
    isDefault: true,
  );
}

class AstronomyLocationResolver {
  const AstronomyLocationResolver();

  Future<AstronomyLocation> resolve() async {
    final saved = await AppPrefs.lastLocation();
    if (saved == null) return AstronomyLocation.cairo;
    return AstronomyLocation(
      latitude: saved.lat,
      longitude: saved.lng,
      labelAr: 'موقعك المحفوظ',
    );
  }
}
