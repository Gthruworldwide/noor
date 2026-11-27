/// ملف الميلاد اختياري تمامًا، ويُفعَّل صراحةً من المستخدم. يُستخدم للحساب
/// الفلكي المحلي فقط؛ لا يُستخدم لتخصيص الهوية ولا لأي استنتاج شخصي.
library;

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

enum BirthTimeCertainty { known, estimated, unknown }

String birthTimeCertaintyAr(BirthTimeCertainty certainty) =>
    switch (certainty) {
      BirthTimeCertainty.known => 'وقت معروف',
      BirthTimeCertainty.estimated => 'وقت تقديري',
      BirthTimeCertainty.unknown => 'وقت غير معروف',
    };

class BirthProfile {
  const BirthProfile({
    required this.date,
    required this.certainty,
    this.hour,
    this.minute,
    required this.timeZoneName,
    this.cityNameAr,
    this.latitude,
    this.longitude,
  });

  final DateTime date;
  final BirthTimeCertainty certainty;
  final int? hour;
  final int? minute;
  final String timeZoneName;
  final String? cityNameAr;
  final double? latitude;
  final double? longitude;

  bool get hasCoordinates => latitude != null && longitude != null;

  bool get hasUsableTime =>
      certainty != BirthTimeCertainty.unknown && hour != null && minute != null;

  DateTime localMoment() => DateTime(
    date.year,
    date.month,
    date.day,
    certainty == BirthTimeCertainty.unknown ? 0 : (hour ?? 0),
    certainty == BirthTimeCertainty.unknown ? 0 : (minute ?? 0),
  );

  /// اللحظة بالـ UTC في المنطقة الزمنية التي اختارها المستخدم، لا جهازه.
  DateTime utcMoment() {
    final location = _safeZone(timeZoneName);
    return tz.TZDateTime(
      location,
      date.year,
      date.month,
      date.day,
      certainty == BirthTimeCertainty.unknown ? 0 : (hour ?? 0),
      certainty == BirthTimeCertainty.unknown ? 0 : (minute ?? 0),
    ).toUtc();
  }

  static tz.Location _safeZone(String name) {
    tzdata.initializeTimeZones();
    try {
      return tz.getLocation(name);
    } on Object {
      return tz.UTC;
    }
  }

  Map<String, Object?> toJson() => {
    'date':
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}',
    'certainty': certainty.name,
    'hour': hour,
    'minute': minute,
    'time_zone_name': timeZoneName,
    'city_name_ar': cityNameAr,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory BirthProfile.fromJson(Map<String, Object?> json) {
    final date =
        DateTime.tryParse(json['date'] as String? ?? '') ??
        DateTime(1900, 1, 1);
    return BirthProfile(
      date: DateTime(date.year, date.month, date.day),
      certainty: BirthTimeCertainty.values.firstWhere(
        (value) => value.name == json['certainty'],
        orElse: () => BirthTimeCertainty.unknown,
      ),
      hour: (json['hour'] as num?)?.toInt(),
      minute: (json['minute'] as num?)?.toInt(),
      timeZoneName: json['time_zone_name'] as String? ?? 'UTC',
      cityNameAr: json['city_name_ar'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }
}

class BirthProfileValidator {
  BirthProfileValidator({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;

  List<String> validate(BirthProfile profile) {
    final errors = <String>[];
    final date = DateTime(
      profile.date.year,
      profile.date.month,
      profile.date.day,
    );
    if (date.year < 1900) {
      errors.add('التاريخ يجب ألا يكون قبل عام 1900.');
    }
    if (date.isAfter(DateTime(_now.year, _now.month, _now.day))) {
      errors.add('لا يمكن اختيار تاريخ في المستقبل.');
    }
    if (date != profile.date &&
        (date.year != profile.date.year ||
            date.month != profile.date.month ||
            date.day != profile.date.day)) {
      errors.add('التاريخ غير صالح.');
    }

    if (profile.certainty == BirthTimeCertainty.unknown) {
      if (profile.hour != null || profile.minute != null) {
        errors.add('عند عدم معرفة الوقت لا يُدخل وقت.');
      }
    } else {
      if (profile.hour == null || profile.minute == null) {
        errors.add('الوقت مطلوب عندما يكون معروفًا أو تقديريًا.');
      } else {
        if (profile.hour! < 0 || profile.hour! > 23) {
          errors.add('الساعة يجب أن تكون بين 0 و23.');
        }
        if (profile.minute! < 0 || profile.minute! > 59) {
          errors.add('الدقيقة يجب أن تكون بين 0 و59.');
        }
      }
    }

    tzdata.initializeTimeZones();
    try {
      tz.getLocation(profile.timeZoneName);
    } on Object {
      errors.add('اسم المنطقة الزمنية غير صالح.');
    }

    if ((profile.latitude == null) != (profile.longitude == null)) {
      errors.add('أدخل خط العرض وخط الطول معًا، أو اتركهما فارغين.');
    }
    if (profile.latitude != null &&
        (profile.latitude! < -90 || profile.latitude! > 90)) {
      errors.add('خط العرض يجب أن يكون بين -90 و90.');
    }
    if (profile.longitude != null &&
        (profile.longitude! < -180 || profile.longitude! > 180)) {
      errors.add('خط الطول يجب أن يكون بين -180 و180.');
    }
    return errors;
  }
}
