/// نماذج بيانات الميزة الفلكية. كل نموذج قابل للتخزين المحلي (JSON)، وكل
/// حدث يحمل مصدره الصريح. لا توجد أي حقول للتنبؤ بالشخصية أو الحظ أو الصحة.
library;

/// تنبيه إلزامي يُعرض مع شاشة سماء الميلاد وكل عرض تعليمي.
const String kAstronomyDisclaimer =
    'هذه معلومات فلكية تعليمية عامة، ولا تُستخدم للاستدلال على الشخصية أو الصحة أو الحظ أو المستقبل.';

/// مصدر الحسابات المحلية؛ يُعرض دائمًا بجانب النتائج.
const String kLocalCalculationSource =
    'حسابات فلكية محلية موثقة (خوارزميات Meeus وبيانات NASA)';

enum SkyObjectKind { sun, moon, planet }

/// موضع جرم سماوي في زمن ومكان محددين.
/// [altitudeDeg] و[azimuthDeg] اختياريان لأن الموقع قد لا يكون معروفًا.
class SkyPosition {
  final String id;
  final String nameAr;
  final SkyObjectKind kind;
  final double raHours;
  final double decDeg;
  final double? altitudeDeg;
  final double? azimuthDeg;
  final double? distanceKm;

  const SkyPosition({
    required this.id,
    required this.nameAr,
    required this.kind,
    required this.raHours,
    required this.decDeg,
    this.altitudeDeg,
    this.azimuthDeg,
    this.distanceKm,
  });

  bool get isAboveHorizon => (altitudeDeg ?? -1) > 0;

  Map<String, Object?> toJson() => {
    'id': id,
    'name_ar': nameAr,
    'kind': kind.name,
    'ra_hours': raHours,
    'dec_deg': decDeg,
    'altitude_deg': altitudeDeg,
    'azimuth_deg': azimuthDeg,
    'distance_km': distanceKm,
  };

  factory SkyPosition.fromJson(Map<String, Object?> json) => SkyPosition(
    id: json['id'] as String? ?? '',
    nameAr: json['name_ar'] as String? ?? '',
    kind: SkyObjectKind.values.firstWhere(
      (k) => k.name == json['kind'],
      orElse: () => SkyObjectKind.planet,
    ),
    raHours: (json['ra_hours'] as num?)?.toDouble() ?? 0,
    decDeg: (json['dec_deg'] as num?)?.toDouble() ?? 0,
    altitudeDeg: (json['altitude_deg'] as num?)?.toDouble(),
    azimuthDeg: (json['azimuth_deg'] as num?)?.toDouble(),
    distanceKm: (json['distance_km'] as num?)?.toDouble(),
  );
}

/// أوقات الشمس والقمر بالتوقيت المحلي للمستخدم.
/// القيم_null تعني أن الحدث غير موجود في هذا اليوم (مثل القطبين)، لا أن البيانات مفقودة.
class SkyTimes {
  final DateTime? sunrise;
  final DateTime? solarNoon;
  final DateTime? sunset;
  final DateTime? moonrise;
  final DateTime? moonSet;
  final bool polarDay;
  final bool polarNight;

  const SkyTimes({
    this.sunrise,
    this.solarNoon,
    this.sunset,
    this.moonrise,
    this.moonSet,
    this.polarDay = false,
    this.polarNight = false,
  });

  Map<String, Object?> toJson() => {
    'sunrise': sunrise?.toIso8601String(),
    'solar_noon': solarNoon?.toIso8601String(),
    'sunset': sunset?.toIso8601String(),
    'moonrise': moonrise?.toIso8601String(),
    'moon_set': moonSet?.toIso8601String(),
    'polar_day': polarDay,
    'polar_night': polarNight,
  };

  factory SkyTimes.fromJson(Map<String, Object?> json) => SkyTimes(
    sunrise: DateTime.tryParse(json['sunrise'] as String? ?? ''),
    solarNoon: DateTime.tryParse(json['solar_noon'] as String? ?? ''),
    sunset: DateTime.tryParse(json['sunset'] as String? ?? ''),
    moonrise: DateTime.tryParse(json['moonrise'] as String? ?? ''),
    moonSet: DateTime.tryParse(json['moon_set'] as String? ?? ''),
    polarDay: json['polar_day'] == true,
    polarNight: json['polar_night'] == true,
  );
}

