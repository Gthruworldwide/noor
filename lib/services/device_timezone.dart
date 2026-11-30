/// قراءة آمنة للمنطقة الزمنية الحقيقية للجهاز بصيغة IANA.
///
/// الحزمة الأصلية `flutter_timezone` هي المصدر المفضل. إن تعذّر استدعاؤها
/// (بيئة اختبار، منصة غير مدعومة، أو خطأ قناة) نستخدم اسم المنطقة المحلية
/// ثم القاهرة ثم UTC، دون السماح بفشل الإشعارات في تعطيل باقي التطبيق.
library;

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// دالة حقن قابلة للاختبار تُعيد معرّف IANA للمنطقة الزمنية الحالية.
typedef DeviceTimezoneReader = Future<String> Function();

/// المصدر الافتراضي: المنطقة الزمنية الأصلية للجهاز.
Future<String> defaultDeviceTimezoneReader() async {
  final info = await FlutterTimezone.getLocalTimezone();
  return info.identifier;
}

/// يُعيد أول معرّف IANA صالح، مع تهيئة قاعدة بيانات timezones مرة واحدة.
Future<String> resolveDeviceTimezone({
  DeviceTimezoneReader? reader,
  DateTime? now,
}) async {
  tzdata.initializeTimeZones();
  final candidates = <String>[];
  try {
    final identifier = (await (reader ?? defaultDeviceTimezoneReader)()).trim();
    if (identifier.isNotEmpty) candidates.add(identifier);
  } catch (_) {
    // القنوات الأصلية قد تكون غير متاحة في الاختبارات أو أثناء الإقلاع.
  }
  try {
    candidates.add((now ?? DateTime.now()).timeZoneName);
  } catch (_) {}
  candidates.add('Africa/Cairo');
  candidates.add('UTC');
  for (final candidate in candidates) {
    try {
      tz.getLocation(candidate);
      return candidate;
    } catch (_) {}
  }
  return 'UTC';
}

/// يضبط منطقة `timezone` العالمية دون أن يرمي عند غياب معرّف صالح.
Future<void> applyDeviceTimezone({
  DeviceTimezoneReader? reader,
  DateTime? now,
}) async {
  final zone = await resolveDeviceTimezone(reader: reader, now: now);
  try {
    tz.setLocalLocation(tz.getLocation(zone));
  } catch (_) {}
}
