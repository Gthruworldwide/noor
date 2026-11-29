import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../services/recitation_storage_manager.dart';

/// Screen for managing recitation storage.
/// Opens from "Listen" or "Settings" screen.
/// Shows total size, list of readers, and delete actions.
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
  List<String> _readers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStorageInfo();
  }

  Future<void> _loadStorageInfo() async {
    // Initialize default directory
    final defaultDir =
        await RecitationStorageManager.initializeDefaultDirectory();
    final retainDir =
        await RecitationStorageManager.initializeRetainDirectory();

    // Calculate total size across both directories
    final totalDefault = await RecitationStorageManager.calculateTotalSize(
      defaultDir,
    );
    final totalRetain = await RecitationStorageManager.calculateTotalSize(
      retainDir,
    );
    final totalBytes = totalDefault + totalRetain;

    // Read reader folders to compute per-reader sizes
    final defaultFiles = await defaultDir.list().toList();
    final readersSet = <String>{};

    for (var entity in defaultFiles) {
      if (entity is Directory) {
        final name = entity.path.split('/').last;
        // Assume folder name is the reciter key (e.g., "hafsa", "mujawwad")
        readersSet.add(name);
      }
    }

    // Calculate per-reader sizes
    for (var reciter in readersSet) {
      final size = await RecitationStorageManager.calculateReaderSize(
        reciter,
        defaultDir,
      );
      _readerSizes[reciter] = size;
    }
    setState(() {
      _totalSizeBytes = totalBytes;
      _readers = readersSet.toList();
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
              widget.onDeleteConfirmed(action);
            },
            child: const Text('Yes', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  /// Count approximate surahs for a reader (placeholder)
  int _countSurahsForReader(String reciter) {
    // In a full impl, this would scan metadata or file names
    return 60; // placeholder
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
                      final surahCount = _countSurahsForReader(reciter);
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
