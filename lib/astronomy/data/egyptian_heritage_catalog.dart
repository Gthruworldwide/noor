/// حِزمة محلية للفلك المصري القديم. تقرأ من أصل مُضمّن في التطبيق، وتتحقق
/// من الوسوم الثلاثة المسموح بها ومن وجود مصدر HTTPS لكل معلومة موثّقة.
/// لا يوجد أي اتصال شبكي هنا؛ المصادر تُعرض للسياق والتحقق فقط.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/education_models.dart';

class HeritageSource {
  const HeritageSource({
    required this.id,
    required this.publisher,
    required this.title,
    required this.kind,
    required this.url,
    required this.retrieved,
  });

  final String id;
  final String publisher;
  final String title;
  final String kind;
  final String url;
  final String retrieved;
}

class HeritageEntry {
  const HeritageEntry({
    required this.id,
    required this.titleAr,
    required this.kind,
    required this.bodyAr,
    required this.highlights,
    required this.sourceIds,
  });

  final String id;
  final String titleAr;
  final EducationClaimKind kind;
  final String bodyAr;
  final List<String> highlights;
  final List<String> sourceIds;
}

class EgyptianHeritageCatalog {
  EgyptianHeritageCatalog._({
    required this.scope,
    required this.retrieved,
    required this.sources,
    required this.entries,
  });

  static const String assetPath = 'assets/astronomy/egyptian_heritage.json';
  static const Set<String> allowedLabels = <String>{
    'علم مؤكد',
    'تفسير تاريخي',
    'ادعاء غير موثّق',
  };
  static const String unverifiedPrefix = 'ادعاء غير موثّق:';
  static const Set<String> forbiddenPhrases = <String>{
    'شخصيتك',
    'حظك',
    'مصيرك',
    'برجك',
    'تشخيصك',
  };
  static const Set<String> allowedSourceKinds = <String>{
    'academic',
    'institutional',
    'reference',
  };

  final String scope;
  final String retrieved;
  final List<HeritageSource> sources;
  final List<HeritageEntry> entries;

