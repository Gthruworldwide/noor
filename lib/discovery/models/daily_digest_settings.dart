/// إعدادات الإشعار اليومي المجمع (Daily Digest) للاكتشاف.
///
/// قرار منتج معتمد: إشعار واحد مجمع يوميًا الساعة 07:00 بتوقيت الجهاز المحلي،
/// يجمع المواد المتاحة من الأقسام المفعّلة. لا يُرسل شيء لأي خادم، ولا يُلغي
/// تنبيهات الأذان أو الأحداث الفلكية الدقيقة التي تديرها خدمات منفصلة.
library;

/// طريقة الإرسال. `combined` هو الافتراض؛ `separate` محجوز ولا يُطبَّق حاليًا.
enum DailyDigestDeliveryMode { combined, separate }

/// نموذج `DailyDigestSettings`.
class DailyDigestSettings {
  const DailyDigestSettings({
    this.religious = true,
    this.astronomy = true,
    this.historical = true,
    this.scientific = true,
    this.deliveryMode = DailyDigestDeliveryMode.combined,
    this.hour = 7,
    this.minute = 0,
    this.timeZoneId,
  });

  /// الأقسام المفعّلة في الملخص. الافتراض كلها مفعّلة.
  final bool religious;
  final bool astronomy;
  final bool historical;
  final bool scientific;

  /// طريقة الإرسال؛ الافتراض `combined` (إشعار واحد مجمع).
  final DailyDigestDeliveryMode deliveryMode;

  /// الوقت اليومي المحلي؛ الافتراض 07:00. `time=07:00`.
  final int hour;
  final int minute;

  /// منطقة زمنية IANA اختيارية؛ `null` => توقيت الجهاز المحلي.
  final String? timeZoneId;

  /// `time=07:00` بتوقيت الجهاز المحلي.
  String get localTimeLabel {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  bool isCategoryEnabled(String id) => switch (id) {
    'religious' => religious,
    'astronomy' => astronomy,
    'historical' => historical,
    'scientific' => scientific,
    _ => false,
  };

  DailyDigestSettings copyWith({
    bool? religious,
    bool? astronomy,
    bool? historical,
    bool? scientific,
    DailyDigestDeliveryMode? deliveryMode,
    int? hour,
    int? minute,
    String? timeZoneId,
    bool clearTimeZoneId = false,
  }) => DailyDigestSettings(
    religious: religious ?? this.religious,
    astronomy: astronomy ?? this.astronomy,
    historical: historical ?? this.historical,
    scientific: scientific ?? this.scientific,
    deliveryMode: deliveryMode ?? this.deliveryMode,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    timeZoneId: clearTimeZoneId ? null : (timeZoneId ?? this.timeZoneId),
  );

  Map<String, Object?> toJson() => {
    'religious': religious,
    'astronomy': astronomy,
    'historical': historical,
    'scientific': scientific,
    'delivery_mode': deliveryMode.name,
    'hour': hour,
    'minute': minute,
    'time': localTimeLabel,
    'time_zone_id': timeZoneId,
  };

  factory DailyDigestSettings.fromJson(Map<String, dynamic> json) {
    bool flag(Object? v, bool fallback) => v is bool ? v : fallback;
    int num0(Object? v, int fallback) {
      final parsed = v is num ? v.round() : int.tryParse('$v');
      return parsed ?? fallback;
    }

    final modeName =
        json['delivery_mode']?.toString() ?? json['deliveryMode']?.toString();
    final mode = DailyDigestDeliveryMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => DailyDigestDeliveryMode.combined,
    );

    // time=07:00 fallback إذا غابت hour/minute.
    var hour = num0(json['hour'], 7);
    var minute = num0(json['minute'], 0);
    final time = json['time']?.toString();
    if (time != null && time.contains(':')) {
      final parts = time.split(':');
      hour = int.tryParse(parts[0]) ?? hour;
      minute = int.tryParse(parts[1]) ?? minute;
    }
    if (hour < 0 || hour > 23) hour = 7;
    if (minute < 0 || minute > 59) minute = 0;

    return DailyDigestSettings(
      religious: flag(json['religious'], true),
      astronomy: flag(json['astronomy'], true),
      historical: flag(json['historical'], true),
      scientific: flag(json['scientific'], true),
      deliveryMode: mode,
      hour: hour,
      minute: minute,
      timeZoneId:
          json['time_zone_id']?.toString() ?? json['timeZoneId']?.toString(),
    );
  }
}
