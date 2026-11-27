/// نقطة الدخول الوحيدة للواجهة: تحميل الهوية ثم الأحداث والصلاة وبناء التغذية.
/// لا يوجد أي اتصال بالخادم من هذه الطبقة.
library;

import '../../astronomy/data/astronomy_repository.dart';
import '../../identity/models/identity_models.dart';
import '../../identity/repositories/identity_repository.dart';
import '../services/daily_discovery_engine.dart';
import 'discovery_event_source.dart';
import 'prayer_summary.dart';

class DailyDiscoveryService {
  const DailyDiscoveryService({
    required this.repository,
    required this.identityRepository,
    required this.eventSource,
    required this.engine,
    required this.prayerProvider,
  });

  final AstronomyRepository repository;
  final IdentityRepository identityRepository;
  final DiscoveryEventSource eventSource;
  final DailyDiscoveryEngine engine;
  final PrayerSummaryProvider prayerProvider;

  Future<DiscoveryFeed> load({
    DateTime? now,
    String? timeZoneName,
    int days = 30,
  }) async {
    final moment = now ?? DateTime.now();
    final zone = timeZoneName ?? moment.timeZoneName;
    final identity = await identityRepository.load();
    final events = await eventSource.fromRepository(
      repository: repository,
      now: moment,
      timeZoneName: zone,
      days: days,
    );
    final prayer = await prayerProvider.load(now: moment);
    return engine.build(
      identity: identity,
      events: events,
      now: moment,
      timeZoneName: zone,
      prayer: prayer,
    );
  }

  Future<DiscoveryFeed> forIdentity({
    required NoorIdentity identity,
    DateTime? now,
    String? timeZoneName,
    int days = 30,
  }) async {
    final moment = now ?? DateTime.now();
    final zone = timeZoneName ?? moment.timeZoneName;
    final events = await eventSource.fromRepository(
      repository: repository,
      now: moment,
      timeZoneName: zone,
      days: days,
    );
    final prayer = await prayerProvider.load(now: moment);
    return engine.build(
      identity: identity,
      events: events,
      now: moment,
      timeZoneName: zone,
      prayer: prayer,
    );
  }
}
