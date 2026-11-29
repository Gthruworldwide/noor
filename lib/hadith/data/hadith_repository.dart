/// عقد قراءة مكتبة الحديث من ملفات محلية فقط.
library;

import '../models/hadith_entry.dart';
import '../models/hadith_archive.dart';
import '../models/hadith_manifest.dart';

abstract interface class HadithRepository {
  /// بيان المصادر والكتب المتاحة دون أي اتصال.
  Future<HadithManifest> loadManifest();

  /// يحمّل كتابًا فرعيًا بلغة محددة؛ يرفض الخلط بين اللغات.
  Future<HadithArchive> loadCollection(
    String collectionId, {
    required HadithLanguage language,
  });
}
