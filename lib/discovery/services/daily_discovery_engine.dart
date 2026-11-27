/// محرك التغذية اليومية: يجمع المواقيت والهوية والأحداث الموثّقة والمادة
/// التعليمية دون توليد نص ديني أو تنبؤ شخصي. الأحداث الاستثنائية العالمية
/// تظل ظاهرة حتى لو لم يختر المستخدم اهتمامًا فلكيًا.
library;

import '../../identity/models/identity_models.dart';
import '../models/discovery_models.dart';
import 'discovery_classifier.dart';
import 'discovery_personalizer.dart';
import 'prayer_summary.dart';

class DiscoveryEventView {
  const DiscoveryEventView({
    required this.event,
    required this.locallyVisible,
    required this.matchesInterests,
  });

  final DiscoveryEvent event;
  final bool locallyVisible;
  final bool matchesInterests;
}

class DiscoveryFeed {
  const DiscoveryFeed({
    required this.generatedAtLocal,
    required this.timeZoneName,
    required this.prayer,
    required this.primary,
    required this.events,
    required this.exceptionalEvents,
    required this.locallyVisibleEvents,
    required this.learning,
  });

  final DateTime generatedAtLocal;
  final String timeZoneName;
  final PrayerSummary? prayer;
  final DiscoveryEventView? primary;
  final List<DiscoveryEventView> events;
  final List<DiscoveryEventView> exceptionalEvents;
  final List<DiscoveryEventView> locallyVisibleEvents;
  final DiscoveryLearningPlan learning;

  String get sourceNote =>
      'الأحداث من مصادر موثّقة فقط؛ إن ذكر المصدر تاريخًا أو ليلةً بلا ساعة، يُعرض ذلك كما هو. '
      'وصف الرؤية المحلية مبني على ذكر المنطقة صراحةً في المصدر، لا على تخمين.';
}

class DailyDiscoveryEngine {
  const DailyDiscoveryEngine({
    this.classifier = const DiscoveryClassifier(),
    this.personalizer = const DiscoveryPersonalizer(),
  });

  final DiscoveryClassifier classifier;
  final DiscoveryPersonalizer personalizer;

  DiscoveryFeed build({
    required NoorIdentity identity,
    required List<DiscoveryEvent> events,
    required DateTime now,
    required String timeZoneName,
    PrayerSummary? prayer,
  }) {
    final views =
        events
            .where((event) => event.hasVerifiedSource)
            .map(
              (event) => DiscoveryEventView(
                event: event,
                locallyVisible: classifier.isLocallyVisible(
                  event,
                  identity.observationRegion,
                ),
                matchesInterests: classifier.matchesInterests(event, identity),
              ),
            )
            .toList()
          ..sort((a, b) => _rank(a, now).compareTo(_rank(b, now)));

    final exceptional = views
        .where(
          (view) => view.event.category == DiscoveryEventCategory.exceptional,
        )
        .toList(growable: false);
    final local = views
        .where((view) => view.locallyVisible)
        .toList(growable: false);
    final primary = views.isEmpty ? null : views.first;
    final learning = personalizer.plan(
      identity: identity,
      event: primary?.event,
    );
    return DiscoveryFeed(
      generatedAtLocal: now,
      timeZoneName: timeZoneName,
      prayer: prayer,
      primary: primary,
      events: views,
      exceptionalEvents: exceptional,
      locallyVisibleEvents: local,
      learning: learning,
    );
  }

  int _rank(DiscoveryEventView view, DateTime now) {
    final category = view.event.category;
    final sameDay = _sameDay(view.event.localTimestamp, now);
    if (category == DiscoveryEventCategory.exceptional && view.locallyVisible) {
      return 0;
    }
    if (category == DiscoveryEventCategory.exceptional) return 1;
    if (sameDay && view.locallyVisible) return 2;
    if (sameDay) return 3;
    if (view.locallyVisible) return 4;
    if (category == DiscoveryEventCategory.important) return 5;
    if (category == DiscoveryEventCategory.recurring) return 6;
    return 7;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