/// مرحلة القمر ونسبة إضاءته. الاسم وصفي فلكيًا فقط.
class MoonPhaseInfo {
  final String nameAr;
  final double illuminationPercent;
  final double phaseAngleDeg;
  final double elongationDeg;

  const MoonPhaseInfo({
    required this.nameAr,
    required this.illuminationPercent,
    required this.phaseAngleDeg,
    required this.elongationDeg,
  });

  Map<String, Object?> toJson() => {
    'name_ar': nameAr,
    'illumination_percent': illuminationPercent,
    'phase_angle_deg': phaseAngleDeg,
    'elongation_deg': elongationDeg,
  };

  factory MoonPhaseInfo.fromJson(Map<String, Object?> json) => MoonPhaseInfo(
    nameAr: json['name_ar'] as String? ?? '',
    illuminationPercent:
        (json['illumination_percent'] as num?)?.toDouble() ?? 0,
    phaseAngleDeg: (json['phase_angle_deg'] as num?)?.toDouble() ?? 0,
    elongationDeg: (json['elongation_deg'] as num?)?.toDouble() ?? 0,
  );
}

/// اقتران ظاهري (تقارب زاوي) بين جرمين في لحظة الرصد.
/// ليس تنبؤًا ولا حدثًا تاريخيًا مُخترعًا؛ إنه ناتج حسابي مباشر.
class SkyConjunction {
  final String firstId;
  final String secondId;
  final String labelAr;
  final double separationDeg;
  final DateTime observedAtLocal;

  const SkyConjunction({
    required this.firstId,
    required this.secondId,
    required this.labelAr,
    required this.separationDeg,
    required this.observedAtLocal,
  });

  Map<String, Object?> toJson() => {
    'first_id': firstId,
    'second_id': secondId,
    'label_ar': labelAr,
    'separation_deg': separationDeg,
    'observed_at_local': observedAtLocal.toIso8601String(),
  };

