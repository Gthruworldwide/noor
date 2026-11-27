import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/discovery/models/discovery_models.dart';
import 'package:noor/discovery/models/discovery_sections.dart';
import 'package:noor/discovery/services/daily_discovery_engine.dart';
import 'package:noor/discovery/services/discovery_notification_planner.dart';
import 'package:noor/discovery/services/discovery_section_service.dart';
import 'package:noor/identity/models/identity_models.dart';

DiscoveryEvent _event({
  required String id,
  required DiscoveryEventCategory category,
}) => DiscoveryEvent(
  id: id,
  titleAr: 'حدث فلكي موثّق',
  descriptionAr: 'وصف علمي من المصدر',
  utcTimestamp: DateTime.utc(2027, 8, 2),
  localTimestamp: DateTime(2027, 8, 2),
  category: category,
  timePrecision: SkyEventTimePrecision.sourceDateOnly,
  visibilityRegionAr: 'مرئي في مصر وشمال أفريقيا',
  visibilityConditionsAr: 'سماء صافية',
  sourceName: 'NASA Science',
  sourceUrl: 'https://science.nasa.gov/eclipses/',
  verifiedAtUtc: DateTime.utc(2026, 11, 27),
  scientificConfidence: DiscoveryConfidence.high,
);

void main() {
  group('الأقسام الأربعة المستقلة', () {
    test('لكل قسم معرّف وقناة إشعار مستقلة', () {
      expect(DiscoverySection.values.length, 4);
      final channels = DiscoverySection.values
          .map((section) => section.notificationChannel)
          .toSet();
      expect(channels.length, 4);
      const settings = NotificationSettings(
        religious: true,
        historical: true,
        scientific: true,
      );
      expect(settings.isEnabled('religious'), isTrue);
      expect(settings.isEnabled('historical'), isTrue);
      expect(settings.isEnabled('scientific'), isTrue);
    });

    test('الفلاتر لا تخفي الحدث الاستثنائي العالمي', () async {
      final feed = const DailyDiscoveryEngine().build(
        identity: const NoorIdentity(
          astronomyInterests: {AstronomyInterest.meteorShowers},
        ),
        events: [
          _event(
            id: 'exceptional',
            category: DiscoveryEventCategory.exceptional,
          ),
          _event(id: 'important', category: DiscoveryEventCategory.important),
        ],
        now: DateTime(2027, 8, 2, 9),
        timeZoneName: 'Africa/Cairo',
      );
      final sections = await const DiscoverySectionService().build(
        identity: const NoorIdentity(),
        feed: feed,
      );
      final astronomy = sections.firstWhere(
        (section) => section.section == DiscoverySection.astronomy,
      );
      final filtered = astronomy.filtered(DiscoveryFilter.selected);
      expect(
        filtered.items.map((item) => item.event?.id),
        contains('exceptional'),
      );
      expect(
        filtered.items.map((item) => item.event?.id),
        isNot(contains('important')),
      );
    });

    test(
      'القسم التاريخي يعرض التفسير التاريخي فقط، والعلمي يعرض المؤكد فقط',
      () async {
        final feed = const DailyDiscoveryEngine().build(
          identity: const NoorIdentity(
            astronomyInterests: {AstronomyInterest.ancientEgyptianAstronomy},
          ),
          events: const [],
          now: DateTime(2027, 8, 2, 9),
          timeZoneName: 'Africa/Cairo',
        );
        final sections = await const DiscoverySectionService().build(
          identity: const NoorIdentity(
            astronomyInterests: {AstronomyInterest.ancientEgyptianAstronomy},
          ),
          feed: feed,
        );
        final historical = sections.firstWhere(
          (section) => section.section == DiscoverySection.historical,
        );
        final scientific = sections.firstWhere(
          (section) => section.section == DiscoverySection.scientific,
        );
        expect(historical.items, isNotEmpty);
        expect(scientific.items, isNotEmpty);
        expect(
          historical.items.map((item) => item.titleAr).join(' | '),
          isNot(contains('الصفات الشخصية')),
        );
        for (final item in scientific.items) {
          expect(item.sourceAr, contains('https://'));
        }
      },
    );

    test(
      'القسم الديني لا يخترع آية أو حديثًا عند غياب البيانات المحلية',
      () async {
        final feed = const DailyDiscoveryEngine().build(
          identity: const NoorIdentity(
            knowledgeInterests: {
              KnowledgeInterest.quran,
              KnowledgeInterest.hadith,
            },
          ),
          events: const [],
          now: DateTime(2027, 8, 2, 9),
          timeZoneName: 'Africa/Cairo',
        );
        final sections = await const DiscoverySectionService().build(
          identity: const NoorIdentity(
            knowledgeInterests: {
              KnowledgeInterest.quran,
              KnowledgeInterest.hadith,
            },
          ),
          feed: feed,
        );
        final religious = sections.firstWhere(
          (section) => section.section == DiscoverySection.religious,
        );
        expect(
          religious.items.map((item) => item.bodyAr).join(' | '),
          allOf(
            contains('لم يُخزَّن المصحف محليًا بعد'),
            contains('لم تُحمّل أي طبعة حديث عربية بعد'),
          ),
        );
      },
    );

    test('لا تظهر درجات أو تنبؤات شخصية في أي قسم', () async {
      final feed = const DailyDiscoveryEngine().build(
        identity: const NoorIdentity(
          astronomyInterests: {AstronomyInterest.spaceScience},
          knowledgeInterests: {KnowledgeInterest.quran},
        ),
        events: [
          _event(
            id: 'exceptional',
            category: DiscoveryEventCategory.exceptional,
          ),
        ],
        now: DateTime(2027, 8, 2, 9),
        timeZoneName: 'Africa/Cairo',
      );
      final sections = await const DiscoverySectionService().build(
        identity: const NoorIdentity(),
        feed: feed,
      );
      final text = sections
          .expand((section) => section.items)
          .map(
            (item) => '${item.titleAr} ${item.bodyAr} ${item.detailAr ?? ''}',
          )
          .join(' | ');
      for (final forbidden in [
        'درجة تدين',
        'ترتيبك',
        'برجك',
        'حظك',
        'مصيرك',
        'شخصيتك',
      ]) {
        expect(text, isNot(contains(forbidden)));
      }
    });
  });

  group('إشعارات الأقسام', () {
    test('كل قسم يُخطط تنبيهه المستقل مع احترام وقت الراحة', () {
      final feed = const DailyDiscoveryEngine().build(
        identity: const NoorIdentity(),
        events: const [],
        now: DateTime(2027, 8, 2, 9),
        timeZoneName: 'Africa/Cairo',
      );
      final identity = NoorIdentity(
        notification: const NotificationSettings(
          religious: true,
          historical: true,
          scientific: true,
          quietHoursEnabled: true,
          quietStartHour: 9,
          quietEndHour: 17,
        ),
      );
      final reminders = const DiscoveryNotificationPlanner().plan(
        identity: identity,
        feed: feed,
        now: DateTime(2027, 8, 2, 8),
      );
      final channels = reminders.map((reminder) => reminder.channel).toSet();
      expect(channels, containsAll(['religious', 'historical', 'scientific']));
      for (final reminder in reminders) {
        expect(identity.notification.isQuiet(reminder.scheduledLocal), isFalse);
      }
    });
  });
}