  factory EgyptianHeritageCatalog.fromJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('egyptian_heritage: root must be an object');
    }
    if (decoded['schemaVersion'] != 1) {
      throw const FormatException(
        'egyptian_heritage: unsupported schemaVersion',
      );
    }

    final scope = _string(decoded, 'scope');
    final retrieved = _date(decoded, 'retrieved');
    final labels = _strings(decoded['labels'], 'labels').toSet();
    if (labels.length != allowedLabels.length ||
        !allowedLabels.every(labels.contains)) {
      throw const FormatException(
        'egyptian_heritage: labels must be exactly the three allowed labels',
      );
    }

    final sources = <HeritageSource>[
      for (final map in _maps(decoded['sources'], 'sources'))
        HeritageSource(
          id: _string(map, 'id'),
          publisher: _string(map, 'publisher'),
          title: _string(map, 'title'),
          kind: _sourceKind(map),
          url: _httpsUrl(map),
          retrieved: _date(map, 'retrieved'),
        ),
    ];
    if (sources.isEmpty) {
      throw const FormatException('egyptian_heritage: no sources');
    }
    final sourceIds = sources.map((s) => s.id).toSet();
    if (sourceIds.length != sources.length) {
      throw const FormatException('egyptian_heritage: duplicate source id');
    }

    final entries = <HeritageEntry>[
      for (final map in _maps(decoded['entries'], 'entries'))
        HeritageEntry(
          id: _string(map, 'id'),
          titleAr: _string(map, 'title'),
          kind: _entryKind(map),
          bodyAr: _string(map, 'body'),
          highlights: _strings(map['highlights'], 'highlights'),
          sourceIds: _strings(map['sourceIds'], 'sourceIds'),
        ),
    ];
    if (entries.isEmpty) {
      throw const FormatException('egyptian_heritage: no entries');
    }
    final entryIds = entries.map((e) => e.id).toSet();
    if (entryIds.length != entries.length) {
      throw const FormatException('egyptian_heritage: duplicate entry id');
    }

    for (final entry in entries) {
      for (final id in entry.sourceIds) {
        if (!sourceIds.contains(id)) {
          throw FormatException(
            'egyptian_heritage: unresolved source "$id" in "${entry.id}"',
          );
        }
      }
      if (entry.kind == EducationClaimKind.unverifiedClaim) {
        if (!entry.bodyAr.startsWith(unverifiedPrefix) ||
            !entry.titleAr.startsWith(unverifiedPrefix)) {
          throw FormatException(
            'egyptian_heritage: "${entry.id}" must start with $unverifiedPrefix',
          );
        }
      } else if (entry.sourceIds.isEmpty) {
        throw FormatException('egyptian_heritage: "${entry.id}" has no source');
      }
      for (final text in <String>[
        entry.titleAr,
        entry.bodyAr,
        ...entry.highlights,
      ]) {
        for (final phrase in forbiddenPhrases) {
          if (text.contains(phrase)) {
            throw FormatException(
              'egyptian_heritage: "${entry.id}" contains forbidden "$phrase"',
            );
          }
        }
      }
    }

    return EgyptianHeritageCatalog._(
      scope: scope,
      retrieved: retrieved,
      sources: sources,
      entries: entries,
    );
  }

  static Future<EgyptianHeritageCatalog> load({AssetBundle? bundle}) async {
    final raw = await (bundle ?? rootBundle).loadString(assetPath);
    return EgyptianHeritageCatalog.fromJson(raw);
  }

  List<HeritageEntry> entriesFor(EducationClaimKind kind) =>
      entries.where((entry) => entry.kind == kind).toList(growable: false);

  HeritageSource? sourceById(String id) {
    for (final source in sources) {
      if (source.id == id) return source;
    }
    return null;
  }

  List<HeritageSource> sourcesOf(HeritageEntry entry) {
    final result = <HeritageSource>[];
    for (final id in entry.sourceIds) {
      final source = sourceById(id);
      if (source != null) result.add(source);
    }
    return result;
  }

  static String _string(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('egyptian_heritage: invalid "$key"');
    }
    return value;
  }

  static String _date(Map<String, dynamic> map, String key) {
    final value = _string(map, key);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      throw FormatException('egyptian_heritage: invalid date in "$key"');
    }
    return value;
  }

  static String _httpsUrl(Map<String, dynamic> map) {
    final url = _string(map, 'url');
    if (!url.startsWith('https://') || Uri.tryParse(url) == null) {
      throw const FormatException(
        'egyptian_heritage: source URL must be HTTPS',
      );
    }
    return url;
  }

  static String _sourceKind(Map<String, dynamic> map) {
    final kind = _string(map, 'kind');
    if (!allowedSourceKinds.contains(kind)) {
      throw FormatException('egyptian_heritage: unknown source kind "$kind"');
    }
    return kind;
  }

  static EducationClaimKind _entryKind(Map<String, dynamic> map) {
    final kind = educationKindFromAr(_string(map, 'label'));
    if (kind == null) {
      throw const FormatException(
        'egyptian_heritage: label is not one of the three allowed labels',
      );
    }
    return kind;
  }

  static List<String> _strings(Object? value, String field) {
    if (value is! List) {
      throw FormatException('egyptian_heritage: "$field" must be a list');
    }
    return [
      for (final item in value)
        if (item is String && item.trim().isNotEmpty)
          item
        else
          throw FormatException('egyptian_heritage: invalid item in "$field"'),
    ];
  }

  static List<Map<String, dynamic>> _maps(Object? value, String field) {
    if (value is! List) {
      throw FormatException('egyptian_heritage: "$field" must be a list');
    }
    return [
      for (final item in value)
        if (item is Map<String, dynamic>)
          item
        else
          throw FormatException('egyptian_heritage: invalid item in "$field"'),
    ];
  }
}
