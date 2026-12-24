import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'arabic.dart';
import 'download_diagnostics.dart';
import 'models.dart';
import 'quranenc_models.dart';

/// قاعدة بيانات محلية واحدة لكل شيء: القرآن، الأحاديث، التحميلات، والإعدادات الخفيفة.
/// كل البيانات تُخزَّن على الجهاز؛ لا يوجد أي سيرفر خاص بالتطبيق.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  static bool _ffiInitialized = false;

  static void _ensureDesktopDatabaseFactory() {
    if (_ffiInitialized) return;
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _ffiInitialized = true;
  }

  Future<Database> get db async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;
    _ensureDesktopDatabaseFactory();
    final dir = await getApplicationDocumentsDirectory();
    final opened = await openDatabase(
      '${dir.path}/noor.db',
      version: 3,
      onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: _create,
      onUpgrade: _upgrade,
    );
    _db = opened;
    return opened;
  }

  Future<void> _create(Database d, int version) async {
    final b = d.batch();
    b.execute('''
      CREATE TABLE surahs (
        number INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        english_name TEXT,
        ayah_count INTEGER,
        revelation_type TEXT
      )
    ''');
    b.execute('''
      CREATE TABLE ayahs (
        surah_number INTEGER NOT NULL,
        number_in_surah INTEGER NOT NULL,
        text TEXT NOT NULL,
        page INTEGER,
        juz INTEGER,
        search_text TEXT NOT NULL,
        PRIMARY KEY (surah_number, number_in_surah)
      )
    ''');
    b.execute('CREATE INDEX idx_ayah_search ON ayahs(search_text)');
    b.execute('''
      CREATE TABLE hadith_books (
        key TEXT PRIMARY KEY,
        name TEXT,
        edition TEXT,
        downloaded_at INTEGER
      )
    ''');
    b.execute('''
      CREATE TABLE hadiths (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_key TEXT NOT NULL,
        section_id INTEGER,
        section_name TEXT,
        hadith_number INTEGER NOT NULL,
        arabic_number INTEGER,
        text TEXT NOT NULL,
        grades TEXT,
        reference_book INTEGER,
        reference_hadith INTEGER,
        search_text TEXT NOT NULL,
        UNIQUE (book_key, hadith_number)
      )
    ''');
    b.execute('CREATE INDEX idx_hadith_search ON hadiths(search_text)');
    b.execute('CREATE INDEX idx_hadith_book ON hadiths(book_key, section_id)');
    b.execute('''
      CREATE TABLE downloads (
        id TEXT PRIMARY KEY,
        reciter_key TEXT NOT NULL,
        moshaf_id INTEGER NOT NULL,
        reciter_name TEXT,
        surah_number INTEGER NOT NULL,
        url TEXT NOT NULL,
        local_path TEXT,
        bytes INTEGER DEFAULT 0,
        progress REAL DEFAULT 0,
        status TEXT NOT NULL,
        error TEXT,
        UNIQUE (reciter_key, moshaf_id, surah_number)
      )
    ''');
    b.execute('''
      CREATE TABLE favorites (
        kind TEXT NOT NULL,
        ref_key TEXT NOT NULL,
        created_at INTEGER,
        PRIMARY KEY (kind, ref_key)
      )
    ''');
    b.execute('CREATE TABLE kv (key TEXT PRIMARY KEY, value TEXT)');
    b.execute(_hadithCollectionsDdl);
    b.execute(_hadithSourcesDdl);
    b.execute(_quranTranslationsDdl);
    b.execute(_quranTranslationAyahsDdl);
    b.execute(_quranTranslationAyahIndexDdl);
    await b.commit(noResult: true);
    await _createDiagnostics(d);
  }

  Future<void> _upgrade(Database d, int oldVersion, int newVersion) async {
    if (oldVersion < 2) await _createDiagnostics(d);
    if (oldVersion < 3) {
      await d.execute(_quranTranslationsDdl);
      await d.execute(_quranTranslationAyahsDdl);
      await d.execute(_quranTranslationAyahIndexDdl);
    }
  }

  Future<void> _createDiagnostics(Database d) async {
    await d.execute('''
      CREATE TABLE IF NOT EXISTS download_diagnostics (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        task_id TEXT NOT NULL,
        at_ms INTEGER NOT NULL,
        status TEXT NOT NULL,
        exception_type TEXT,
        http_code INTEGER,
        url TEXT NOT NULL,
        location TEXT,
        detail TEXT NOT NULL
      )
    ''');
  }

  // ---------- kv ----------
  Future<String?> getKv(String key) async {
    final rows = await (await db).query(
      'kv',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setKv(String key, String value) async {
    await (await db).insert('kv', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------- القرآن ----------
  Future<bool> isQuranCached() async => (await getKv('quran_cached')) == '1';

  Future<void> saveQuran(List<Surah> surahs, List<Ayah> ayahs) async {
    final d = await db;
    await d.transaction((txn) async {
      final b = txn.batch();
      for (final s in surahs) {
        b.insert(
          'surahs',
          s.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await b.commit(noResult: true);

      final b2 = txn.batch();
      for (final a in ayahs) {
        b2.insert(
          'ayahs',
          a.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await b2.commit(noResult: true);
    });
    await setKv('quran_cached', '1');
  }

  Future<List<Surah>> surahs() async {
    final rows = await (await db).query('surahs', orderBy: 'number ASC');
    return rows.map(Surah.fromMap).toList();
  }

  Future<List<Ayah>> ayahsOf(int surahNumber) async {
    final rows = await (await db).query(
      'ayahs',
      where: 'surah_number = ?',
      whereArgs: [surahNumber],
      orderBy: 'number_in_surah ASC',
    );
    return rows.map(Ayah.fromMap).toList();
  }

  Future<Ayah?> ayahBy(int surah, int ayah) async {
    final rows = await (await db).query(
      'ayahs',
      where: 'surah_number = ? AND number_in_surah = ?',
      whereArgs: [surah, ayah],
      limit: 1,
    );
    return rows.isEmpty ? null : Ayah.fromMap(rows.first);
  }

  // ---------- ترجمة QuranEnc.com ----------
  /// يحفظ بيانات النسخة الوصفية وآيات الترجمة حرفيًا في معاملة واحدة.
  ///
  /// `version` و`translation_key` جزء من المفتاح/الوصف؛ إعادة الحفظ بنسخة
  /// أحدث تستبدل بيانات النسخة القديمة لنفس المفتاح وتحدّث رقم الإصدار.
  Future<void> saveQuranEncTranslation(
    QuranEncTranslationInfo info,
    List<QuranEncAyah> ayahs,
  ) async {
    if (!info.isDocumented) {
      throw ArgumentError('QuranEnc translation metadata is incomplete');
    }
    for (final ayah in ayahs) {
      if (ayah.translationKey != info.translationKey) {
        throw ArgumentError(
          'ayah ${ayah.reference} belongs to ${ayah.translationKey}, '
          'expected ${info.translationKey}',
        );
      }
    }
    final d = await db;
    await d.transaction((txn) async {
      await txn.insert(
        'quran_translations',
        info.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'quran_translation_ayahs',
        where: 'translation_key = ?',
        whereArgs: [info.translationKey],
      );
      const chunkSize = 500;
      for (var start = 0; start < ayahs.length; start += chunkSize) {
        final end = start + chunkSize < ayahs.length
            ? start + chunkSize
            : ayahs.length;
        final batch = txn.batch();
        for (var i = start; i < end; i++) {
          batch.insert(
            'quran_translation_ayahs',
            ayahs[i].toRow(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      }
      await txn.insert('kv', <String, Object?>{
        'key': 'quranenc_version_${info.translationKey}',
        'value': info.version,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<String?> savedQuranEncVersion(String translationKey) =>
      getKv('quranenc_version_$translationKey');

  Future<QuranEncTranslationInfo?> quranEncTranslation(
    String translationKey,
  ) async {
    final rows = await (await db).query(
      'quran_translations',
      where: 'translation_key = ?',
      whereArgs: [translationKey],
      limit: 1,
    );
    return rows.isEmpty ? null : QuranEncTranslationInfo.fromMap(rows.first);
  }

  Future<QuranEncAyah?> quranEncAyah(
    String translationKey,
    int surahNumber,
    int numberInSurah,
  ) async {
    final rows = await (await db).query(
      'quran_translation_ayahs',
      where: 'translation_key = ? AND surah_number = ? AND number_in_surah = ?',
      whereArgs: [translationKey, surahNumber, numberInSurah],
      limit: 1,
    );
    return rows.isEmpty ? null : QuranEncAyah.fromRow(rows.first);
  }

  Future<List<QuranEncAyah>> quranEncAyahs(
    String translationKey, {
    int? surahNumber,
  }) async {
    final where = surahNumber == null
        ? 'translation_key = ?'
        : 'translation_key = ? AND surah_number = ?';
    final args = surahNumber == null
        ? <Object?>[translationKey]
        : <Object?>[translationKey, surahNumber];
    final rows = await (await db).query(
      'quran_translation_ayahs',
      where: where,
      whereArgs: args,
      orderBy: 'surah_number ASC, number_in_surah ASC',
    );
    return rows.map(QuranEncAyah.fromRow).toList();
  }

  Future<int> quranEncAyahCount(String translationKey) async {
    final rows = await (await db).rawQuery(
      'SELECT COUNT(*) AS c FROM quran_translation_ayahs '
      'WHERE translation_key = ?',
      [translationKey],
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  Future<Hadith?> hadithBy(String bookKey, int hadithNumber) async {
    final rows = await (await db).query(
      'hadiths',
      where: 'book_key = ? AND hadith_number = ?',
      whereArgs: [bookKey, hadithNumber],
      limit: 1,
    );
    return rows.isEmpty ? null : Hadith.fromMap(rows.first);
  }

  Future<List<Map<String, Object?>>> searchAyahs(
    String query, {
    int limit = 60,
  }) async {
    final q = ArabicText.normalize(query);
    if (q.isEmpty) return const [];
    return (await db).query(
      'ayahs',
      where: 'search_text LIKE ?',
      whereArgs: ['%$q%'],
      orderBy: 'surah_number ASC, number_in_surah ASC',
      limit: limit,
    );
  }

  // ---------- الأحاديث ----------
  Future<bool> isBookCached(String key) async {
    final rows = await (await db).query(
      'hadith_books',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<List<String>> cachedBookKeys() async {
    final rows = await (await db).query('hadith_books', orderBy: 'name ASC');
    return rows.map((r) => r['key'] as String).toList();
  }

  Future<void> saveHadiths(
    String bookKey,
    String bookName,
    String edition,
    List<Hadith> hadiths,
  ) async {
    final d = await db;
    await d.transaction((txn) async {
      final b = txn.batch();
      for (final h in hadiths) {
        b.insert(
          'hadiths',
          h.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await b.commit(noResult: true);
      await txn.insert('hadith_books', {
        'key': bookKey,
        'name': bookName,
        'edition': edition,
        'downloaded_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<Hadith>> hadithsOf(String bookKey, {int? sectionId}) async {
    final where = sectionId == null
        ? 'book_key = ?'
        : 'book_key = ? AND section_id = ?';
    final args = sectionId == null ? [bookKey] : [bookKey, sectionId];
    final rows = await (await db).query(
      'hadiths',
      where: where,
      whereArgs: args,
      orderBy: 'hadith_number ASC',
    );
    return rows.map(Hadith.fromMap).toList();
  }

  Future<List<Map<String, Object?>>> searchHadiths(
    String query, {
    int limit = 80,
  }) async {
    final q = ArabicText.normalize(query);
    if (q.isEmpty) return const [];
    return (await db).query(
      'hadiths',
      where: 'search_text LIKE ?',
      whereArgs: ['%$q%'],
      limit: limit,
    );
  }

  // ---------- التحميلات ----------
  Future<List<DownloadItem>> downloads({
    String? reciterKey,
    int? moshafId,
  }) async {
    final conditions = <String>[];
    final args = <Object?>[];
    if (reciterKey != null) {
      conditions.add('reciter_key = ?');
      args.add(reciterKey);
    }
    if (moshafId != null) {
      conditions.add('moshaf_id = ?');
      args.add(moshafId);
    }
    final rows = await (await db).query(
      'downloads',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'surah_number ASC',
    );
    return rows.map(DownloadItem.fromMap).toList();
  }

  Future<void> saveDownload(DownloadItem item) async {
    await (await db).insert(
      'downloads',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveDownloads(List<DownloadItem> items) async {
    final d = await db;
    await d.transaction((txn) async {
      final b = txn.batch();
      for (final i in items) {
        b.insert(
          'downloads',
          i.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await b.commit(noResult: true);
    });
  }

  Future<void> deleteDownloads(String reciterKey, int moshafId) async {
    await (await db).delete(
      'downloads',
      where: 'reciter_key = ? AND moshaf_id = ?',
      whereArgs: [reciterKey, moshafId],
    );
  }

  /// P1: حذف سجل تنزيل واحد فقط بمعرّفه، دون مسح القارئ/المصحف كاملًا.
  Future<void> deleteDownload(String id) async {
    await (await db).delete('downloads', where: 'id = ?', whereArgs: [id]);
  }

  /// بدء دفعة جديدة يمسح حالات الفشل القديمة حتى لا تظهر في الإشعار النهائي.
  Future<void> clearFailedDownloads() async {
    await (await db).delete(
      'downloads',
      where: 'status = ?',
      whereArgs: [DownloadStatus.failed.name],
    );
  }

  /// السجل التشخيصي يبقى بعد حذف مهمة لأنه لا يحتوي بيانات شخصية.
  Future<void> saveDownloadDiagnostic(DownloadDiagnostic value) async {
    await (await db).insert('download_diagnostics', value.toMap());
  }

  Future<List<DownloadDiagnostic>> downloadDiagnostics({
    String? taskId,
    int limit = 200,
  }) async {
    final rows = await (await db).query(
      'download_diagnostics',
      where: taskId == null ? null : 'task_id = ?',
      whereArgs: taskId == null ? null : [taskId],
      orderBy: 'at_ms DESC, id DESC',
      limit: limit,
    );
    return rows.map(DownloadDiagnostic.fromMap).toList();
  }

  Future<void> clearDownloadDiagnostics() async {
    await (await db).delete('download_diagnostics');
  }

  // ---------- المفضلة ----------
  Future<bool> isFavorite(String kind, String refKey) async {
    final rows = await (await db).query(
      'favorites',
      where: 'kind = ? AND ref_key = ?',
      whereArgs: [kind, refKey],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> toggleFavorite(String kind, String refKey) async {
    final d = await db;
    if (await isFavorite(kind, refKey)) {
      await d.delete(
        'favorites',
        where: 'kind = ? AND ref_key = ?',
        whereArgs: [kind, refKey],
      );
    } else {
      await d.insert('favorites', {
        'kind': kind,
        'ref_key': refKey,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Future<void> clearFavorites(String kind) async {
    await (await db).delete('favorites', where: 'kind = ?', whereArgs: [kind]);
  }

  Future<List<String>> favorites(String kind) async {
    final rows = await (await db).query(
      'favorites',
      where: 'kind = ?',
      whereArgs: [kind],
      orderBy: 'created_at DESC',
    );
    return rows.map((r) => r['ref_key'] as String).toList();
  }

  /// استعادة ذرّية لبيانات المستخدم القادمة من نسخة احتياطية.
  ///
  /// تُجرى إعادة كتابة المفضلة (Quran) واستبدال سجل التنزيلات داخل معاملة
  /// SQLite واحدة؛ أي خطأ داخل المعاملة يلغي كل التغييرات ولا يترك نصف استعادة.
  Future<void> restoreUserData({
    required List<String> favoriteSurahs,
    List<DownloadItem>? downloads,
  }) async {
    final d = await db;
    await d.transaction((txn) async {
      final b = txn.batch();
      b.delete('favorites', where: 'kind = ?', whereArgs: const ['quran']);
      final now = DateTime.now().millisecondsSinceEpoch;
      for (var i = 0; i < favoriteSurahs.length; i++) {
        b.insert('favorites', <String, Object?>{
          'kind': 'quran',
          'ref_key': favoriteSurahs[i],
          'created_at': now - i,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (downloads != null) {
        b.delete('downloads');
        for (final item in downloads) {
          b.insert(
            'downloads',
            item.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await b.commit(noResult: true);
    });
  }

  /// P1: حفظ أرشيف الحديث محميّ من الكتابة في جداول غير منشأة.
  ///
  /// `hadith_collections`/`hadith_sources` تُنشأ صراحةً في `_create`، ونُنشئها
  /// أيضًا بـ`CREATE TABLE IF NOT EXISTS` هنا احتياطًا لقواعد أُنشئت سابقًا
  /// بإصدار أقدم، فلا يرمي SQLite خطأ "no such table".
  Future<void> saveHadithArchive() async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.execute(_hadithCollectionsDdl);
      await txn.execute(_hadithSourcesDdl);
      // Save hadiths collection metadata
      await txn.insert('hadith_collections', {
        'schema_version': '1',
        'language_code': 'ar',
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      // Save source info
      await txn.insert('hadith_sources', {
        'id': 'default',
        'name': 'محفوظات الأحاديث',
        'url': '',
      });
    });
  }
}

const String _hadithCollectionsDdl = '''
  CREATE TABLE IF NOT EXISTS hadith_collections (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    schema_version TEXT NOT NULL,
    language_code TEXT NOT NULL,
    created_at INTEGER NOT NULL
  )
''';

const String _hadithSourcesDdl = '''
  CREATE TABLE IF NOT EXISTS hadith_sources (
    id TEXT PRIMARY KEY,
    name TEXT,
    url TEXT
  )
''';

const String _quranTranslationsDdl = '''
  CREATE TABLE IF NOT EXISTS quran_translations (
    translation_key TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    version TEXT NOT NULL,
    description TEXT,
    translator_name TEXT,
    language_code TEXT,
    direction TEXT,
    last_update INTEGER,
    audio_path TEXT,
    fetched_at TEXT,
    ayah_count INTEGER DEFAULT 0,
    source_name TEXT NOT NULL,
    source_url TEXT NOT NULL
  )
''';

const String _quranTranslationAyahsDdl = '''
  CREATE TABLE IF NOT EXISTS quran_translation_ayahs (
    translation_key TEXT NOT NULL,
    surah_number INTEGER NOT NULL,
    number_in_surah INTEGER NOT NULL,
    text TEXT NOT NULL,
    search_text TEXT NOT NULL,
    footnotes TEXT,
    arabic_text TEXT,
    PRIMARY KEY (translation_key, surah_number, number_in_surah)
  )
''';

const String _quranTranslationAyahIndexDdl = '''
  CREATE INDEX IF NOT EXISTS idx_quranenc_translation_ayah
  ON quran_translation_ayahs(translation_key, surah_number, number_in_surah)
''';
