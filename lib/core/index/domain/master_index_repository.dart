import 'index_models.dart';

/// عقد الوصول إلى الفهرس الشامل. لا يعرف هذا الملف SQLite ولا assets.
abstract interface class MasterIndexRepository {
  /// الحالة الحالية (مناسبة لـ initialData في StreamBuilder).
  IndexBuildState get state;

  /// تيار تغيّر الحالة: خامل ← بناء ← جاهز/فاشل.
  Stream<IndexBuildState> get states;

  /// ملخص آخر بناء ناجح، أو null إن لم يُبنَ بعد.
  Future<IndexBuildSummary?> summary();

  /// يبني الفهرس إن لم يكن مبنيًا أو إن تغيرت بصمة المصادر.
  Future<void> ensureBuilt();

  /// يفرض إعادة بناء كاملة (يُستدعى من زر «إعادة فهرسة»).
  Future<void> rebuild();

  /// يبحث محليًا فقط؛ لا اتصال خارجي في أي مسار.
  Future<List<SearchHit>> search(IndexSearchRequest request);

  /// يغلق المتجر ويحرر الموارد.
  Future<void> close();
}
