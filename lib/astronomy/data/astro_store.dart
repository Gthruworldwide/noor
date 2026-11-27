/// تخزين مؤقت خفيف للحسابات الفلكية. الواجهة مجرّدة حتى نختبر Repository
/// بلا SQLite، والتنفيذ الحقيقي يستخدم جدول kv الموجود في قاعدة نور.
library;

import '../../core/db.dart';

abstract class AstroStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class InMemoryAstroStore implements AstroStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

class DbAstroStore implements AstroStore {
  DbAstroStore({required this.db});

  final AppDatabase db;

  @override
  Future<String?> read(String key) async => db.getKv(key);

  @override
  Future<void> write(String key, String value) async => db.setKv(key, value);
}
