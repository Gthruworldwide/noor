library;

import 'dart:convert';

import '../models/hadith_entry.dart';
import '../models/hadith_chapter.dart';
import '../models/hadith_collection.dart';
import '../models/hadith_source.dart';
import '../models/hadith_collection_ref.dart';
import '../models/hadith_manifest.dart';

/// درجة الحديث مع سجل التوثيق.
///
/// تُخزّن مع كل حديث لتعطي صورة عن حالتها العلمية (صحيح، حسن،weak، etc.)
/// ويُعبَّر عن ما إذا كانت الدرجة "موثَّقة" أي ورد سندها صراحة في المصدر.
final class HadithDataException implements Exception {
  const HadithDataException(this.message);

  final String message;

  @override
  String toString() => 'HadithDataException: $message';
}

/// فكّ وترميز ملفات الحديث المحلية مع تحقق صارم من العقد وفصل اللغتين.
///
/// أي ملف ناقص أو مختلط اللغة يُرفض بخطأ صريح ([HadithDataException])، ولا
/// يُستبدل أبدًا بنص مُخترع أو بترجمة آلية. هذه الطبقة (data) وحدها تقرأ JSON.
final class HadithArchiveCodec {
  const HadithArchiveCodec._();

  /// إصدار العقد الحالي؛ أي ملف بإصدار آخر يُرفض حتى تُراجع هجرته.
  static const int schemaVersion = 1;

  /// مسار بيان المكتبة الكامل داخل حزمة الأصول.
  static const String manifestAsset = 'assets/data/hadith/manifest.json';

  /// جذر ملفات البيانات، عربي وإنجليزي في مجلدين منفصلين.
  static const String archiveRoot = 'assets/data/hadith';

  static final RegExp _latinLetters = RegExp(r'[A-Za-z]');
  static final RegExp _arabicLetters = RegExp(r'[\u0600-\u06FF]');

  /// مسار ملف كتاب فرعي في لغة محددة.
  static String archiveAssetKey(String collectionId, HadithLanguage language) =>
      '$archiveRoot/${language.code}/$collectionId.json';

  /// reads the library manifest (sources and available books) with verification of every reference.
  static HadithManifest decodeManifest(String payload) {
    final root = _decodeObject(payload, 'hadith manifest');
    final version = _int(root['schema_version'], 'manifest.schema_version');
    if (version != schemaVersion) {
      throw const HadithDataException(
        'hadith manifest schema version is not 1',
      );
    }

    final rawSources = _asList(root['sources'], 'manifest.sources');
    if (rawSources.isEmpty) {
      throw const HadithDataException('manifest.sources must not be empty');
    }
    final sources = <HadithSource>[];
    for (final raw in rawSources) {
      sources.add(_source(_asMap(raw, 'manifest.sources[]')));
    }
    final sourceIds = {for (final source in sources) source.id};
    if (sourceIds.length != sources.length) {
      throw const HadithDataException('manifest has duplicate source ids');
    }

    final rawCollections = _asList(root['collections'], 'manifest.collections');
    if (rawCollections.isEmpty) {
      throw const HadithDataException('manifest.collections must not be empty');
    }
    final collections = <HadithCollectionRef>[];
    for (final raw in rawCollections) {
      collections.add(
        _collectionRef(_asMap(raw, 'manifest.collections[]'), sourceIds),
      );
    }
    final collectionIds = {for (final collection in collections) collection.id};
    if (collectionIds.length != collections.length) {
      throw const HadithDataException('manifest has duplicate collection ids');
    }

    final rawGlossary = _asMap(
      root['grade_glossary'],
      'manifest.grade_glossary',
    );
    final glossary = <String, String>{};
    for (final entry in rawGlossary.entries) {
      final sourceLabel = entry.key.trim();
      final arabicLabel = _string(entry.value, 'manifest.grade_glossary value');
      if (sourceLabel.isEmpty) {
        throw const HadithDataException(
          'manifest.grade_glossary has an empty source label',
        );
      }
      if (_latinLetters.hasMatch(arabicLabel)) {
        throw HadithDataException(
          'grade glossary value for $sourceLabel must be Arabic',
        );
      }
      glossary[sourceLabel] = arabicLabel;
    }

    return HadithManifest(
      schemaVersion: version,
      generatedAt: _string(root['generated_at'], 'manifest.generated_at'),
      sources: sources,
      collections: collections,
      attribution: _string(root['attribution'], 'manifest.attribution'),
      gradeGlossary: glossary,
    );
  }

  static HadithSource _source(Map<String, Object?> json) => HadithSource(
    id: _string(json['id'], 'source.id'),
    name: _string(json['name'], 'source.name'),
    url: _httpsUrl(json['url'], 'source.url'),
    datasetUrl: _httpsUrl(json['dataset_url'], 'source.dataset_url'),
    retrievedAt: _string(json['retrieved_at'], 'source.retrieved_at'),
    datasetVersion: _optionalString(json['dataset_version']),
    note: _optionalString(json['note']),
  );

