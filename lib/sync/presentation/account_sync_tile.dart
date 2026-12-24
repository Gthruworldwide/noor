import 'package:material_ui/material_ui.dart';

import '../services/local_backup_service.dart';

/// بطاقة النسخة الاحتياطية المحلية في شاشة الإعدادات.
///
/// اسم سابق `AccountSyncTile`. الآن لا تطلب حسابًا ولا تدّعي تسجيل دخول
/// سحابي؛ تستخدم [LocalBackupService] (نسخة محلية حقيقية دون Google Drive).
class AccountSyncTile extends StatefulWidget {
  const AccountSyncTile({super.key, required this.onSyncChanged});

  final void Function(bool isSignedIn) onSyncChanged;

  @override
  State<AccountSyncTile> createState() => _AccountSyncTileState();
}

class _AccountSyncTileState extends State<AccountSyncTile> {
  bool _hasBackup = false;
  final LocalBackupService _service = LocalBackupService();

  @override
  void initState() {
    super.initState();
    _checkLocalBackup();
  }

  Future<void> _checkLocalBackup() async {
    final has = await _service.hasBackup();
    if (!mounted) return;
    setState(() => _hasBackup = has);
    widget.onSyncChanged(has);
  }

  Future<void> _exportLocalBackup() async {
    try {
      await _service.exportBackup();
      await _checkLocalBackup();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إنشاء نسخة احتياطية محلية')),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر إنشاء النسخة الاحتياطية')),
      );
    }
  }

  Future<void> _importLocalBackup() async {
    try {
      await _service.importBackup();
      await _checkLocalBackup();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تمت الاستعادة من النسخة الاحتياطية')),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا نسخة احتياطية أو ملف غير صالح')),
      );
    }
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
                Icon(_hasBackup ? Icons.backup : Icons.person_off, size: 28),
                const SizedBox(width: 8),
                Text(
                  _hasBackup ? 'نسخة احتياطية محلية متاحة' : 'لا نسخ احتياطية',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'نسخة احتياطية محلية حقيقية؛ لا حساب ولا سحابة. '
              'تشمل التفضيلات، اللغة، آخر موضع قراءة، المفضلة، '
              'وإعدادات الصلاة وسجل التنزيل. ملاحظة: ملفات الصوت نفسها '
              'لا تُضمَّن في النسخة الاحتياطية؛ لا تُعتبر السورة محمّلة '
              'أوفلاين على جهاز آخر إلا إذا كان ملفها الصوتي موجودًا عليه.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            // Buttons
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _exportLocalBackup,
                  icon: const Icon(Icons.download),
                  label: const Text('تصدير محلي'),
                ),
                ElevatedButton.icon(
                  onPressed: _importLocalBackup,
                  icon: const Icon(Icons.upload),
                  label: const Text('استيراد محلي'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
