/// أنواع إشعارات الفلك. تُقرأ من الإعدادات المحلية، وكلها اختيارية.
library;

import '../models/sky_models.dart';

const List<({String key, String labelAr})> kAstroNotificationCategories = [
  (key: 'visible', labelAr: 'الأحداث المرئية وأطوار القمر'),
  (key: 'meteor', labelAr: 'ذروات زخات الشهب'),
  (key: 'eclipse', labelAr: 'الكسوف'),
  (key: 'conjunction', labelAr: 'التقاربات'),
  (key: 'opportunity', labelAr: 'فرص الرصد'),
];

String astroCategoryKey(SkyEventCategory category) => switch (category) {
  SkyEventCategory.moonPhase => 'visible',
  SkyEventCategory.meteorShower => 'meteor',
  SkyEventCategory.eclipse => 'eclipse',
  SkyEventCategory.conjunction => 'conjunction',
  SkyEventCategory.observation => 'opportunity',
  // الأحداث المحسوبة تُعامل كتنبيهات داخل فئة فرص الرصد؛ لا تُضاف فئة سادسة
  // إلى إعدادات التنبيهات، ولا تُجدول خارج النطاق المحجوز للفلك.
  SkyEventCategory.season => 'opportunity',
  SkyEventCategory.planetPhenomenon => 'opportunity',
  SkyEventCategory.riseSet => 'opportunity',
};
