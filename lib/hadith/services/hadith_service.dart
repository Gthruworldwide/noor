/// خدمة مكتبة الحديث المحلية المخزَّنة على الجهاز.
///
/// تعمل دون إنترنت بالكامل، تُحمَّل من ملفات assets/data/hadith/.
/// لا ترسل أي طلبات شبكة أبدًا.
library;
import '../data/hadith_repository.dart';
import '../data/hadith_repository_impl.dart';
import '../models/hadith_manifest.dart';
import '../models/hadith_archive.dart';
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
  }) async =>
      await _repo.loadCollection(collectionId, language: language);

  ///يحمَّل كل الكتب المتاحة بلغة محددة.
  Future<List<HadithCollectionRef>> availableCollections(
      HadithLanguage language) async {
    final manifest = await loadManifest();
    return manifest.collectionsFor(language);
  }

  /// يتحقق مما إذا كان كتابًا مُحمَّلًا بالفعل على الجهاز.
  Future<bool> isCached(String collectionId) async {
    final manifest = await loadManifest();
    return manifest.collections.any(
      (col) => col.id == collectionId && col.chapterCount > 0,
    );
  }
}