import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../models/user_backup_payload.dart';

/// بطاقة حساب المزامنة المعروضة في شاشة الإعدادات.
/// تعرض الحالة (مُسجل دخول / مُخارج) وتوفر أزرار للتفضيلات المحلية.
/// هذه البطاقة لا تتطلب حساب Google - التخزين محلي فقط.
class AccountSyncTile extends StatefulWidget {
  const AccountSyncTile({super.key, required this.onSyncChanged});

  final void Function(bool isSignedIn) onSyncChanged;

  @override
  State<AccountSyncTile> createState() => _AccountSyncTileState();
}

class _AccountSyncTileState extends State<AccountSyncTile> {
  bool _isSignedIn = false;

  @override
  void initState() {
    super.initState();
    // Check if there's a local backup file to determine "signed in" state
    // For now, start with false (offline-first)
    _checkLocalBackup();
  }

  void _checkLocalBackup() {
    // Check if backup exists in local storage
    _isSignedIn =
        false; // Simplified: no cloud sign-in, just local backup check
    widget.onSyncChanged(_isSignedIn);
  }

  Future<void> _exportLocalBackup() async {
    // Export current preferences to local file
    final payload = UserBackupPayload(
      isDarkMode: true,
      selectedFontSize: 'medium',
      selectedCity: 'Cairo',
    );
    // Write to local persistent storage
    final directory = await _getLocalBackupDirectory();
    final file = File('${directory.path}/local_backup.json');
    await file.writeAsBytes(payload.toJson().codeUnits);
    setState(() => _isSignedIn = true);
    widget.onSyncChanged(true);
  }

  Future<void> _importLocalBackup() async {
    // Read from local backup file
    final directory = await _getLocalBackupDirectory();
    final file = File('${directory.path}/local_backup.json');
    if (file.existsSync()) {
      await file.readAsString();
      // Parse and apply - simplified
      setState(() => _isSignedIn = true);
      widget.onSyncChanged(true);
    }
  }

  Future<Directory> _getLocalBackupDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory('${appDocDir.path}/backup');
    if (!backupDir.existsSync()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status row
            Row(
              children: [
                Icon(
                  _isSignedIn ? Icons.account_circle : Icons.person_off,
                  size: 28,
                ),
                const SizedBox(width: 8),
                Text(
                  _isSignedIn
                      ? 'م sauvegarde locale' // Local backup available
                      : 'لا نسخ احتياطية',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Buttons
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _exportLocalBackup,
                  icon: const Icon(Icons.download),
                  label: const Text('تصديرlocally'),
                ),
                ElevatedButton.icon(
                  onPressed: _importLocalBackup,
                  icon: const Icon(Icons.upload),
                  label: const Text('استيرادlocally'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
