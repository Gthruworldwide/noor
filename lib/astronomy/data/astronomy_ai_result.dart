/// العقد الآمن بين Cloudflare Worker وشاشة السؤال الفلكي.
///
/// التطبيق لا يثق في نص النموذج: يقرأ جدول الحساب فقط، ويتحقق من نوع كل صف،
/// ثم يمرّر الشرح عبر [sanitizeAstronomyExplanation] قبل عرضه. الأرقام المعروضة
/// في الواجهة تأتي من `raw` و`params` في هذا الجدول لا من نص حر.
library;

import '../../core/constants.dart';
import '../../core/failures.dart';
import 'astronomy_ai_sanitizer.dart';

const int kMaxAstronomyToolRows = 8;

const Set<String> kAstronomyToolNames = <String>{
  'body_position',
  'angular_separation',
  'elongation',
  'relative_longitude',
  'search_relative_longitude',
  'moon_phase',
  'search_moon_phase',
  'seasons',
  'rise_set_transit',
  'search_lunar_eclipse',
  'search_solar_eclipse',
  'max_elongation',
  'illumination_and_magnitude',
  'constellation_of',
  'lookup_reference',
};

Map<String, dynamic> _strictMap(Object? value, String label) {
  if (value is! Map) throw const ParseFailure();
  final result = <String, dynamic>{};
  for (final entry in value.entries) {
    if (entry.key is! String) throw const ParseFailure();
    result[entry.key as String] = entry.value;
  }
  return result;
}

String _string(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value is! String || value.trim().isEmpty) throw const ParseFailure();
  return value.trim();
}

class AstronomyReferenceMeta {
  const AstronomyReferenceMeta({
    required this.topic,
    required this.title,
    required this.source,
    this.url,
  });

  final String topic;
  final String title;
  final String source;
  final String? url;

  factory AstronomyReferenceMeta.fromJson(Map<String, dynamic> json) {
    final rawUrl = json['url'];
    if (rawUrl != null && rawUrl is! String) throw const ParseFailure();
    final url = rawUrl as String?;
    if (url != null && !url.startsWith('https://')) throw const ParseFailure();
    return AstronomyReferenceMeta(
      topic: _string(json, 'topic'),
      title: _string(json, 'title'),
      source: _string(json, 'source'),
      url: url,
    );
  }
}

class AstronomyToolRow {
  const AstronomyToolRow({
    required this.callId,
    required this.tool,
    required this.params,
    required this.raw,
    required this.reference,
  });

  final String callId;
  final String tool;
  final Map<String, dynamic> params;
  final Map<String, dynamic> raw;
  final AstronomyReferenceMeta reference;

  factory AstronomyToolRow.fromJson(Map<String, dynamic> json) {
    final tool = _string(json, 'tool');
    if (!kAstronomyToolNames.contains(tool)) throw const ParseFailure();
    return AstronomyToolRow(
      callId: _string(json, 'callId'),
      tool: tool,
      params: _strictMap(json['params'], 'params'),
      raw: _strictMap(json['raw'], 'raw'),
      reference: AstronomyReferenceMeta.fromJson(
        _strictMap(json['reference'], 'reference'),
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'callId': callId,
    'tool': tool,
    'params': params,
    'raw': raw,
    'reference': {
      'topic': reference.topic,
      'title': reference.title,
      'source': reference.source,
      if (reference.url != null) 'url': reference.url,
    },
  };
}

class AstronomyAiResult {
  AstronomyAiResult._({
    required this.rows,
    required this.explanation,
    required this.sanitizedExplanation,
  });

  final List<AstronomyToolRow> rows;
  final String explanation;
  final SanitizedExplanation sanitizedExplanation;

  String get safeExplanation => sanitizedExplanation.text;
  bool get hadUnverifiedNumbers => sanitizedExplanation.wasModified;

  /// الجملة تُعرض من التطبيق دائمًا، ولا تُؤخذ من استجابة الخادم.
  String get disclaimerAr => AppConstants.astronomyDisclaimer;

  factory AstronomyAiResult.fromJson(Map<String, dynamic> json) {
    if (json['mode'] != 'astronomy') throw const ParseFailure();
    final rawRows = json['results'];
    if (rawRows is! List || rawRows.length > kMaxAstronomyToolRows) {
      throw const ParseFailure();
    }
    final rows = <AstronomyToolRow>[];
    final ids = <String>{};
    for (final item in rawRows) {
      final row = AstronomyToolRow.fromJson(_strictMap(item, 'result'));
      if (!ids.add(row.callId)) throw const ParseFailure();
      rows.add(row);
    }
    final explanation = json['explanation'];
    if (explanation is! String) throw const ParseFailure();
    final table = rows.map((row) => row.toJson()).toList(growable: false);
    return AstronomyAiResult._(
      rows: List<AstronomyToolRow>.unmodifiable(rows),
      explanation: explanation,
      sanitizedExplanation: sanitizeAstronomyExplanation(explanation, table),
    );
  }
}