  static HadithCollectionRef _collectionRef(
    Map<String, Object?> json,
    Set<String> sourceIds,
  ) {
    final id = _string(json['id'], 'collection.id');
    final sourceId = _string(json['source_id'], 'collection.source_id');
    if (!sourceIds.contains(sourceId)) {
      throw HadithDataException(
        'collection $id references unknown source $sourceId',
      );
    }
    final rawLanguages = _asList(json['languages'], 'collection.languages');
    final languages = <HadithLanguage>{};
    for (final raw in rawLanguages) {
      final language = HadithLanguage.fromCode(raw.toString());
      if (language == null) {
        throw HadithDataException(
          'collection $id has unsupported language $raw',
        );
      }
      languages.add(language);
    }
    if (languages.isEmpty) {
      throw HadithDataException('collection $id has no languages');
    }
    return HadithCollectionRef(
      id: id,
      sourceId: sourceId,
      titleAr: _string(json['title_ar'], 'collection.title_ar'),
      titleEn: _string(json['title_en'], 'collection.title_en'),
      hadithCount: _int(json['hadith_count'], 'collection.hadith_count'),
      chapterCount: _int(json['chapter_count'], 'collection.chapter_count'),
      languages: languages,
      arAsset: _assetKey(json['ar_asset'], id, HadithLanguage.arabic),
      enAsset: _assetKey(json['en_asset'], id, HadithLanguage.english),
    );
  }

  /// reads a sub-book, enforcing language check on display fields only.
  static HadithArchive decodeArchive(
    String payload, {
    String? expectedCollectionId,
    HadithLanguage? expectedLanguage,
  }) {
    final root = _decodeObject(payload, 'hadith archive');
    final version = _int(root['schema_version'], 'archive.schema_version');
    if (version != schemaVersion) {
      throw const HadithDataException('hadith archive schema version is not 1');
    }
    final language = HadithLanguage.fromCode(
      _string(root['language'], 'archive.language'),
    );
    if (language == null) {
      throw const HadithDataException('archive.language is unsupported');
    }
    if (expectedLanguage != null && language != expectedLanguage) {
      throw HadithDataException(
        'archive language ${language.code} does not match the requested file',
      );
    }

    final source = _source(_asMap(root['source'], 'archive.source'));
    final rawCollection = _asMap(root['collection'], 'archive.collection');
    final collectionId = _string(rawCollection['id'], 'collection.id');
    if (expectedCollectionId != null && collectionId != expectedCollectionId) {
      throw HadithDataException(
        'archive collection $collectionId does not match '
        '$expectedCollectionId',
      );
    }

    final rawChapters = _asList(
      rawCollection['chapters'],
      'collection.chapters',
    );
    if (rawChapters.isEmpty) {
      throw const HadithDataException('collection.chapters must not be empty');
    }
    final chapterNumbers = <int>{};
    final chapters = <HadithChapter>[];
    for (final rawChapter in rawChapters) {
      final chapterJson = _asMap(rawChapter, 'collection.chapters[]');
      final number = _int(chapterJson['number'], 'chapter.number');
      if (!chapterNumbers.add(number)) {
        throw HadithDataException('duplicate chapter number $number');
      }
      final title = _string(chapterJson['title'], 'chapter.title');
      _checkScript(language, 'chapter.title', title);
      final rawHadiths = _asList(chapterJson['hadiths'], 'chapter.hadiths');
      if (rawHadiths.isEmpty) {
        throw HadithDataException('chapter $number has no hadiths');
      }
      final hadithNumbers = <int>{};
      final hadiths = <HadithEntry>[];
      for (final rawHadith in rawHadiths) {
        final hadith = _hadith(
          _asMap(rawHadith, 'chapter.hadiths[]'),
          language: language,
          collectionId: collectionId,
          chapterNumber: number,
          chapterTitle: title,
        );
        if (!hadithNumbers.add(hadith.number)) {
          throw HadithDataException(
            'duplicate hadith number ${hadith.number} in chapter $number',
          );
        }
        hadiths.add(hadith);
      }
      chapters.add(
        HadithChapter(number: number, title: title, hadiths: hadiths),
      );
    }

    return HadithArchive(
      schemaVersion: version,
      language: language,
      source: source,
      collection: HadithCollection(
        id: collectionId,
        title: _string(rawCollection['title'], 'collection.title'),
        titleAr: _string(rawCollection['title_ar'], 'collection.title_ar'),
        author: _string(rawCollection['author'], 'collection.author'),
        sourceUrl: _httpsUrl(
          rawCollection['source_url'],
          'collection.source_url',
        ),
        chapters: chapters,
        language: language,
        editionCode: _optionalString(rawCollection['edition_code']),
        note: _optionalString(rawCollection['note']),
      ),
    );
  }

