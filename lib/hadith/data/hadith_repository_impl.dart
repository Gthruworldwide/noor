import 'dart:convert';
import 'dart:io';


import 'package:noor/hadith/data/hadith_repository.dart';
import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/models/hadith_chapter.dart';
import 'package:noor/hadith/models/hadith_collection.dart';
import 'package:noor/hadith/models/hadith_source.dart';
import 'package:noor/hadith/models/hadith_collection_ref.dart';
import 'package:noor/hadith/models/hadith_archive.dart';
import 'package:noor/hadith/models/hadith_manifest.dart';
import 'package:noor/core/db.dart';

class HadithRepositoryImpl implements HadithRepository {
  HadithRepositoryImpl({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  final AppDatabase _db;

  @override
  Future<HadithManifest> loadManifest() async {
    // Load collections.json from assets
    final manifestJson = await _loadJson('assets/data/hadith/collections.json');
    final sources = <HadithSource>[];
    final collections = <HadithCollectionRef>[];
    final gradeGlossary = <String, String>{};

    // Parse sources
    final rawSources = manifestJson['sources'] as List<dynamic>?;
    if (rawSources != null) {
      for (final raw in rawSources) {
        final s = raw as Map<String, dynamic>;
        final source = HadithSource(
          id: s['id'] as String,
          name: s['name'] as String,
          url: s['url'] as String,
          datasetUrl: s['datasetUrl']?.toString() ?? '',
          retrievedAt: s['retrievedAt']?.toString() ?? '',
          datasetVersion: s['datasetVersion']?.toString() ?? '',
          note: s['note'] as String? ?? '',
        );
        sources.add(source);
      }
    }

    // Parse collections
    final rawCollections = manifestJson['collections'] as List<dynamic>?;

    if (rawCollections != null) {
      for (final raw in rawCollections) {
        final c = raw as Map<String, dynamic>;
        final languages = _setHadithLanguages(c['languages'] as List<dynamic>?);
        final collection = HadithCollectionRef(
          id: c['id'] as String,
          sourceId: c['sourceId']?.toString() ?? (c['id'] as String),
          titleAr: c['titleAr'] as String,
          titleEn: c['titleEn'] as String,
          hadithCount: (c['hadithCount'] as num?)?.toInt() ?? 0,
          chapterCount: (c['chapterCount'] as num?)?.toInt() ?? 0,
          languages: languages,
          arAsset: c['arAsset'] as String,
          enAsset: c['enAsset'] as String,
        );
        collections.add(collection);
      }
    }

    // Parse grade glossary
    final rawGlossary = manifestJson['gradeGlossary'] as Map<dynamic, dynamic>?;
    if (rawGlossary != null) {
      for (final entry in rawGlossary.entries) {
        gradeGlossary[entry.key.toString()] = entry.value.toString();
      }
    }

    return HadithManifest(
      schemaVersion: (manifestJson['schemaVersion'] as num?)?.toInt() ?? 1,
      generatedAt: manifestJson['generatedAt'] as String? ?? DateTime.now().toIso8601String(),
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
    // Load the specific collection JSON file
    final collectionJson = await _loadJson('assets/data/hadith/${language.code}/$collectionId.json');

    final source = HadithSource(
      id: collectionJson['sourceId'] as String,
      name: (collectionJson['collectionTitle'] as String?) ?? collectionId,
      url: (collectionJson['url'] as String?) ?? '',
      datasetUrl: '',
      retrievedAt: DateTime.now().toIso8601String(),
      datasetVersion: '',
      note: '',
    );

    final chapters = <HadithChapter>[];
    final rawChapters = collectionJson['chapters'] as List<dynamic>?;
    if (rawChapters != null) {
      for (final rawChapter in rawChapters) {
        final chapter = rawChapter as Map<String, dynamic>;
        final chapterNumber = (chapter['number'] as num?)?.toInt() ?? 0;
        final chapterTitleAr = chapter['titleAr'] as String?;

        final hadiths = <HadithEntry>[];
        final rawHadiths = chapter['hadiths'] as List<dynamic>?;
        if (rawHadiths != null) {
          for (final rawHadith in rawHadiths) {
            final hadith = rawHadith as Map<String, dynamic>;
            final hadithNumber = (hadith['number'] as num?)?.toInt() ?? 0;
            final text = hadith['textAr'] as String?;
            final narrator = hadith['narrator'] as String?;
            final gradeMap = hadith['grade'] as Map<String, dynamic>?;
            final grade = gradeMap != null
                ? HadithGrade(
                    label: gradeMap['label'] as String? ?? '',
                    gradedBy: gradeMap['gradedBy'] as String? ?? '',
                    sourceName: gradeMap['sourceName'] as String? ?? '',
                    sourceUrl: gradeMap['sourceUrl'] as String? ?? '',
                    sourceLabel: gradeMap['sourceLabel'] as String? ?? '',
                  )
                : null;

            hadiths.add(HadithEntry(
              collectionId: collectionId,
              chapterNumber: chapterNumber,
              chapterTitle: chapterTitleAr ?? '',
              number: hadithNumber,
              text: text ?? '',
              language: language,
              sourceUrl: source.url,
              arabicNumber: hadith['arabicNumber'] as String?,
              narrator: narrator,
              grade: grade,
            ));
          }
        }

        chapters.add(HadithChapter(
          number: chapterNumber,
          title: chapterTitleAr ?? '',
          hadiths: hadiths,
        ));
      }
    }

    final archive = HadithArchive(
      schemaVersion: (collectionJson['schemaVersion'] as num?)?.toInt() ?? 1,
      language: language,
      source: source,
      collection: HadithCollection(
        id: collectionId,
        title: collectionJson['collectionTitle'] as String? ?? collectionId,
        titleAr: collectionJson['collectionTitle'] as String? ?? collectionId,
        author: '',
        sourceUrl: source.url,
        chapters: chapters,
        language: language,
        editionCode: '',
        note: '',
      ),
    );

    // Save to DB for offline future access
    await _db.saveHadithArchive();

    return archive;
  }

  Set<HadithLanguage> _setHadithLanguages(List<dynamic>? langs) {
    if (langs == null) return <HadithLanguage>{};
    return langs.map((e) => HadithLanguage.fromCode(e.toString())).whereType<HadithLanguage>().toSet();
  }

  Future<Map<String, dynamic>> _loadJson(String path) async {
    final bytes = await File(path).readAsBytes();
    final utf8Decoder = Utf8Decoder();
    final text = utf8Decoder.convert(bytes);
    return jsonDecode(text) as Map<String, dynamic>;
  }
}



