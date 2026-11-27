/// يبني أحداث الاكتشاف من المصادر الموثّقة الموجودة فعلًا في المشروع.
/// لا يُنشئ حدثًا ولا يضيف ساعة لحدث ذكره مصدره بالتاريخ أو الليلة فقط.
library;

import '../../astronomy/data/astronomy_repository.dart';
import '../../astronomy/data/nasa_event_catalog.dart';
import '../../astronomy/models/sky_models.dart';
import '../models/discovery_models.dart';
import 'discovery_classifier.dart';
import 'discovery_time.dart';

const String _localAlgorithmUrl = 'https://pub.dev/packages/astronomia';

class DiscoveryEventSource {
  DiscoveryEventSource({
    this.classifier = const DiscoveryClassifier(),
    this.time,
  });

  final DiscoveryClassifier classifier;
  final DiscoveryTime? time;

  Future<List<DiscoveryEvent>> fromRepository({
    required AstronomyRepository repository,
    required DateTime now,
    required String timeZoneName,
    int days = 30,
  }) async {
    final converter = time ?? DiscoveryTime(timeZoneName);
    final skyEvents = await repository.upcomingEvents(now: now, days: days);
    final result = <DiscoveryEvent>[];
    for (final event in skyEvents) {
      if (!event.hasVerifiedSource) continue;
      final converted = fromSkyEvent(
        event,
        time: converter,
        calculatedAtUtc: DateTime.now().toUtc(),
      );
      if (converted.hasVerifiedSource) result.add(converted);
    }
    return result;
  }

  DiscoveryEvent fromSkyEvent(
    SkyEvent event, {
    required DiscoveryTime time,
    required DateTime calculatedAtUtc,
  }) {
    final local = event.timePrecision == SkyEventTimePrecision.exactLocal
        ? event.startsAtLocal
        : DateTime(
            event.startsAtLocal.year,
            event.startsAtLocal.month,
            event.startsAtLocal.day,
          );
    final verifiedAtUtc = event.sourceKind == SkyEventSourceKind.nasaCatalog
        ? DateTime.tryParse(NasaEventCatalog.reviewedOn)?.toUtc() ??
              calculatedAtUtc
        : calculatedAtUtc;
    final sourceUrl =
        event.sourceUrl.isEmpty &&
            event.sourceKind == SkyEventSourceKind.localCalculation
        ? _localAlgorithmUrl
        : event.sourceUrl;
    return DiscoveryEvent(
      id: event.id,
      titleAr: event.nameAr,
      descriptionAr:
          event.noteAr ?? 'وصف المصدر: ${event.geographicVisibilityAr}',
      utcTimestamp: time.utcFromLocal(local, event.timePrecision),
      localTimestamp: local,
      category: classifier.categoryFor(event),
      timePrecision: event.timePrecision,
      visibilityRegionAr: event.geographicVisibilityAr,
      visibilityConditionsAr: event.visibilityConditionsAr,
      sourceName: event.sourceName,
      sourceUrl: sourceUrl,
      verifiedAtUtc: verifiedAtUtc,
      scientificConfidence:
          event.sourceKind == SkyEventSourceKind.localCalculation
          ? DiscoveryConfidence.moderate
          : DiscoveryConfidence.high,
    );
  }
}
