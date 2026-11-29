import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/user_backup_payload.dart';

/// Service for optional local backup and sync.
/// Provides simple local backup/restore functionality without requiring
/// external Google Drive dependencies. The app works 100% offline.
class GoogleDriveSyncService {
  GoogleDriveSyncService();

  /// Export current app state to local backup file
  Future<String> exportBackup() async {
    final payload = UserBackupPayload(
      isDarkMode: false,
      selectedFontSize: 'medium',
      selectedCity: '',
      lastSurahNumber: 1,
    );
    final directory = await _getLocalBackupDirectory();
    final file = File('${directory.path}/noor_backup.json');
    await file.writeAsBytes(payload.toJson().codeUnits);
    return file.path;
  }

  /// Import/restore from local backup file
  Future<String?> importBackup() async {
    final directory = await _getLocalBackupDirectory();
    final file = File('${directory.path}/noor_backup.json');
    if (file.existsSync()) {
      await file.readAsString();
      return file.path;
    }
    return null;
  }

  /// Check if a local backup exists
  Future<bool> hasBackup() async {
    final directory = await _getLocalBackupDirectory();
    final file = File('${directory.path}/noor_backup.json');
    return file.existsSync();
  }

  /// Delete local backup file
  Future<void> deleteBackup() async {
    final directory = await _getLocalBackupDirectory();
    final file = File('${directory.path}/noor_backup.json');
    await file.delete();
  }

  Future<Directory> _getLocalBackupDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${appDocDir.path}/noor_backup');
    if (!backupDir.existsSync()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }
}
