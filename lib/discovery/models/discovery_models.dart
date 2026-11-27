/// نماذج محرك الاكتشاف اليومي. كل حدث يحمل مصدره ووقت تحققه ودقة وقته.
/// لا توجد حقول للشخصية أو التدين أو الصحة أو التنبؤ.
library;

import '../../astronomy/models/sky_models.dart';

enum DiscoveryEventCategory {
  exceptional,
  important,
  recurring,
  locallyVisible,
  historicalAstronomy,
}

enum DiscoveryConfidence { high, moderate, limited }

String discoveryConfidenceAr(DiscoveryConfidence confidence) =>
    switch (confidence) {
      DiscoveryConfidence.high => 'ثقة عالية في المصدر والتاريخ',
      DiscoveryConfidence.moderate => 'ثقة متوسطة (حساب محلي تقريبي)',
      DiscoveryConfidence.limited => 'ثقة محدودة — بيانات غير مكتملة',
    };

String discoveryCategoryAr(DiscoveryEventCategory category) =>
    switch (category) {
      DiscoveryEventCategory.exceptional => 'حدث استثنائي عالمي',
      DiscoveryEventCategory.important => 'حدث مهم',
      DiscoveryEventCategory.recurring => 'حدث متكرر',
      DiscoveryEventCategory.locallyVisible => 'فرصة رصد محتملة محليًا',
      DiscoveryEventCategory.historicalAstronomy => 'حدث فلكي تاريخي موثّق',
    };

/// وقت الحدث كما ورد. [utcTimestamp] و[localTimestamp] استمرار للفرز والتحويل؛
/// ولا يُعرض أي ساعة إذا كان المصدر ذكر تاريخًا أو ليلةً فقط.
class DiscoveryEvent {
  final String id;
  final String titleAr;
  final String descriptionAr;
  final DateTime utcTimestamp;
  final DateTime localTimestamp;
  final DiscoveryEventCategory category;
  final SkyEventTimePrecision timePrecision;
  final String visibilityRegionAr;
  final String visibilityConditionsAr;
  final String sourceName;
  final String sourceUrl;
  final DateTime verifiedAtUtc;
  final DiscoveryConfidence scientificConfidence;

  const DiscoveryEvent({
    required this.id,
    required this.titleAr,
    required this.descriptionAr,
    required this.utcTimestamp,
    required this.localTimestamp,
    required this.category,
    required this.timePrecision,
    required this.visibilityRegionAr,
    required this.visibilityConditionsAr,
    required this.sourceName,
    required this.sourceUrl,
    required this.verifiedAtUtc,
    required this.scientificConfidence,
  });

  bool get hasVerifiedSource =>
      id.trim().isNotEmpty &&
      titleAr.trim().isNotEmpty &&
      sourceName.trim().isNotEmpty &&
      sourceUrl.startsWith('https://') &&
      verifiedAtUtc.isUtc;

  String get timeLabelAr {
    final date =
        '${localTimestamp.year}/${_two(localTimestamp.month)}/${_two(localTimestamp.day)}';
    return switch (timePrecision) {
      SkyEventTimePrecision.exactLocal =>
        '$date — ${_two(localTimestamp.hour)}:${_two(localTimestamp.minute)} (توقيت محلي)',
      SkyEventTimePrecision.sourceNight =>
        'ليلة $date — ذكر المصدر ليلةً دون ساعة',
      SkyEventTimePrecision.sourceDateOnly =>
        '$date — ذكر المصدر تاريخًا دون ساعة',
    };
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  Map<String, Object?> toJson() => {
    'id': id,
    'title_ar': titleAr,
    'description_ar': descriptionAr,
    'utc_timestamp': utcTimestamp.toIso8601String(),
    'local_timestamp': localTimestamp.toIso8601String(),
    'category': category.name,
    'time_precision': timePrecision.name,
    'visibility_region_ar': visibilityRegionAr,
    'visibility_conditions_ar': visibilityConditionsAr,
    'source_name': sourceName,
    'source_url': sourceUrl,
    'verified_at_utc': verifiedAtUtc.toIso8601String(),
    'scientific_confidence': scientificConfidence.name,
  };

  factory DiscoveryEvent.fromJson(Map<String, Object?> json) {
    final utc = DateTime.tryParse(json['utc_timestamp'] as String? ?? '');
    final verified = DateTime.tryParse(
      json['verified_at_utc'] as String? ?? '',
    );
    return DiscoveryEvent(
      id: json['id'] as String? ?? '',
      titleAr: json['title_ar'] as String? ?? '',
      descriptionAr: json['description_ar'] as String? ?? '',
      utcTimestamp: (utc ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc(),
      localTimestamp:
          DateTime.tryParse(json['local_timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      category: DiscoveryEventCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => DiscoveryEventCategory.important,
      ),
      timePrecision: SkyEventTimePrecision.values.firstWhere(
        (p) => p.name == json['time_precision'],
        orElse: () => SkyEventTimePrecision.sourceDateOnly,
      ),
      visibilityRegionAr: json['visibility_region_ar'] as String? ?? '',
      visibilityConditionsAr: json['visibility_conditions_ar'] as String? ?? '',
      sourceName: json['source_name'] as String? ?? '',
      sourceUrl: json['source_url'] as String? ?? '',
      verifiedAtUtc: (verified ?? DateTime.fromMillisecondsSinceEpoch(0))
          .toUtc(),
      scientificConfidence: DiscoveryConfidence.values.firstWhere(
        (c) => c.name == json['scientific_confidence'],
        orElse: () => DiscoveryConfidence.limited,
      ),
    );
  }
}
