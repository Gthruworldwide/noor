import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/discovery/models/discovery_models.dart';
import 'package:noor/discovery/services/daily_discovery_engine.dart';
import 'package:noor/discovery/services/discovery_notification_planner.dart';
import 'package:noor/discovery/services/discovery_personalizer.dart';
import 'package:noor/identity/models/identity_models.dart';

DiscoveryEvent _event({
  required SkyEventTimePrecision precision,
  required DateTime local,
}) => DiscoveryEvent(
  id: 'event-${precision.name}',
  titleAr: 'كسوف شمسي حلقي',
  descriptionAr: 'وصف من المصدر',
  utcTimestamp: local.toUtc(),
  localTimestamp: local,
  category: DiscoveryEventCategory.exceptional,
  timePrecision: precision,
  visibilityRegionAr: 'مرئي في أجزاء من أفريقيا ومصر',
  visibilityConditionsAr: 'اتبع تعليمات السلامة',
  sourceName: 'NASA Science',
  sourceUrl: 'https://science.nasa.gov/eclipses/',
  verifiedAtUtc: DateTime.utc(2026, 11, 27),
  scientificConfidence: DiscoveryConfidence.high,
);

DiscoveryFeed _feed({
  DiscoveryEventView? primary,
  List<DiscoveryEventView> events = const [],
  List<DiscoveryEventView> localEvents = const [],
}) => DiscoveryFeed(
  generatedAtLocal: DateTime(2026, 6, 1, 10),
  timeZoneName: 'Africa/Cairo',
  prayer: null,
  primary: primary,
  events: events,
  exceptionalEvents: const [],
  locallyVisibleEvents: localEvents,
  learning: const DiscoveryLearningPlan(
    scientificClaims: [],
    topics: [],
    historicalClaims: [],
    islamicFocus: [],
  ),
);

void main() {
  const planner = DiscoveryNotificationPlanner();

  test('وقت الراحة ينقل التذكير إلى نهايته حتى لو عبر منتصف الليل', () {
    final identity = NoorIdentity(
      notification: const NotificationSettings(
        quran: true,
        quranReminderHour: 23,
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 7,
      ),
    );
    final reminders = planner.plan(
      identity: identity,
      feed: _feed(),
      now: DateTime(2026, 6, 1, 21),
    );
    expect(reminders, hasLength(1));
    expect(reminders.single.channel, 'quran');
    expect(reminders.single.scheduledLocal, DateTime(2026, 6, 2, 7));
  });

  test('لا يخترع ساعة لحدث ذكره المصدر تاريخًا فقط', () {
    final event = _event(
      precision: SkyEventTimePrecision.sourceDateOnly,
      local: DateTime(2026, 6, 2),
    );
    final feed = _feed(
      primary: DiscoveryEventView(
        event: event,
        locallyVisible: false,
        matchesInterests: false,
      ),
      events: [
        DiscoveryEventView(
          event: event,
          locallyVisible: false,
          matchesInterests: false,
        ),
      ],
    );
    final reminders = planner.plan(
      identity: const NoorIdentity(
        notification: NotificationSettings(astronomy: true),
      ),
      feed: feed,
      now: DateTime(2026, 6, 1, 10),
    );
    expect(reminders, hasLength(1));
    expect(reminders.single.channel, 'astronomy');
    expect(reminders.single.scheduledLocal, DateTime(2026, 6, 2, 8));
    expect(reminders.single.bodyAr, contains('لا وقت معلن للحدث'));
    expect(reminders.single.bodyAr, contains('https://science.nasa.gov/'));
    expect(reminders.single.bodyAr, contains('شروط الرصد'));
    expect(reminders.single.bodyAr, contains('الرؤية الجغرافية'));
  });

  test('فرص الرصد المحلية قناة مستقلة عن إشعارات الفلك العامة', () {
    final event = _event(
      precision: SkyEventTimePrecision.exactLocal,
      local: DateTime(2026, 6, 3, 21, 15),
    );
    final view = DiscoveryEventView(
      event: event,
      locallyVisible: true,
      matchesInterests: true,
    );
    final reminders = planner.plan(
      identity: const NoorIdentity(
        notification: NotificationSettings(observation: true),
      ),
      feed: _feed(localEvents: [view]),
      now: DateTime(2026, 6, 1, 10),
    );
    expect(reminders, hasLength(1));
    expect(reminders.single.channel, 'observation');
    expect(reminders.single.scheduledLocal, DateTime(2026, 6, 3, 21, 15));
  });
}
