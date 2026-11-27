/// تخطيط إشعارات الاكتشاف. القنوات مستقلة، والفترات الهادئة تُحترم صراحةً.
/// لا يُرسل أي شيء إلى الخادم، ولا يُضاف وقت لحدث ذكره المصدر بالتاريخ فقط.
library;

import '../../astronomy/models/sky_models.dart';
import '../../identity/models/identity_models.dart';
import '../services/daily_discovery_engine.dart';
import '../services/discovery_personalizer.dart';

class PlannedReminder {
  const PlannedReminder({
    required this.channel,
    required this.titleAr,
    required this.bodyAr,
    required this.scheduledLocal,
    this.eventId,
  });

  final String channel;
  final String titleAr;
  final String bodyAr;
  final DateTime scheduledLocal;
  final String? eventId;
}

class DiscoveryNotificationPlanner {
  const DiscoveryNotificationPlanner();

  List<PlannedReminder> plan({
    required NoorIdentity identity,
    required DiscoveryFeed feed,
    required DateTime now,
  }) {
    final settings = identity.notification;
    final reminders = <PlannedReminder>[];

    if (settings.prayer) {
      final next = feed.prayer?.nextPrayerAtLocal;
      if (next != null) {
        reminders.add(
          PlannedReminder(
            channel: 'prayer',
            titleAr: feed.prayer?.nextPrayerAr ?? 'مواقيت الصلاة',
            bodyAr:
                'حان وقت الصلاة القادمة. ${feed.prayer?.locationLabelAr ?? ''}',
            scheduledLocal: _avoidQuiet(next, settings),
          ),
        );
      }
    }

    if (settings.quran) {
      reminders.add(
        PlannedReminder(
          channel: 'quran',
          titleAr: 'تذكير بالقرآن',
          bodyAr:
              DiscoveryPersonalizer.islamicPrompts[KnowledgeInterest.quran]!,
          scheduledLocal: _nextAtHour(
            now,
            settings.quranReminderHour,
            settings,
          ),
        ),
      );
    }

    if (settings.hadith) {
      reminders.add(
        PlannedReminder(
          channel: 'hadith',
          titleAr: 'تذكير بالحديث والتعلم',
          bodyAr:
              DiscoveryPersonalizer.islamicPrompts[KnowledgeInterest.hadith]!,
          scheduledLocal: _nextAtHour(
            now,
            settings.hadithReminderHour,
            settings,
          ),
        ),
      );
    }

    if (settings.religious) {
      reminders.add(
        PlannedReminder(
          channel: 'religious',
          titleAr: 'تذكير الاكتشاف الديني',
          bodyAr: 'راجع موادك الدينية المختارة من مصادرها المحلية.',
          scheduledLocal: _nextAtHour(
            now,
            settings.religiousReminderHour,
            settings,
          ),
        ),
      );
    }

    if (settings.historical) {
      reminders.add(
        PlannedReminder(
          channel: 'historical',
          titleAr: 'تذكير الاكتشاف التاريخي',
          bodyAr: 'اقرأ مادة تاريخية موثّقة من قسم الاكتشاف التاريخي.',
          scheduledLocal: _nextAtHour(
            now,
            settings.historicalReminderHour,
            settings,
          ),
        ),
      );
    }

    if (settings.scientific) {
      reminders.add(
        PlannedReminder(
          channel: 'scientific',
          titleAr: 'تذكير الاكتشاف العلمي',
          bodyAr: 'اقرأ مادة علمية موثّقة من قسم الاكتشاف العلمي.',
          scheduledLocal: _nextAtHour(
            now,
            settings.scientificReminderHour,
            settings,
          ),
        ),
      );
    }

    if (settings.astronomy) {
      for (final view in feed.events) {
        if (view.locallyVisible) continue;
        final reminder = _eventReminder(
          view,
          channel: 'astronomy',
          settings: settings,
          now: now,
        );
        if (reminder != null) reminders.add(reminder);
      }
    }

    if (settings.observation) {
      for (final view in feed.locallyVisibleEvents) {
        final reminder = _eventReminder(
          view,
          channel: 'observation',
          settings: settings,
          now: now,
        );
        if (reminder != null) reminders.add(reminder);
      }
    }

    reminders.sort((a, b) => a.scheduledLocal.compareTo(b.scheduledLocal));
    return reminders;
  }

  PlannedReminder? _eventReminder(
    DiscoveryEventView view, {
    required String channel,
    required NotificationSettings settings,
    required DateTime now,
  }) {
    final event = view.event;
    final exact = event.timePrecision == SkyEventTimePrecision.exactLocal;
    final base = exact
        ? event.localTimestamp
        : DateTime(
            event.localTimestamp.year,
            event.localTimestamp.month,
            event.localTimestamp.day,
            8,
          );
    if (!base.isAfter(now)) return null;
    return PlannedReminder(
      channel: channel,
      titleAr:
          '${event.titleAr} — ${view.locallyVisible ? 'رصد محتمل' : 'فلك'}',
      bodyAr: <String>[
        event.titleAr,
        event.timeLabelAr,
        if (!exact) 'هذا تذكير في بداية اليوم، لا وقت معلن للحدث.',
        'شروط الرصد: ${event.visibilityConditionsAr}',
        'الرؤية الجغرافية: ${event.visibilityRegionAr}',
        'المصدر: ${event.sourceName} — ${event.sourceUrl}',
      ].join('\n'),
      scheduledLocal: _avoidQuiet(base, settings),
      eventId: event.id,
    );
  }

  DateTime _nextAtHour(DateTime now, int hour, NotificationSettings settings) {
    var candidate = DateTime(now.year, now.month, now.day, hour);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return _avoidQuiet(candidate, settings);
  }

  DateTime _avoidQuiet(DateTime desired, NotificationSettings settings) {
    if (!settings.isQuiet(desired)) return desired;
    final end = settings.quietEndHour;
    if (settings.quietStartHour < settings.quietEndHour) {
      return DateTime(desired.year, desired.month, desired.day, end);
    }
    if (desired.hour >= settings.quietStartHour) {
      return DateTime(desired.year, desired.month, desired.day + 1, end);
    }
    return DateTime(desired.year, desired.month, desired.day, end);
  }
}
