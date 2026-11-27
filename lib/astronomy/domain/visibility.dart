/// تقييم شروط الرصد بشكل محافظ. النتيجة «فرصة رصد محتملة» وليست وعدًا
/// بالرؤية بالعين؛ الغيوم والإضاءة المحلية وحدة بصر الراصد كلها مؤثرة.
library;

enum ObservationQuality {
  belowHorizon,
  daylight,
  twilightPossible,
  darkSkyPossible,
}

class VisibilityAssessor {
  VisibilityAssessor._();

  /// [altitudeDeg] الارتفاع الهندسي للجرم، [sunAltitudeDeg] ارتفاع الشمس.
  static ObservationQuality assess({
    required double altitudeDeg,
    required double sunAltitudeDeg,
  }) {
    if (altitudeDeg <= 0) return ObservationQuality.belowHorizon;
    if (sunAltitudeDeg > -6) return ObservationQuality.daylight;
    if (sunAltitudeDeg > -12 || altitudeDeg < 10) {
      return ObservationQuality.twilightPossible;
    }
    return ObservationQuality.darkSkyPossible;
  }

  static String labelAr(ObservationQuality quality) => switch (quality) {
    ObservationQuality.belowHorizon => 'تحت الأفق',
    ObservationQuality.daylight => 'السماء مضيئة',
    ObservationQuality.twilightPossible => 'فرصة رصد محتملة في الشفق',
    ObservationQuality.darkSkyPossible => 'فرصة رصد محتملة في سماء مظلمة',
  };

  /// نص موحّد يمنع واجهة المستخدم من اختراع شروط رصد غير موثّقة.
  static const String conditionsNoteAr =
      'التقييم فلكي تقريبي؛ الرؤية الفعلية تعتمد على الغيوم والإضاءة المحلية وحدة البصر.';
}
