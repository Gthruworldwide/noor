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
  /// الإشعارات الجماعية تستخدم 2000–2059، والتذكير الفردي «ذكّرني» يستخدم
  /// 2060–2099. بهذا لا يُلغي تذكير فردي تنبيهات الفلك الأخرى عند جدولتها،
  /// ولا تمسّ أي معرّفات خارج نطاق الفلك (الأذان 1..n، الاكتشاف 3000–3099).
  static const int syncFirstId = 2000;
  static const int syncLastId = 2059;
  static const int adHocFirstId = 2060;
  static const int adHocLastId = 2099;

  const AstronomyNotificationPlanner({
    this.firstId = syncFirstId,
    this.lastId = syncLastId,
  });

  final int firstId;
  final int lastId;

  /// معرّف ثابت مشتق من معرّف الحدث، داخل النطاق المحجوز للتذكير الفردي.
  int adHocIdFor(String eventId) {
    final span = adHocLastId - adHocFirstId + 1;
    return adHocFirstId + (eventId.hashCode.abs() % span);
  }

  /// تذكير حدث واحد، بنفس قواعد الدقة والوقت المستخدمة في الجدولة الجماعية.
  /// يعيد null إذا كان الحدث قد مضى أو خارج نافذة [days].
  AstroNotice? noticeFor({
    required SkyEvent event,
    required DateTime now,
    required int notificationId,
    int days = 36500,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final end = today.add(Duration(days: days));
    final start = DateTime(
      event.startsAtLocal.year,
      event.startsAtLocal.month,
      event.startsAtLocal.day,
    );
    if (start.isBefore(today) || !start.isBefore(end)) return null;

    final when = event.startsAtLocal;
    late final DateTime remindAt;
    late final String timeLine;
    switch (event.timePrecision) {
      case SkyEventTimePrecision.exactLocal:
        remindAt = when;
        timeLine = 'التوقيت المحلي: ${formatAstroDateTimeAr(when)}';
      case SkyEventTimePrecision.sourceNight:
        remindAt = DateTime(when.year, when.month, when.day, 8);
        timeLine =
            'الليلة: ${formatAstroDateAr(when)} — '
            'المصدر ذكر ليلةً دون ساعة؛ هذا تذكير في بداية اليوم لا وقت الحدث.';
      case SkyEventTimePrecision.sourceDateOnly:
        remindAt = DateTime(when.year, when.month, when.day, 8);
        timeLine =
            'التاريخ: ${formatAstroDateAr(when)} — '
            'المصدر ذكر تاريخًا دون ساعة؛ هذا تذكير في بداية اليوم لا وقت الحدث.';
    }

    if (!remindAt.isAfter(now)) return null;

    final body = <String>[
      event.nameAr,
      timeLine,
      'شروط الرصد: ${event.visibilityConditionsAr}',
      'الرؤية الجغرافية: ${event.geographicVisibilityAr}',
      'المصدر: ${event.sourceName}',
      if (event.noteAr != null) 'ملاحظة: ${event.noteAr}',
    ].join('\n');

    return AstroNotice(
      notificationId: notificationId,
      eventId: event.id,
      titleAr: '${event.nameAr} — فلك',
      bodyAr: body,
      remindAtLocal: remindAt,
    );
  }

  /// الإشعارات الجماعية للفئات المفعّلة، محدودة بمعرّفات [firstId..lastId].
  List<AstroNotice> plan({
    required List<SkyEvent> events,
    required Map<String, bool> enabledCategories,
    required DateTime now,
    int days = 30,
  }) {
    final candidates = events.where((event) {
      return enabledCategories[astroCategoryKey(event.category)] == true;
    }).toList()..sort((a, b) => a.startsAtLocal.compareTo(b.startsAtLocal));

    final notices = <AstroNotice>[];
    for (final event in candidates) {
      if (notices.length >= lastId - firstId + 1) break;
      final notice = noticeFor(
        event: event,
        now: now,
        notificationId: firstId + notices.length,
        days: days,
      );
      if (notice != null) notices.add(notice);
    }
    return notices;
  }
}
