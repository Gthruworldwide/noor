/// تحويل زمني صريح بين التوقيت المحلي وUTC. لا يُخترع وقت لحدث ذكره المصدر
/// بالتاريخ أو الليلة؛ نستخدم منتصف الليل كمرجع فرز فقط ولا نعرضه كساعة.
library;

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../astronomy/models/sky_models.dart';

class DiscoveryTime {
  DiscoveryTime(this.zoneName) {
    tzdata.initializeTimeZones();
  }

  final String zoneName;

  tz.Location get location {
    try {
      return tz.getLocation(zoneName);
    } on Object {
      return tz.local;
    }
  }

  /// يحوّل وقتًا محليًا إلى UTC. [precision] يمنع استخدام الساعة حين لم
  /// يذكرها المصدر؛ يبقى التاريخ كما هو دون ادّعاء لحظة محددة.
  DateTime utcFromLocal(DateTime local, SkyEventTimePrecision precision) {
    final exact = precision == SkyEventTimePrecision.exactLocal;
    final anchor = tz.TZDateTime(
      location,
      local.year,
      local.month,
      local.day,
      exact ? local.hour : 0,
      exact ? local.minute : 0,
    );
    return anchor.toUtc();
  }

  DateTime localFromUtc(DateTime utc) =>
      tz.TZDateTime.from(utc.toUtc(), location);

  String get localZoneLabel {
    final name = location.name;
    return name.isEmpty ? 'توقيت الجهاز' : name;
  }
}
