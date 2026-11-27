/// تصنيف الأحداث وفق قواعد ثابتة معلنة. التصنيف وصف تنظيمي للمحتوى، وليس
/// حكمًا على أهمية دينية أو شخصية، ولا ادّعاء رؤية لم يذكره المصدر.
library;

import '../../astronomy/models/sky_models.dart';
import '../../identity/models/identity_models.dart';
import '../models/discovery_models.dart';

class DiscoveryClassifier {
  const DiscoveryClassifier();

  DiscoveryEventCategory categoryFor(SkyEvent event) {
    if (event.category == SkyEventCategory.eclipse) {
      final name = event.nameAr;
      if (name.contains('كلي') || name.contains('حلقي')) {
        return DiscoveryEventCategory.exceptional;
      }
      return DiscoveryEventCategory.important;
    }
    if (event.category == SkyEventCategory.moonPhase ||
        event.category == SkyEventCategory.meteorShower) {
      return DiscoveryEventCategory.recurring;
    }
    if (event.category == SkyEventCategory.conjunction) {
      return DiscoveryEventCategory.important;
    }
    return DiscoveryEventCategory.important;
  }

  /// لا نقول «مرئي من موقعك» إلا إذا ورد اسم المنطقة صراحةً في وصف المصدر.
  bool isLocallyVisible(DiscoveryEvent event, ObservationRegion region) {
    if (region == ObservationRegion.unspecified) return false;
    final text = event.visibilityRegionAr.toLowerCase();
    final terms = _regionTerms[region] ?? const <String>[];
    return terms.any(text.contains);
  }

  static const Map<ObservationRegion, List<String>> _regionTerms = {
    ObservationRegion.egypt: ['مصر'],
    ObservationRegion.northAfrica: ['شمال أفريقيا'],
    ObservationRegion.gulf: ['الخليج', 'السعودية', 'اليمن'],
    ObservationRegion.levant: ['الشام'],
    ObservationRegion.europe: ['أوروبا', 'إسبانيا'],
    ObservationRegion.northAmerica: [
      'أمريكا الشمالية',
      'كندا',
      'الولايات المتحدة',
      'ماين',
    ],
    ObservationRegion.southAmerica: [
      'أمريكا الجنوبية',
      'تشيلي',
      'الأرجنتين',
      'أوروغواي',
      'البرازيل',
    ],
    ObservationRegion.asia: ['آسيا', 'الشرق الأوسط'],
    ObservationRegion.oceania: ['أوقيانوسيا', 'أستراليا', 'نيوزيلندا'],
    ObservationRegion.unspecified: [],
  };

  bool matchesInterests(DiscoveryEvent event, NoorIdentity identity) {
    if (identity.astronomyInterests.isEmpty) return false;
    return identity.astronomyInterests.any(
      (interest) =>
          _interestCategories[interest]?.contains(event.category) ?? false,
    );
  }

  static const Map<AstronomyInterest, Set<DiscoveryEventCategory>>
  _interestCategories = {
    AstronomyInterest.dailySkyEvents: {
      DiscoveryEventCategory.exceptional,
      DiscoveryEventCategory.important,
      DiscoveryEventCategory.recurring,
      DiscoveryEventCategory.locallyVisible,
    },
    AstronomyInterest.moonObservation: {
      DiscoveryEventCategory.recurring,
      DiscoveryEventCategory.important,
      DiscoveryEventCategory.locallyVisible,
    },
    AstronomyInterest.planetaryObservation: {
      DiscoveryEventCategory.important,
      DiscoveryEventCategory.locallyVisible,
    },
    AstronomyInterest.meteorShowers: {
      DiscoveryEventCategory.recurring,
      DiscoveryEventCategory.locallyVisible,
    },
    AstronomyInterest.eclipses: {
      DiscoveryEventCategory.exceptional,
      DiscoveryEventCategory.important,
      DiscoveryEventCategory.locallyVisible,
    },
    AstronomyInterest.ancientEgyptianAstronomy: {
      DiscoveryEventCategory.historicalAstronomy,
    },
    AstronomyInterest.historicalCalendars: {
      DiscoveryEventCategory.historicalAstronomy,
    },
    AstronomyInterest.spaceScience: {
      DiscoveryEventCategory.exceptional,
      DiscoveryEventCategory.important,
    },
  };
}
