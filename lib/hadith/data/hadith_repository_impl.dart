import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:noor/hadith/data/hadith_repository.dart';
import 'package:noor/hadith/data/hadeethenc_archive_decoder.dart';
import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/models/hadith_source.dart';
import 'package:noor/hadith/models/hadith_collection_ref.dart';
import 'package:noor/hadith/models/hadith_archive.dart';
import 'package:noor/hadith/models/hadith_manifest.dart';
import 'package:noor/core/db.dart';

/// الأرشيف المحلي للحديث مفعّل رسميًا اعتمادًا على بيانات HadeethEnc.com.
///
/// الأدلة: مطابقة عيّنة عشوائية (مصنّفة وغير مصنّفة، عربية وإنجليزية) للنص
/// والدرجة والتخريج مع المصدر الرسمي عبر أدوات islamic-content، واختبارات
/// `test/hadith/` التي تتحقق من حرفية النص وعدم استنتاج الدرجة.
///
/// الكتب ذات الأعداد الصفرية أو غير الموثّقة (مثل النماذج التجريبية القديمة)
/// لا تظهر ولا تُحمَّل: `loadManifest` يحذف المجموعات بلا أبواب/أحاديث.
const bool kLocalHadithArchiveEnabled = true;

class HadithRepositoryImpl implements HadithRepository {
  // الأرشيف يُقرأ من الأصول فقط؛ لا نكتب في SQLite هنا، ونقبل `db` للتوافق.
  HadithRepositoryImpl({AppDatabase? db});

  /// ذاكرة مؤقتة للأرشيف المفكوك حتى لا يُعاد تحليل ملف 10MB لكل بحث.
  static final Map<String, HadithArchive> _archiveCache =
      <String, HadithArchive>{};

  /// يمسح الذاكرة المؤقتة (للاختبارات أو عند تحديث الأصول).
  static void clearCache() => _archiveCache.clear();

  @override
  Future<HadithManifest> loadManifest() async {
    final manifestJson = await _loadJson('assets/data/hadith/collections.json');
    final sources = <HadithSource>[];
    final collections = <HadithCollectionRef>[];

    final rawCollections = manifestJson['collections'] as List<dynamic>?;
    if (rawCollections != null) {
      for (final raw in rawCollections) {
        final c = raw as Map<String, dynamic>;
        final chapterCount = (c['chapterCount'] as num?)?.toInt() ?? 0;
        final hadithCount = (c['hadithCount'] as num?)?.toInt() ?? 0;
        // لا نعرض مجموعة بلا بيانات فعلية أو غير موثّقة.
        if (chapterCount <= 0 || hadithCount <= 0) continue;
        collections.add(
          HadithCollectionRef(
            id: c['id'] as String,
            sourceId: c['sourceId']?.toString() ?? (c['id'] as String),
            titleAr: c['titleAr'] as String,
            titleEn: c['titleEn'] as String,
            hadithCount: hadithCount,
            chapterCount: chapterCount,
            languages: _setHadithLanguages(c['languages'] as List<dynamic>?),
            arAsset: c['arAsset'] as String,
            enAsset: c['enAsset'] as String,
          ),
        );
      }
    }

    final referencedSourceIds = {for (final c in collections) c.sourceId};
    final rawSources = manifestJson['sources'] as List<dynamic>?;
    if (rawSources != null) {
      for (final raw in rawSources) {
        final s = raw as Map<String, dynamic>;
        final id = s['id'] as String;
        if (!referencedSourceIds.contains(id)) continue;
        sources.add(
          HadithSource(
            id: id,
            name: s['name'] as String,
            url: s['url'] as String,
            datasetUrl: s['datasetUrl']?.toString() ?? '',
            retrievedAt: s['retrievedAt']?.toString() ?? '',
            datasetVersion: s['datasetVersion']?.toString() ?? '',
            note: s['note'] as String? ?? '',
          ),
        );
      }
    }

    final gradeGlossary = <String, String>{};
    final rawGlossary = manifestJson['gradeGlossary'] as Map<dynamic, dynamic>?;
    if (rawGlossary != null) {
      for (final entry in rawGlossary.entries) {
        gradeGlossary[entry.key.toString()] = entry.value.toString();
      }
    }

    return HadithManifest(
      schemaVersion: (manifestJson['schemaVersion'] as num?)?.toInt() ?? 1,
      generatedAt:
          manifestJson['generatedAt'] as String? ??
          DateTime.now().toIso8601String(),
      sources: sources,
      collections: collections,
      attribution: 'محلي من assets/data/hadith/collections.json',
      gradeGlossary: gradeGlossary,
    );
  }

  @override
  Future<HadithArchive> loadCollection(
    String collectionId, {
    required HadithLanguage language,
  }) async {
    if (!kLocalHadithArchiveEnabled) {
      throw StateError(
        'أرشيف الحديث المحلي معطّل؛ لا تُعرض مجموعة «$collectionId» '
        '(${language.code}).',
      );
    }
    final cacheKey = '$collectionId:${language.code}';
    final cached = _archiveCache[cacheKey];
    if (cached != null) return cached;

    final manifest = await loadManifest();
    HadithCollectionRef? ref;
    for (final collection in manifest.collections) {
      if (collection.id == collectionId) {
        ref = collection;
        break;
      }
    }
    if (ref == null || !ref.supports(language)) {
      throw HadeethEncDataException(
        'المجموعة «$collectionId» غير متاحة باللغة ${language.code}.',
      );
    }

    final payload = await rootBundle.loadString(ref.assetFor(language));
    final archive = HadeethEncArchiveDecoder.decode(
      payload,
      collection: ref,
      expectedLanguage: language,
    );
    _archiveCache[cacheKey] = archive;
    return archive;
  }

  Set<HadithLanguage> _setHadithLanguages(List<dynamic>? langs) {
    if (langs == null) return <HadithLanguage>{};
    return langs
        .map((e) => HadithLanguage.fromCode(e.toString()))
        .whereType<HadithLanguage>()
        .toSet();
  }

  Future<Map<String, dynamic>> _loadJson(String path) async {
    final text = await rootBundle.loadString(path);
    return jsonDecode(text) as Map<String, dynamic>;
  }
}