  factory SkyConjunction.fromJson(Map<String, Object?> json) => SkyConjunction(
    firstId: json['first_id'] as String? ?? '',
    secondId: json['second_id'] as String? ?? '',
    labelAr: json['label_ar'] as String? ?? '',
    separationDeg: (json['separation_deg'] as num?)?.toDouble() ?? 0,
    observedAtLocal:
        DateTime.tryParse(json['observed_at_local'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// لقطة كاملة لسماء يوم واحد، كل أوقاتها محلية.
class DailySkySnapshot {
  final DateTime localDate;
  final DateTime calculatedAtUtc;
  final double latitude;
  final double longitude;
  final String timeZoneName;
  final SkyTimes times;
  final MoonPhaseInfo moon;
  final List<SkyPosition> positions;
  final List<SkyConjunction> conjunctions;

  const DailySkySnapshot({
    required this.localDate,
    required this.calculatedAtUtc,
    required this.latitude,
    required this.longitude,
    required this.timeZoneName,
    required this.times,
    required this.moon,
    required this.positions,
    required this.conjunctions,
  });

  String get sourceLabel => kLocalCalculationSource;

  Map<String, Object?> toJson() => {
    'local_date': localDate.toIso8601String(),
    'calculated_at_utc': calculatedAtUtc.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'time_zone_name': timeZoneName,
    'times': times.toJson(),
    'moon': moon.toJson(),
    'positions': positions.map((p) => p.toJson()).toList(),
    'conjunctions': conjunctions.map((c) => c.toJson()).toList(),
  };

  factory DailySkySnapshot.fromJson(Map<String, Object?> json) {
    final positions = (json['positions'] as List<dynamic>? ?? [])
        .whereType<Map<String, Object?>>()
        .map(SkyPosition.fromJson)
        .toList(growable: false);
    final conjunctions = (json['conjunctions'] as List<dynamic>? ?? [])
        .whereType<Map<String, Object?>>()
        .map(SkyConjunction.fromJson)
        .toList(growable: false);
    return DailySkySnapshot(
      localDate:
          DateTime.tryParse(json['local_date'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      calculatedAtUtc:
          DateTime.tryParse(json['calculated_at_utc'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      timeZoneName: json['time_zone_name'] as String? ?? '',
      times: SkyTimes.fromJson(
        (json['times'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      moon: MoonPhaseInfo.fromJson(
        (json['moon'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      positions: positions,
      conjunctions: conjunctions,
    );
  }
}

enum SkyEventCategory {
  moonPhase,
  meteorShower,
  eclipse,
  conjunction,
  observation,
  season,
  planetPhenomenon,
  riseSet,
}

/// مصدر الحدث: كتالوج وكالة موثّق، أو حساب محلي موثّق الخوارزمية.
enum SkyEventSourceKind { nasaCatalog, jplHorizons, localCalculation }

/// دقة التوقيت: لا نخترع ساعة لحدث يذكره المصدر بالتاريخ فقط.
enum SkyEventTimePrecision { exactLocal, sourceNight, sourceDateOnly }

/// حدث فلكي موثّق. يمتنع النموذج عن قبول حدث بلا مصدر أو توقيت محلي.
class SkyEvent {
  final String id;
  final SkyEventCategory category;
  final String nameAr;
  final DateTime startsAtLocal;
  final DateTime? endsAtLocal;
  final SkyEventTimePrecision timePrecision;
  final String visibilityConditionsAr;
  final String geographicVisibilityAr;
  final SkyEventSourceKind sourceKind;
  final String sourceName;
  final String sourceUrl;
  final String? noteAr;

  const SkyEvent({
    required this.id,
    required this.category,
    required this.nameAr,
    required this.startsAtLocal,
    this.endsAtLocal,
    this.timePrecision = SkyEventTimePrecision.exactLocal,
    required this.visibilityConditionsAr,
    required this.geographicVisibilityAr,
    required this.sourceKind,
    required this.sourceName,
    this.sourceUrl = '',
    this.noteAr,
  });

  /// حدث صالح للعرض فقط إذا كان مصدره موثّقًا. المصادر الشبكية تشترط HTTPS؛
  /// الحساب المحلي يكفيه اسم الخوارزمية والإصدار الموثّق.
  bool get hasVerifiedSource =>
      sourceName.trim().isNotEmpty &&
      nameAr.trim().isNotEmpty &&
      (sourceKind == SkyEventSourceKind.localCalculation ||
          sourceUrl.startsWith('https://'));

  /// توقيت محسوب محليًا (محرك/معادلة) — ليس نافذة مصدر تقريبية.
  bool get isExactComputed => timePrecision == SkyEventTimePrecision.exactLocal;

  /// نافذة/تاريخ مصدر تقريبي (شهب/تاريخ مصدر) بدون لحظة دقيقة محسوبة.
  bool get isApproximateWindow =>
      timePrecision == SkyEventTimePrecision.sourceNight ||
      timePrecision == SkyEventTimePrecision.sourceDateOnly;

  Map<String, Object?> toJson() => {
    'id': id,
    'category': category.name,
    'name_ar': nameAr,
    'starts_at_local': startsAtLocal.toIso8601String(),
    'ends_at_local': endsAtLocal?.toIso8601String(),
    'time_precision': timePrecision.name,
    'visibility_conditions_ar': visibilityConditionsAr,
    'geographic_visibility_ar': geographicVisibilityAr,
    'source_kind': sourceKind.name,
    'source_name': sourceName,
    'source_url': sourceUrl,
    'note_ar': noteAr,
  };

  factory SkyEvent.fromJson(Map<String, Object?> json) => SkyEvent(
    id: json['id'] as String? ?? '',
    category: SkyEventCategory.values.firstWhere(
      (c) => c.name == json['category'],
      orElse: () => SkyEventCategory.observation,
    ),
    nameAr: json['name_ar'] as String? ?? '',
    startsAtLocal:
        DateTime.tryParse(json['starts_at_local'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    endsAtLocal: DateTime.tryParse(json['ends_at_local'] as String? ?? ''),
    timePrecision: SkyEventTimePrecision.values.firstWhere(
      (p) => p.name == json['time_precision'],
      orElse: () => SkyEventTimePrecision.exactLocal,
    ),
    visibilityConditionsAr: json['visibility_conditions_ar'] as String? ?? '',
    geographicVisibilityAr: json['geographic_visibility_ar'] as String? ?? '',
    sourceKind: SkyEventSourceKind.values.firstWhere(
      (k) => k.name == json['source_kind'],
      orElse: () => SkyEventSourceKind.localCalculation,
    ),
    sourceName: json['source_name'] as String? ?? '',
    sourceUrl: json['source_url'] as String? ?? '',
    noteAr: json['note_ar'] as String?,
  );
}

/// طلب عرض سماء تاريخ الميلاد. الوقت والمكان اختياريان بوضوح.
class BirthSkyInput {
  final DateTime localDate;
  final double? latitude;
  final double? longitude;
  final String? cityNameAr;

  const BirthSkyInput({
    required this.localDate,
    this.latitude,
    this.longitude,
    this.cityNameAr,
  });

  bool get hasLocation => latitude != null && longitude != null;

  Map<String, Object?> toJson() => {
    'local_date': localDate.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'city_name_ar': cityNameAr,
  };

  factory BirthSkyInput.fromJson(Map<String, Object?> json) => BirthSkyInput(
    localDate:
        DateTime.tryParse(json['local_date'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    cityNameAr: json['city_name_ar'] as String?,
  );
}

/// وضع هندسي محسوب في يوم الميلاد: اقتران/تربيع/استقبال/أقصى استطالة.
/// لا يحمل أي حقل تفسيري؛ الشرح الفيزيائي يأتي من Worker بعد lookup_reference.
class BirthSkyAspect {
  const BirthSkyAspect({
    required this.firstId,
    required this.secondId,
    required this.firstAr,
    required this.secondAr,
    required this.kindWireId,
    required this.kindAr,
    required this.targetDeg,
    required this.measuredDeg,
    required this.orbDeg,
    required this.utc,
  });

  final String firstId;
  final String secondId;
  final String firstAr;
  final String secondAr;
  final String kindWireId;
  final String kindAr;
  final int targetDeg;
  final double measuredDeg;
  final double orbDeg;
  final DateTime utc;

  Map<String, Object?> toJson() => {
    'first_id': firstId,
    'second_id': secondId,
    'first_ar': firstAr,
    'second_ar': secondAr,
    'kind': kindWireId,
    'kind_ar': kindAr,
    'target_deg': targetDeg,
    'measured_deg': measuredDeg,
    'orb_deg': orbDeg,
    'utc': utc.toIso8601String(),
  };

  factory BirthSkyAspect.fromJson(Map<String, Object?> json) => BirthSkyAspect(
    firstId: json['first_id'] as String? ?? '',
    secondId: json['second_id'] as String? ?? '',
    firstAr: json['first_ar'] as String? ?? '',
    secondAr: json['second_ar'] as String? ?? '',
    kindWireId: json['kind'] as String? ?? '',
    kindAr: json['kind_ar'] as String? ?? '',
    targetDeg: (json['target_deg'] as num?)?.toInt() ?? -1,
    measuredDeg: (json['measured_deg'] as num?)?.toDouble() ?? 0,
    orbDeg: (json['orb_deg'] as num?)?.toDouble() ?? 0,
    utc:
        DateTime.tryParse(json['utc'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  );
}

/// نتيجة سماء الميلاد: مواضع وأوضاع هندسية ومراحل وأحداث فقط، بلا أي تفسير شخصي.
class BirthSkyResult {
  final BirthSkyInput input;
  final List<SkyPosition> positions;
  final MoonPhaseInfo moon;
  final List<SkyEvent> eventsOnDate;
  final List<BirthSkyAspect> aspects;
  final DateTime calculatedAtUtc;

  const BirthSkyResult({
    required this.input,
    required this.positions,
    required this.moon,
    required this.eventsOnDate,
    this.aspects = const <BirthSkyAspect>[],
    required this.calculatedAtUtc,
  });

  String get disclaimerAr => kAstronomyDisclaimer;
  String get sourceLabel => kLocalCalculationSource;

  Map<String, Object?> toJson() => {
    'input': input.toJson(),
    'positions': positions.map((p) => p.toJson()).toList(),
    'moon': moon.toJson(),
    'events_on_date': eventsOnDate.map((e) => e.toJson()).toList(),
    'aspects': aspects.map((a) => a.toJson()).toList(),
    'calculated_at_utc': calculatedAtUtc.toIso8601String(),
  };
}
