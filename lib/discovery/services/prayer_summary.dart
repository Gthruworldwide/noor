/// ملخص مواقيت اليوم المُضاف إلى التغذية اليومية. الحساب محلي بالكامل،
/// ولا تُرسل الإحداثيات أو الهوية إلى أي خادم.
library;

import '../../core/constants.dart';
import '../../core/prefs.dart';
import '../../services/prayer_service.dart';

class PrayerSummary {
  const PrayerSummary({
    required this.locationLabelAr,
    required this.nextPrayerAr,
    required this.nextPrayerAtLocal,
    required this.timesAr,
  });

  final String locationLabelAr;
  final String nextPrayerAr;
  final DateTime? nextPrayerAtLocal;
  final List<String> timesAr;
}

class PrayerSummaryProvider {
  const PrayerSummaryProvider({required this.prayerService});

  final PrayerService prayerService;

  Future<PrayerSummary> load({DateTime? now}) async {
    final moment = now ?? DateTime.now();
    final date = DateTime(moment.year, moment.month, moment.day);
    final cached = await AppPrefs.lastLocation();
    final lat = cached?.lat ?? AppConstants.cairoLatitude;
    final lng = cached?.lng ?? AppConstants.cairoLongitude;
    final locationLabel = cached == null
        ? 'القاهرة (تقريب معلن; لم يُحفظ موقع)'
        : 'الموقع المحفوظ على الجهاز';
    final today = prayerService.timesFor(lat, lng, date);
    final tomorrow = prayerService.timesFor(
      lat,
      lng,
      date.add(const Duration(days: 1)),
    );
    final next = prayerService.nextPrayer(today, tomorrow, now: moment);
    final times = <String>[
      for (final key in kActualPrayers)
        '${kPrayerNamesAr[key]}: ${_format(prayerService.timeOf(today, key))}',
    ];
    return PrayerSummary(
      locationLabelAr: locationLabel,
      nextPrayerAr: next == null
          ? 'لا توجد صلاة قادمة محسوبة'
          : 'الصلاة القادمة: ${kPrayerNamesAr[next.key] ?? next.key}',
      nextPrayerAtLocal: next?.time,
      timesAr: times,
    );
  }

  static String _format(DateTime? time) {
    if (time == null) return 'غير متاح';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(time.hour)}:${two(time.minute)}';
  }
}
