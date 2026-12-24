/// خدمة مكتبة الحديث المحلية المخزَّنة على الجهاز.
///
/// تعمل دون إنترنت بالكامل، تُحمَّل من ملفات assets/data/hadith/.
/// لا ترسل أي طلبات شبكة أبدًا.
library;

import '../../core/arabic.dart';
import '../data/hadeethenc_archive_decoder.dart';
import '../data/hadith_repository.dart';
import '../data/hadith_repository_impl.dart';
import '../models/hadith_manifest.dart';
import '../models/hadith_archive.dart';
import '../models/hadith_chapter.dart';
import '../models/hadith_entry.dart';
import '../models/hadith_collection_ref.dart';

class HadithService {
  HadithService() : _repo = HadithRepositoryImpl() as HadithRepository;

  final HadithRepository _repo;

  /// بيان المصادر والكتب المتاحة دون أي اتصال.
  Future<HadithManifest> loadManifest() async => await _repo.loadManifest();

  /// يحمَّل كتابًا فرعيًا بلغة محددة؛ يرفض الخلط بين اللغات.
  Future<HadithArchive> loadCollection(
    String collectionId, {
    required HadithLanguage language,
  }) async => await _repo.loadCollection(collectionId, language: language);

  /// يحمَّل كل الكتب المتاحة بلغة محددة.
  Future<List<HadithCollectionRef>> availableCollections(
    HadithLanguage language,
  ) async {
    final manifest = await loadManifest();
    return manifest.collectionsFor(language);
  }

  /// يعيد بيانات مجموعة واحدة من البيان، أو null إن لم تكن موثّقة.
  Future<HadithCollectionRef?> collection(
    String collectionId, {
    required HadithLanguage language,
  }) async {
    final collections = await availableCollections(language);
    for (final collection in collections) {
      if (collection.id == collectionId) return collection;
    }
    return null;
  }

  /// بحث نصي محلي في الأرشيف المحفوظ؛ يعيد النصوص الأصلية بلا تعديل.
  ///
  /// المطابقة على نسخة مطبَّعة للفهرسة فقط، والعرض يبقى `hadith.text` حرفيًا.
  Future<List<HadithEntry>> search(
    String query, {
    required HadithLanguage language,
    String collectionId = HadeethEncArchiveDecoder.sourceId,
    int limit = 40,
  }) async {
    final normalized = ArabicText.normalize(query).trim();
    if (normalized.isEmpty) return const [];
    final archive = await loadCollection(collectionId, language: language);
    final hits = <HadithEntry>[];
    for (final chapter in archive.collection.chapters) {
      for (final hadith in chapter.hadiths) {
        if (ArabicText.normalize(hadith.text).contains(normalized)) {
          hits.add(hadith);
          if (hits.length >= limit) return hits;
        }
      }
    }
    return hits;
  }

  /// يتحقق مما إذا كان كتابًا مُحمَّلًا بالفعل على الجهاز.
  Future<bool> isCached(String collectionId) async {
    final manifest = await loadManifest();
    return manifest.collections.any(
      (col) => col.id == collectionId && col.chapterCount > 0,
    );
  }

  /// يفلتر الأبواب باستخدام المعرّف الرقمي للتصنيف (`sectionId`) بدل مقارنة
  /// النصوص، فتبقى الفلترة صحيحة بالعربية والإنجليزية على السواء.
  List<HadithChapter> filterBySection(
    Iterable<HadithChapter> chapters, {
    int? sectionId,
  }) {
    if (sectionId == null) return List<HadithChapter>.unmodifiable(chapters);
    return [
      for (final chapter in chapters)
        if (chapter.number == sectionId) chapter,
    ];
  }
}
