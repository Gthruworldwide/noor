import 'dart:io' show Directory, File;

import 'package:path_provider/path_provider.dart';

/// Manager for smart Quran recitation storage.
/// Handles:
/// - Determining save path (default mode vs retain-after-uninstall mode).
/// - Calculating consumed space in bytes/MB per reader/surah.
/// - Deleting specific surahs or all recitations.
/// - Managing .nomedia files to prevent music player visibility.
class RecitationStorageManager {
  /// Default subfolder name within app documents directory
  static const String _defaultSubfolder = 'recitations';

  /// Subfolder name for retain-after-uninstall mode
  static const String _retainSubfolder = '.NoorRecitations';

  /// Audio file extension recognized by just_audio
  static const String _audioExt = '.noor';

  /// .nomedia file name
  static const String _nomediaFile = '.nomedia';

  /// Get default directory: `<getApplicationDocumentsDirectory()>/recitations/`
  static Future<Directory> get _defaultDirectory async {
    final appDocDir = await getApplicationDocumentsDirectory();
    return Directory('${appDocDir.path}/$_defaultSubfolder');
  }

  /// Get retain directory: shared location for files that survive uninstall
  static Future<Directory> _getRetainDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    return Directory('${appDocDir.path}/$_retainSubfolder');
  }

  /// Initialize default directory with .nomedia file
  static Future<Directory> initializeDefaultDirectory() async {
    final dir = await _defaultDirectory;
    if (!_directoryExists(dir)) {
      await dir.create(recursive: true);
    }
    // Create .nomedia file to hide from music players
    final nomediaPath = '${dir.path}/$_nomediaFile';
    if (!File(nomediaPath).existsSync()) {
      File(nomediaPath).create(recursive: false);
    }
    return dir;
  }

  /// Initialize retain directory
  static Future<Directory> initializeRetainDirectory() async {
    final dir = await _getRetainDirectory();
    if (!_directoryExists(dir)) {
      await dir.create(recursive: true);
    }
    // Create .nomedia inside retain dir too
    final nomediaPath = '${dir.path}/$_nomediaFile';
    if (!File(nomediaPath).existsSync()) {
      File(nomediaPath).create(recursive: false);
    }
    return dir;
  }

  static bool _directoryExists(Directory directory) => directory.existsSync();

  /// Calculate total size of all files in directory (bytes)
  static Future<double> calculateTotalSize(Directory directory) async {
    final files = await directory.list().toList();
    double total = 0;
    for (var file in files) {
      if (file is File) {
        try {
          total += await file.length();
        } catch (_) {
          // ignore unreadable files
        }
      } else if (file is Directory) {
        total += await calculateTotalSize(file);
      }
    }
    return total;
  }

  /// Calculate size for a specific reciter/reader
  static Future<double> calculateReaderSize(
      String reciterKey, Directory directory) async {
    final files = await directory.list().toList();
    double total = 0;
    for (var file in files) {
      if (file is File) {
        final path = file.path;
        // Check if file belongs to this reciter (path contains key or has .noor ext)
        final bool matchesKey = path.contains(reciterKey);
        final bool hasAudioExt = path.endsWith(_audioExt);
        if (matchesKey || hasAudioExt) {
          try {
            total += await file.length();
          } catch (_) {}
        }
      } else if (file is Directory) {
        total += await calculateReaderSize(reciterKey, file);
      }
    }
    return total;
  }

  /// Check if retain directory has files
  static Future<bool> hasRetainFiles() async {
    final dir = await _getRetainDirectory();
    return await _directoryHasFiles(dir);
  }

  static Future<bool> _directoryHasFiles(Directory directory) async {
    final files = await directory.list().toList();
    return files.any((file) => file is File);
  }

  /// Delete a specific surah from the directory
  static Future<bool> deleteSurah(
    int surahNumber,
    Directory directory, {
    bool retainMode = false,
  }) async {
    final files = await directory.list().toList();
    bool deleted = false;

    for (var file in files) {
      if (file is File) {
        final path = file.path;
        // Check if this file matches the surah number
        // Files may be named: surah001.noor or hafsa_surah001.noor
        final bool matchesSurah =
            path.contains('_$surahNumber') ||
                path.contains('surah_$surahNumber') ||
                path.endsWith('_$surahNumber$_audioExt') ||
                path.endsWith(_audioExt) &&
                    _extractSurahNumber(path) == surahNumber;
        if (matchesSurah) {
          try {
            await file.delete();
            deleted = true;
          } catch (_) {}
        }
      } else if (file is Directory) {
        deleted |= await deleteSurah(
          surahNumber,
          file,
          retainMode: retainMode,
        );
      }
    }
    // Try remove empty directory
    try {
      directory.delete();
    } catch (_) {}
    return deleted;
  }

  /// Extract surah number from path as fallback
  static int _extractSurahNumber(String path) {
    // Try to find number in path
    final regExp = RegExp(r'(\d+)');
    final match = regExp.firstMatch(path);
    return match != null ? int.parse(match.group(1)!) : 0;
  }

  /// Delete all recitations for a specific reader
  static Future<bool> deleteReader(String reciterKey, Directory directory) async {
    final files = await directory.list().toList();
    bool deleted = false;

    for (var file in files) {
      if (file is File) {
        final path = file.path;
        if (path.contains(reciterKey)) {
          try {
            await file.delete();
            deleted = true;
          } catch (_) {}
        }
      } else if (file is Directory) {
        deleted |= await deleteReader(reciterKey, file);
      }
    }
    return deleted;
  }

  /// Delete all recitations (all files in directory)
  static Future<bool> deleteAll(Directory directory) async {
    final files = await directory.list().toList();
    bool deleted = false;

    for (var file in files) {
      if (file is File) {
        try {
          await file.delete();
          deleted = true;
        } catch (_) {}
      } else if (file is Directory) {
        deleted |= await deleteAll(file);
      }
    }
    // Try remove the directory itself (now empty)
    try {
      directory.delete();
    } catch (_) {}
    return deleted;
  }
}
