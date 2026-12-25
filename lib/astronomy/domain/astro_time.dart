/// تحويلات زمنية فلكية صريحة، عبر الواجهة المحلية الموحّدة فقط.
///
/// لا يستورد هذا الملف حزمة `astronomia` مباشرةً؛ كل حساب يمر عبر
/// `SkyEngine` في `lib/features/astronomy/engine/sky_engine.dart`.
/// المدخلات والمخرجات إما UTC أو محلية بشكل معلن، حتى لا نخلط بين التوقيت
/// الصيفي والتوقيت العالمي.
library;

import '../../features/astronomy/engine/sky_engine.dart';

class AstroTime {
  AstroTime._();

  static const double _secondsPerDay = 86400.0;

  /// من التاريخ الفلكي (JD، توقيت عالمي) إلى UTC.
  static DateTime utcFromJd(double jd) => SkyEngine.utcFromJulianDay(jd);

  /// من UTC إلى التاريخ الفلكي (JD، توقيت عالمي).
  static double jdFromUtc(DateTime time) => SkyEngine.julianDay(time);

  /// من التاريخ الديناميكي (JDE) إلى UTC بطرح ΔT عند اللحظة المرجعية.
  /// ΔT غير قابل للتنبؤ بدقة بعد 2010؛ لذلك تُعرض النتائج كتقريب فلكي.
  static DateTime utcFromJde(double jde, {required DateTime nearUtc}) =>
      utcFromJd(jde - deltaTSeconds(nearUtc) / _secondsPerDay);

  /// JD عند منتصف الليل المحلي الذي يبدأ [localDate]، محولًا إلى UTC.
  static double jdAt0hUtcForLocalDate(DateTime localDate) =>
      SkyEngine.julianDayAt0hForLocalDate(localDate);

  /// JD عند منتصف الليل المحلي لليوم التالي. يحافظ على أيام 23/25 ساعة
  /// عند الانتقال من/إلى التوقيت الصيفي بدل افتراض أن كل يوم يساوي 24 ساعة.
  static double jdAtNext0hUtcForLocalDate(DateTime localDate) {
    final nextLocalMidnight = DateTime(
      localDate.year,
      localDate.month,
      localDate.day + 1,
    );
    return SkyEngine.julianDay(nextLocalMidnight.toUtc());
  }

  /// السنة العشرية المستخدمة في خوارزميات أطوار القمر (Meeus، الفصل 49).
  /// تبدأ من 1 يناير، بخلاف صيغة منتصف الشهر المستخدمة داخل المحرك.
  static double decimalYear(DateTime time) =>
      SkyEngine.fractionalYearSinceStartUtc(time);

  /// ΔT = TT − UT بالثواني، بصيغ Espenak–Meeus الموثّقة حسب العصر.
  static double deltaTSeconds(DateTime time) => SkyEngine.deltaTSeconds(time);
}
