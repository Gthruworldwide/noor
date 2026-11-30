import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/db.dart';
import '../services/recitation_storage_manager.dart';

/// Screen for managing recitation storage (المرحلة الأولى — تخزين موحّد).
///
/// يعرض إجمالي المساحة وحجم كل قارئ، عدد السور `.mp3`، وإجراءات الحذف،
/// من جذر `recitations/<reciter>/<NNN>.mp3` نفسه الذي يستخدمه `DownloadService`.
class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key, required this.onDeleteConfirmed});

  final void Function(String action) onDeleteConfirmed;

  @override
  State<StorageManagementScreen> createState() =>
      _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  double _totalSizeBytes = 0;
  final Map<String, double> _readerSizes = {};
  final Map<String, int> _readerSurahs = {};
  List<String> _readers = [];
  bool _isLoading = true;
  Directory? _root;

  @override
  void initState() {
    super.initState();
    _loadStorageInfo();
  }

  Future<void> _loadStorageInfo() async {
    final root = await RecitationStorageManager.initializeDefaultDirectory();
    _root = root;

    // إجمالي المساحة من جذر التلاوات الفعلي فقط، بلا مجلدات إضافية مضاعفة.
    final totalBytes = await RecitationStorageManager.calculateTotalSize(root);

    // قراءة مجلدات القراء الفعلية داخل الجذر.
    final readersSet = <String>{};
    await for (final entity in root.list()) {
      if (entity is Directory) {
        readersSet.add(_baseName(entity.path));
      }
    }

    final sizes = <String, double>{};
    final surahs = <String, int>{};
    for (final reciter in readersSet) {
      sizes[reciter] = await RecitationStorageManager.calculateReaderSize(
        reciter,
        root,
      );
      surahs[reciter] = await RecitationStorageManager.countSurahsForReader(
        reciter,
        root,
      );
    }

    if (!mounted) return;
    setState(() {
      _totalSizeBytes = totalBytes;
      _readerSizes
        ..clear()
        ..addAll(sizes);
      _readerSurahs
        ..clear()
        ..addAll(surahs);
      _readers = readersSet.toList()..sort();
      _isLoading = false;
    });
  }

  /// Show confirmation dialog for delete action
  void _showDeleteConfirmation(String action) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: Text('Are you sure you want to: $action?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              unawaited(_deleteAllAndRefresh(action));
            },
            child: const Text('Yes', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAllAndRefresh(String action) async {
    final root = _root;
    if (root != null) {
      await RecitationStorageManager.deleteAll(root);
      await RecitationStorageManager.syncDatabaseAfterDeletion(
        AppDatabase.instance,
        root: root,
      );
    }
    // يُبلَّغ المالك بعد اكتمال الحذف ومزامنة قاعدة البيانات فعليًا.
    widget.onDeleteConfirmed(action);
    if (!mounted) return;
    await _loadStorageInfo();
  }

  static String _baseName(String path) {
    final norm = path.replaceAll('\\', '/');
    final idx = norm.lastIndexOf('/');
    return idx == -1 ? norm : norm.substring(idx + 1);
  }

  @override
  Widget build(BuildContext context) {
    final totalMb = _totalSizeBytes / (1024 * 1024);

    return Scaffold(
      appBar: AppBar(title: const Text('Recitation Storage Management')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Total space bar
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Total size: ${totalMb.toStringAsFixed(2)} MB',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // دقة: ملفات .mp3 في مجلد التطبيق الخاص؛ لا بقاء بعد uninstall.
                  const Text(
                    'الملفات الصوتية (.mp3) محفوظة في مجلد التطبيق الخاص '
                    'recitations/<القارئ>/<السورة>.mp3. لا تبقى بعد إلغاء التثبيت؛ '
                    'استخدم النسخة الاحتياطية المحلية للإعدادات والبيانات.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 24),

                  // Readers list
                  if (_readers.isEmpty)
                    const Center(
                      child: Text(
                        'No recitations currently loaded',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else ...[
                    const Text(
                      'Readers loaded:',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._readers.map((reciter) {
                      final sizeMb =
                          (_readerSizes[reciter] ?? 0) / (1024 * 1024);
                      final surahCount = _readerSurahs[reciter] ?? 0;
                      return Card(
                        margin: const EdgeInsets.only(top: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.people,
                                    size: 20,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '$reciter - $surahCount Surahs',
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Size: ${sizeMb.toStringAsFixed(2)} MB',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 24),

                    // Action buttons
                    const Text(
                      'Quick Actions:',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _showDeleteConfirmation(
                              'delete all recitations',
                            ),
                            icon: const Icon(Icons.delete),
                            label: const Text('Clear all to free space'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
