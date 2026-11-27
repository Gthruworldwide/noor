/// يحوّل اهتمامات المستخدم المختارة صراحةً إلى مواد تعليمية موجودة فعلًا.
/// لا يُنشئ نصًا دينيًا ولا يضيف تفسيرًا شخصيًا أو حكمًا على التدين.
library;

import '../../astronomy/data/education_content.dart';
import '../../astronomy/models/education_models.dart';
import '../../identity/models/identity_models.dart';
import '../models/discovery_models.dart';

class DiscoveryLearningPlan {
  const DiscoveryLearningPlan({
    required this.scientificClaims,
    required this.topics,
    required this.historicalClaims,
    required this.islamicFocus,
  });

  final List<EducationClaim> scientificClaims;
  final List<EducationTopic> topics;
  final List<EducationClaim> historicalClaims;
  final List<String> islamicFocus;
}

class DiscoveryPersonalizer {
  const DiscoveryPersonalizer();

  static const Map<KnowledgeInterest, String> islamicPrompts = {
    KnowledgeInterest.quran:
        'راجع آخر موضع محفوظ في المصحف؛ لا تُنشأ آيات من الهوية.',
    KnowledgeInterest.tafsir:
        'اختر سورة من المصحف واقرأ التفسير من مصدر موثوق عند توفره.',
    KnowledgeInterest.hadith:
        'ابحث في الكتب التي نزّلتها فقط؛ لا تُعرض درجة مفقودة.',
    KnowledgeInterest.hadithNarrators:
        'راجع أسماء الرواة كما وردت صراحةً في بيانات المصدر فقط.',
    KnowledgeInterest.fiqh:
        'راجع مسألتك من مصدرك المختار؛ الهوية لا تُصدر حكمًا.',
    KnowledgeInterest.islamicHistory:
        'استخدم المراجع المحلية المتاحة؛ لا تُنسب أحداثًا من الهوية.',
    KnowledgeInterest.seerah: 'اقرأ من مصدر موثوق؛ لا تُختلق تفاصيل السيرة.',
    KnowledgeInterest.prayerAndWorship:
        'راجع مواقيت اليوم والصلاة القادمة من الحساب المحلي.',
  };

  static const Map<AstronomyInterest, Set<String>> interestTopics = {
    AstronomyInterest.dailySkyEvents: {'eclipses', 'meteors', 'daily-life'},
    AstronomyInterest.moonObservation: {'daily-life', 'calendar'},
    AstronomyInterest.planetaryObservation: {'dendera', 'sirius'},
    AstronomyInterest.meteorShowers: {'meteors'},
    AstronomyInterest.eclipses: {'eclipses', 'sundials'},
    AstronomyInterest.ancientEgyptianAstronomy: {'decans', 'sirius', 'dendera'},
    AstronomyInterest.historicalCalendars: {'calendar', 'sundials'},
    AstronomyInterest.spaceScience: {'daily-life', 'sirius'},
  };

  static const Map<DiscoveryEventCategory, Set<String>> eventTopics = {
    DiscoveryEventCategory.exceptional: {'eclipses'},
    DiscoveryEventCategory.important: {'eclipses', 'daily-life'},
    DiscoveryEventCategory.recurring: {'meteors', 'daily-life'},
    DiscoveryEventCategory.locallyVisible: {'sundials', 'daily-life'},
    DiscoveryEventCategory.historicalAstronomy: {
      'decans',
      'calendar',
      'dendera',
    },
  };

  List<EducationTopic> topicsFor({
    required NoorIdentity identity,
    DiscoveryEvent? event,
  }) {
    final ids = <String>{};
    for (final interest in identity.astronomyInterests) {
      ids.addAll(interestTopics[interest] ?? const <String>{});
    }
    if (event != null) {
      ids.addAll(eventTopics[event.category] ?? const <String>{});
      if (event.titleAr.contains('كسوف')) ids.add('eclipses');
      if (event.titleAr.contains('زخ')) ids.add('meteors');
    }
    // إن لم يختر المستخدم اهتمامات، نعرض مادة الحدث فقط لا كل المحتوى.
    if (identity.astronomyInterests.isEmpty && event == null) {
      return const <EducationTopic>[];
    }
    return EducationContent.topics()
        .where((topic) => ids.contains(topic.id))
        .toList(growable: false);
  }

  DiscoveryLearningPlan plan({
    required NoorIdentity identity,
    DiscoveryEvent? event,
  }) {
    final topics = topicsFor(identity: identity, event: event);
    final science = <EducationClaim>[];
    final historical = <EducationClaim>[];
    for (final topic in topics) {
      for (final claim in topic.claims) {
        if (claim.kind == EducationClaimKind.verifiedScience) {
          science.add(claim);
        } else if (claim.kind == EducationClaimKind.historicalInterpretation) {
          historical.add(claim);
        }
      }
    }
    final focus =
        identity.knowledgeInterests
            .map((interest) => islamicPrompts[interest])
            .whereType<String>()
            .toList()
          ..sort();
    return DiscoveryLearningPlan(
      scientificClaims: science,
      topics: topics,
      historicalClaims: historical,
      islamicFocus: focus,
    );
  }
}
