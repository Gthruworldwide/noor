import 'dart:io' show Directory, File, Platform;

import 'package:path_provider/path_provider.dart';

import '../../core/db.dart';

/// طبقة تخزين واحدة موحّدة لملفات التلاوة MP3 (المرحلة الأولى).
///
/// `DownloadService` يحفظ الملفات في مجلد التطبيق الخاص:
/// `<appDocDir>/recitations/<reciter>/<NNN>.mp3`.
/// هذه الطبقة تعرف المسار الفعلي، الملحق `.mp3`، القارئ، والسورة،
/// وتنفّذ الحجم/الحذف عبر نفس الجذر. لا افتراضات قديمة بامتداد `.noor`.
class RecitationStorageManager {
  /// Subfolder name within app documents directory
  static const String defaultSubfolder = 'recitations';

  /// الملحق الفعلي لملفات التلاوة التي ينشئها `DownloadService`.
  static const String audioExt = '.mp3';

  /// .nomedia file name
  static const String _nomediaFile = '.nomedia';

  /// جذر مجلد التلاوات: `<appDocDir>/recitations/`
  static Future<Directory> recitationsRoot() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    return Directory(
      '${appDocDir.path}${Platform.pathSeparator}$defaultSubfolder',
    );
  }

  /// مجلد قارئ محدد داخل الجذر. `reciterKey` يُنظّف كما في `DownloadService`.
  static Future<Directory> reciterDirectory(
    String reciterKey, {
    Directory? root,
  }) async {
    final base = root ?? await recitationsRoot();
    final safe = sanitizeReciterKey(reciterKey);
    return Directory(
      '${base.path}${Platform.pathSeparator}${safe.isEmpty ? 'reciter' : safe}',
    );
  }

  /// ينظّف معرّف القارئ لاسم مجلد آمن، مطابق `DownloadService`.
  static String sanitizeReciterKey(String reciterKey) {
    final safe = reciterKey.replaceAll(RegExp(r'[^\w\-.]'), '_');
    return safe.isEmpty ? 'reciter' : safe;
  }

  /// اسم ملف السورة كما يستخدمه `DownloadService`: `<NNN>.mp3`.
  static String surahFileName(int surahNumber) =>
      '${surahNumber.toString().padLeft(3, '0')}$audioExt';

  // ---------- init ----------

  /// Initialize default directory with .nomedia file
  static Future<Directory> initializeDefaultDirectory() async {
    final dir = await recitationsRoot();
    if (!dir.existsSync()) await dir.create(recursive: true);
    await _ensureNomedia(dir);
    return dir;
  }

  /// للتوافق مع الاختبارات والإعدادات القديمة.
  ///
  /// ملاحظة دقيقة: المجلد المُعاد **داخل مجلد التطبيق الخاص**
  /// (`<appDocDir>/.NoorRecitations`)؛ وهو **لا يبقى بعد إلغاء التثبيت**
  /// (uninstall). لا ندّعي بقاء أي ملفات بعد إلغاء التثبيت؛ النسخة الاحتياطية
  /// الحقيقية للإعدادات/البيانات تُستخدم عبر `LocalBackupService`. التطبيق
  /// الفعلي للتنزيلات يستخدم جذر `recitations/` أعلاه.
  static Future<Directory> initializeRetainDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${appDocDir.path}${Platform.pathSeparator}.NoorRecitations',
    );
    if (!dir.existsSync()) await dir.create(recursive: true);
    await _ensureNomedia(dir);
    return dir;
  }

  static Future<void> _ensureNomedia(Directory dir) async {
    final nomedia = File('${dir.path}${Platform.pathSeparator}$_nomediaFile');
    if (!nomedia.existsSync()) {
      await nomedia.create(recursive: false);
    }
  }

  /// Check if retain directory has files
  static Future<bool> hasRetainFiles() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${appDocDir.path}${Platform.pathSeparator}.NoorRecitations',
    );
    return _directoryHasFiles(dir);
  }

  static Future<bool> _directoryHasFiles(Directory directory) async {
    if (!directory.existsSync()) return false;
    await for (final e in directory.list()) {
      if (e is File) return true;
    }
    return false;
  }

  // ---------- size ----------

  /// Calculate total size of all `.mp3` recitation files in directory (bytes), recursive.
  static Future<double> calculateTotalSize(Directory directory) async {
    if (!directory.existsSync()) return 0;
    double total = 0;
    await for (final file in directory.list(recursive: true)) {
      if (file is File && file.path.toLowerCase().endsWith(audioExt)) {
        try {
          total += await file.length();
        } catch (_) {}
      }
    }
    return total;
  }

  /// يحسب حجم قارئ محدد فقط. لا تكرار ولا احتساب أي `.mp3` في مجلدات أخرى.
  ///
  /// `directory` جذر `recitations/` أو مجلد القارئ نفسه. يُحتسب `.mp3`
  /// داخل مجلد القارئ المطابق بالاسم المضبوط فقط.
  static Future<double> calculateReaderSize(
    String reciterKey,
    Directory directory,
  ) async {
    final safeKey = sanitizeReciterKey(reciterKey);
    final roots = <Directory>[];

    if (_baseName(directory.path) == safeKey) {
      roots.add(directory);
    } else {
      final child = Directory(
        '${directory.path}${Platform.pathSeparator}$safeKey',
      );
      if (child.existsSync()) roots.add(child);
    }

    if (roots.isEmpty && directory.existsSync()) {
      // بحث دقيق بالاسم الكامل للمجلد، لا تطابق substring.
      await for (final e in directory.list()) {
        if (e is Directory && _baseName(e.path) == safeKey) roots.add(e);
      }
    }

    double total = 0;
    for (final root in roots) {
      total += await _sizeReciterDirectory(root);
    }
    return total;
  }

  /// يحسب `.mp3` داخل مجلد القارئ فقط، recursive داخله، بلا تكرار.
  static Future<double> _sizeReciterDirectory(Directory root) async {
    if (!root.existsSync()) return 0;
    double total = 0;
    await for (final e in root.list(recursive: true)) {
      if (e is File && e.path.toLowerCase().endsWith(audioExt)) {
        try {
          total += await e.length();
        } catch (_) {}
      }
    }
    return total;
  }

  /// عدد ملفات السور `.mp3` داخل مجلد القارئ.
  static Future<int> countSurahsForReader(
    String reciterKey,
    Directory directory,
  ) async {
    final safeKey = sanitizeReciterKey(reciterKey);
    final roots = <Directory>[];
    if (_baseName(directory.path) == safeKey) {
      roots.add(directory);
    } else {
      final child = Directory(
        '${directory.path}${Platform.pathSeparator}$safeKey',
      );
      if (child.existsSync()) roots.add(child);
    }
    var count = 0;
    for (final root in roots) {
      if (!root.existsSync()) continue;
      await for (final e in root.list(recursive: true)) {
        if (e is File && e.path.toLowerCase().endsWith(audioExt)) count++;
      }
    }
    return count;
  }

  // ---------- delete ----------

  /// حذف سورة محددة بدقة. يطابق رقم السورة واسم الملف بالضبط ولا يخلط
  /// بين 1 و10 و11. `DownloadService` يسمّي الملف `<NNN>.mp3`.
  static Future<bool> deleteSurah(
    int surahNumber,
    Directory directory, {
    bool retainMode = false,
  }) async {
    if (!directory.existsSync()) return false;
    final padded = surahNumber.toString().padLeft(3, '0');
    final plain = surahNumber.toString();
    bool deleted = false;

    await for (final entity in directory.list(recursive: true)) {
      if (entity is! File) continue;
      final base = entity.uri.pathSegments.isNotEmpty
          ? entity.uri.pathSegments.last
          : entity.path;
      if (!base.toLowerCase().endsWith(audioExt)) continue;
      final nameNoExt = base.substring(0, base.length - audioExt.length);
      // segment بعد آخر '_' (إن وُجد) أو الاسم كاملًا.
      final segment = nameNoExt.contains('_')
          ? nameNoExt.substring(nameNoExt.lastIndexOf('_') + 1)
          : nameNoExt;
      final matches =
          segment == padded ||
          segment == plain ||
          nameNoExt == padded ||
          nameNoExt == plain;
      if (!matches) continue;
      try {
        await entity.delete();
        deleted = true;
      } catch (_) {}
    }
    return deleted;
  }

  /// Delete all recitations for a specific reader
  static Future<bool> deleteReader(
    String reciterKey,
    Directory directory,
  ) async {
    final safeKey = sanitizeReciterKey(reciterKey);
    final roots = <Directory>[];
    if (_baseName(directory.path) == safeKey) {
      roots.add(directory);
    } else {
      final child = Directory(
        '${directory.path}${Platform.pathSeparator}$safeKey',
      );
      if (child.existsSync()) roots.add(child);
    }
    bool deleted = false;
    for (final root in roots) {
      try {
        await root.delete(recursive: true);
        deleted = true;
      } catch (_) {}
    }
    return deleted;
  }

  /// بعد أي حذف فعلي: تُزال من `AppDatabase` كل سجلات التنزيل التي لم يعد
  /// ملفها القياسي ولا مسارها المحفوظ موجودًا على القرص. بهذا لا تبقى حالة
  /// «مكتمل» في الواجهة بعد حذف الملف، ولا تُعرض تنزيلات وهمية.
  static Future<int> syncDatabaseAfterDeletion(
    AppDatabase db, {
    Directory? root,
  }) async {
    final base = root ?? await recitationsRoot();
    final items = await db.downloads();
    var removed = 0;
    for (final item in items) {
      final reader = await reciterDirectory(item.reciterKey, root: base);
      final canonical = File(
        '${reader.path}${Platform.pathSeparator}${surahFileName(item.surahNumber)}',
      );
      final saved = item.localPath.isNotEmpty ? File(item.localPath) : null;
      final canonicalExists = await canonical.exists();
      final savedExists = saved != null && await saved.exists();
      if (!canonicalExists && !savedExists) {
        await db.deleteDownload(item.id);
        removed++;
      }
    }
    return removed;
  }

  /// Delete all recitations (all files in directory)
  static Future<bool> deleteAll(Directory directory) async {
    bool deleted = false;
    if (directory.existsSync()) {
      await for (final e in directory.list(recursive: true)) {
        if (e is File) {
          try {
            await e.delete();
            deleted = true;
          } catch (_) {}
        }
      }
    }
    return deleted;
  }

  static String _baseName(String path) {
    final norm = path.replaceAll('\\', '/');
    final idx = norm.lastIndexOf('/');
    return idx == -1 ? norm : norm.substring(idx + 1);
  }
}
