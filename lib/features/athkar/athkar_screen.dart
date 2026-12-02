import 'package:material_ui/material_ui.dart';

/// Categories of Athkar (remembrances of Allah)
enum AthkarCategory {
  morning('صبح'),
  evening('مساء'),
  afterPrayer('بعد الصلاة'),
  sleepWaking('نوم ويستيقاظ'),
  ruqyah('رقية'),
  duas('الدعايات');

  final String arabicName;
  const AthkarCategory(this.arabicName);
}

class AthkarScreen extends StatefulWidget {
  const AthkarScreen({super.key});

  @override
  State<AthkarScreen> createState() => _AthkarScreenState();
}

class _AthkarScreenState extends State<AthkarScreen> {
  int _selectedCategoryIndex = 0;
  Map<AthkarCategory, int> _categoryCounts = {
    AthkarCategory.morning: 0,
    AthkarCategory.evening: 0,
    AthkarCategory.afterPrayer: 0,
    AthkarCategory.sleepWaking: 0,
    AthkarCategory.ruqyah: 0,
    AthkarCategory.duas: 0,
  };

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _loadCounts() {
    setState(() {});
  }

  IconData _getIconForCategory(AthkarCategory category) {
    switch (category) {
      case AthkarCategory.morning:
        return Icons.wb_sunny;
      case AthkarCategory.evening:
        return Icons.wb_sunny;
      case AthkarCategory.afterPrayer:
        return Icons.mosque;
      case AthkarCategory.sleepWaking:
        return Icons.bed;
      case AthkarCategory.ruqyah:
        return Icons.remove_red_eye;
      case AthkarCategory.duas:
        return Icons.text_fields;
    }
  }

  Widget _buildAthkarCategory(AthkarCategory category, int count) {
    return Card(
      margin: const EdgeInsets.all(8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _getIconForCategory(category),
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            size: 24,
          ),
        ),
        title: Text(category.arabicName),
        trailing: Text(
          '$count',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        onTap: () {
          // Handle tap
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              // Share functionality
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'الأذكار',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...AthkarCategory.values.map((category) =>
                _buildAthkarCategory(category, _categoryCounts[category] ?? 0)),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}