import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/astronomy/services/astronomy_notification_planner.dart';

SkyEvent _event({
  required String id,
  required SkyEventCategory category,
  required DateTime at,
  required SkyEventTimePrecision precision,
}) => SkyEvent(
  id: id,
  category: category,
  nameAr: 'حدث $id',
  startsAtLocal: at,
  timePrecision: precision,
  visibilityConditionsAr: 'سماء صافية',
  geographicVisibilityAr: 'مرئي من نصف الكرة الشمالي',
  sourceKind: SkyEventSourceKind.nasaCatalog,
  sourceName: 'NASA SkyCal',
  sourceUrl: 'https://science.nasa.gov/skycal/',
);

void main() {
  const planner = AstronomyNotificationPlanner();
  final now = DateTime(2026, 6, 1, 10);

  group('تخطيط إشعارات الفلك', () {
    test('يحترم الفئات المفعّلة ولا يُجدول ما أُغلق', () {
      final notices = planner.plan(
        now: now,
        enabledCategories: const {'meteor': true},
        events: [
          _event(
            id: 'z',
            category: SkyEventCategory.meteorShower,
            at: DateTime(2026, 6, 3, 22),
            precision: SkyEventTimePrecision.sourceNight,
          ),
          _event(
            id: 'm',
            category: SkyEventCategory.moonPhase,
            at: DateTime(2026, 6, 2, 14),
            precision: SkyEventTimePrecision.exactLocal,
          ),
        ],
      );
      expect(notices, hasLength(1));
      expect(notices.first.eventId, 'z');
      expect(notices.first.notificationId, 2000);
    });

    test('لا يخترع ساعة لحدث ذكر المصدر تاريخه أو ليلته', () {
      final night = planner
          .plan(
            now: now,
            enabledCategories: const {'meteor': true},
            events: [
              _event(
                id: 'n',
                category: SkyEventCategory.meteorShower,
                at: DateTime(2026, 6, 4),
                precision: SkyEventTimePrecision.sourceNight,
              ),
            ],
          )
          .single;
      expect(night.remindAtLocal, DateTime(2026, 6, 4, 8));
      expect(night.bodyAr, contains('المصدر ذكر ليلةً دون ساعة'));
      expect(night.bodyAr, contains('شروط الرصد: سماء صافية'));
      expect(night.bodyAr, contains('الرؤية الجغرافية:'));
      expect(night.bodyAr, contains('المصدر: NASA SkyCal'));

      final dateOnly = planner
          .plan(
            now: now,
            enabledCategories: const {'eclipse': true},
            events: [
              _event(
                id: 'e',
                category: SkyEventCategory.eclipse,
                at: DateTime(2026, 6, 5),
                precision: SkyEventTimePrecision.sourceDateOnly,
              ),
            ],
          )
          .single;
      expect(dateOnly.bodyAr, contains('المصدر ذكر تاريخًا دون ساعة'));
    });

    test('يحتفظ بالوقت المحلي المذكور بدقة عند توفره', () {
      final notice = planner
          .plan(
            now: now,
            enabledCategories: const {'conjunction': true},
            events: [
              _event(
                id: 'c',
                category: SkyEventCategory.conjunction,
                at: DateTime(2026, 6, 6, 21, 30),
                precision: SkyEventTimePrecision.exactLocal,
              ),
            ],
          )
          .single;
      expect(notice.remindAtLocal, DateTime(2026, 6, 6, 21, 30));
      expect(notice.bodyAr, contains('21:30 (توقيت محلي)'));
    });

    test('معرّف «ذكّرني» داخل النطاق المحجوز للتذكير الفردي', () {
      const localPlanner = AstronomyNotificationPlanner();
      final id = localPlanner.adHocIdFor('solar-annular-2027-02-06');
      expect(id, inInclusiveRange(2060, 2099));
      expect(id, localPlanner.adHocIdFor('solar-annular-2027-02-06'));
      expect(
        localPlanner
            .noticeFor(
              event: _event(
                id: 'ad-hoc',
                category: SkyEventCategory.season,
                at: DateTime(2027, 3, 20, 15),
                precision: SkyEventTimePrecision.exactLocal,
              ),
              now: DateTime(2026, 11, 28),
              notificationId: id,
            )!
            .notificationId,
        id,
      );
    });

    test('يتجاهل الأحداث الماضية وخارج النافذة', () {
      final notices = planner.plan(
        now: now,
        enabledCategories: const {'visible': true, 'meteor': true},
        events: [
          _event(
            id: 'past',
            category: SkyEventCategory.moonPhase,
            at: DateTime(2026, 5, 30, 12),
            precision: SkyEventTimePrecision.exactLocal,
          ),
          _event(
            id: 'far',
            category: SkyEventCategory.meteorShower,
            at: DateTime(2026, 8, 1),
            precision: SkyEventTimePrecision.sourceNight,
          ),
        ],
        days: 30,
      );
      expect(notices, isEmpty);
    });
  });
}