  static HadithEntry _hadith(
    Map<String, Object?> json, {
    required HadithLanguage language,
    required String collectionId,
    required int chapterNumber,
    required String chapterTitle,
  }) {
    final number = _int(json['number'], 'hadith.number');
    if (number <= 0) {
      throw HadithDataException('hadith.number must be positive, got $number');
    }
    final text = _string(json['text'], 'hadith.text');
    _checkScript(language, 'hadith.text', text);

    String? narrator;
    final narratorRaw = json['narrator'];
    if (narratorRaw != null) {
      narrator = _string(narratorRaw, 'hadith.narrator');
      _checkScript(language, 'hadith.narrator', narrator);
    }

    HadithGrade? grade;
    final gradeRaw = json['grade'];
    if (gradeRaw != null) {
      final gradeJson = _asMap(gradeRaw, 'hadith.grade');
      final label = _string(gradeJson['label'], 'grade.label');
      final gradedBy = _string(gradeJson['graded_by'], 'grade.graded_by');
      _checkScript(language, 'grade.label', label);
      _checkScript(language, 'grade.graded_by', gradedBy);
      grade = HadithGrade(
        label: label,
        gradedBy: gradedBy,
        sourceName: _string(gradeJson['source_name'], 'grade.source_name'),
        sourceUrl: _httpsUrl(gradeJson['source_url'], 'grade.source_url'),
        sourceLabel: _string(gradeJson['source_label'], 'grade.source_label'),
      );
      if (!grade.isDocumented) {
        throw HadithDataException(
          'hadith $number has an incomplete documented grade',
        );
      }
    }

    String? sourceId;
    final sourceIdRaw = json['source_id'];
    if (sourceIdRaw is String && sourceIdRaw.trim().isNotEmpty) {
      sourceId = sourceIdRaw;
    } else if (sourceIdRaw is num) {
      sourceId = sourceIdRaw.toString();
    }

    String? sourceName;
    final sourceNameRaw = json['source_name'];
    if (sourceNameRaw is String && sourceNameRaw.trim().isNotEmpty) {
      sourceName = sourceNameRaw;
    }

    String? attribution;
    final attributionRaw = json['attribution'];
    if (attributionRaw is String && attributionRaw.trim().isNotEmpty) {
      attribution = attributionRaw;
    }

    return HadithEntry(
      collectionId: collectionId,
      chapterNumber: chapterNumber,
      chapterTitle: chapterTitle,
      number: number,
      text: text,
      language: language,
      sourceUrl: _httpsUrl(json['source_url'], 'hadith.source_url'),
      arabicNumber: json['arabic_number'] == null
          ? null
          : _string(json['arabic_number'], 'hadith.arabic_number'),
      narrator: narrator,
      grade: grade,
      sourceName: sourceName,
      attribution: attribution,
      sourceId: sourceId,
    );
  }

  static void _checkScript(
    HadithLanguage language,
    String field,
    String value,
  ) {
    if (language == HadithLanguage.arabic) {
      if (_latinLetters.hasMatch(value)) {
        throw HadithDataException(
          '$field contains Latin letters in an Arabic archive',
        );
      }
      return;
    }
    if (_arabicLetters.hasMatch(value)) {
      throw HadithDataException(
        '$field contains Arabic letters in an English archive',
      );
    }
  }

  static Map<String, Object?> _decodeObject(String payload, String where) {
    Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException catch (error) {
      throw HadithDataException('$where is not valid JSON: ${error.message}');
    }
    return _asMap(decoded, where);
  }

  static Map<String, Object?> _asMap(Object? value, String where) {
    if (value is Map) return Map<String, Object?>.from(value);
    throw HadithDataException('$where must be a JSON object');
  }

  static List<Object?> _asList(Object? value, String where) {
    if (value is List) return value;
    throw HadithDataException('$where must be a JSON list');
  }

  static String _string(Object? value, String where) {
    if (value is String && value.trim().isNotEmpty) return value;
    throw HadithDataException('$where must be a non-empty string');
  }

  static String _optionalString(Object? value) {
    if (value is String) return value;
    return '';
  }

  static int _int(Object? value, String where) {
    if (value is num) return value.toInt();
    throw HadithDataException('$where must be a number');
  }

  static String _httpsUrl(Object? value, String where) {
    if (value is String && value.startsWith('https://')) return value;
    throw HadithDataException('$where must be an https URL');
  }

  static String _assetKey(
    Object? value,
    String collectionId,
    HadithLanguage language,
  ) {
    final expected = archiveAssetKey(collectionId, language);
    if (value is String && value == expected) return value;
    throw HadithDataException(
      'collection $collectionId asset for ${language.code} must be $expected',
    );
  }
}

/// حديثArchive representing a collection of hadiths in a specific language.
final class HadithArchive {
  const HadithArchive({
    required this.schemaVersion,
    required this.language,
    required this.source,
    required this.collection,
  });

  final int schemaVersion;
  final HadithLanguage language;
  final HadithSource source;
  final HadithCollection collection;
}
