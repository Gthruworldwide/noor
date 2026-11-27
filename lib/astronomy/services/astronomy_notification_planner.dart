/// تخطيط إشعارات الفلك من الأحداث الموثّقة فقط. لا يُخترع وقت لحدث ذكر المصدر
/// تاريخه أو ليلته فقط؛ يُحوَّل التنبيه إلى تذكير في بداية اليوم مع بيان ذلك.
library;

import '../models/sky_models.dart';
import 'astronomy_notification_types.dart';

class AstroNotice {
  final int notificationId;
  final String eventId;
  final String titleAr;
  final String bodyAr;
  final DateTime remindAtLocal;

  const AstroNotice({
    required this.notificationId,
    required this.eventId,
    required this.titleAr,
    required this.bodyAr,
    required this.remindAtLocal,
  });
}

String _two(int value) => value.toString().padLeft(2, '0');

String formatAstroDateAr(DateTime local) =>
    '${local.year}/${_two(local.month)}/${_two(local.day)}';

String formatAstroDateTimeAr(DateTime local) =>
    '${formatAstroDateAr(local)} — ${_two(local.hour)}:${_two(local.minute)} (توقيت محلي)';

class AstronomyNotificationPlanner {
  const AstronomyNotificationPlanner({this.firstId = 2000, this.lastId = 2099});

  final int firstId;
  final int lastId;

  List<AstroNotice> plan({
    required List<SkyEvent> events,
    required Map<String, bool> enabledCategories,
    required DateTime now,
    int days = 30,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final end = today.add(Duration(days: days));
    final candidates = events.where((event) {
      final start = DateTime(
        event.startsAtLocal.year,
        event.startsAtLocal.month,
        event.startsAtLocal.day,
      );
      return !start.isBefore(today) && start.isBefore(end);
    }).toList()..sort((a, b) => a.startsAtLocal.compareTo(b.startsAtLocal));

    final notices = <AstroNotice>[];
    for (final event in candidates) {
      if (enabledCategories[astroCategoryKey(event.category)] != true) continue;

      final when = event.startsAtLocal;
      late final DateTime remindAt;
      late final String timeLine;
      switch (event.timePrecision) {
        case SkyEventTimePrecision.exactLocal:
          remindAt = when;
          timeLine = 'التوقيت المحلي: ${formatAstroDateTimeAr(when)}';
          break;
        case SkyEventTimePrecision.sourceNight:
          remindAt = DateTime(when.year, when.month, when.day, 8);
          timeLine =
              'الليلة: ${formatAstroDateAr(when)} — '
              'المصدر ذكر ليلةً دون ساعة؛ هذا تذكير في بداية اليوم لا وقت الحدث.';
          break;
        case SkyEventTimePrecision.sourceDateOnly:
          remindAt = DateTime(when.year, when.month, when.day, 8);
          timeLine =
              'التاريخ: ${formatAstroDateAr(when)} — '
              'المصدر ذكر تاريخًا دون ساعة؛ هذا تذكير في بداية اليوم لا وقت الحدث.';
          break;
      }

      if (!remindAt.isAfter(now)) continue;
      if (notices.length > lastId - firstId) break;

      final body = <String>[
        event.nameAr,
        timeLine,
        'شروط الرصد: ${event.visibilityConditionsAr}',
        'الرؤية الجغرافية: ${event.geographicVisibilityAr}',
        'المصدر: ${event.sourceName}',
        if (event.noteAr != null) 'ملاحظة: ${event.noteAr}',
      ].join('\n');

      notices.add(
        AstroNotice(
          notificationId: firstId + notices.length,
          eventId: event.id,
          titleAr: '${event.nameAr} — فلك',
          bodyAr: body,
          remindAtLocal: remindAt,
        ),
      );
    }
    return notices;
  }
}
