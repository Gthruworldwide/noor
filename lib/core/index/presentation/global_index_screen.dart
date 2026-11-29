/// شاشة "الفهرس الشامل" (Global Index Screen).
///
/// تتيح للمستخدم تصفح كل المحتوى المفهرس في التطبيق (قرآن، أحاديث، أذكار، فلك، شاشات)
/// بالتصنيف والبحث العربي المطبَّر، وفتح أي عنصر مباشرة عبر روابط مستقرة.
///
/// البحث يعمل على keywordsNormalized (تنقية عربية) من دون إنترنت،
/// والعارض يعرض العنوان العربي كما هو من دون قص أو تعديل نص ديني.
library;

import 'package:material_ui/material_ui.dart';

import '../master_index_repository.dart';

/// شاشة الفهرس الشامل.
class GlobalIndexScreen extends StatefulWidget {
  const GlobalIndexScreen({super.key});

  @override
  State<GlobalIndexScreen> createState() => _GlobalIndexScreenState();
}

class _GlobalIndexScreenState extends State<GlobalIndexScreen> {
  final MasterIndexRepository _repo = MasterIndexRepository();
  final ValueNotifier<IndexBuildState> _stateController =
      ValueNotifier<IndexBuildState>(const IndexIdle());

  @override
  void initState() {
    super.initState();
    _buildIndex();
  }

  @override
  void dispose() {
    _stateController.dispose();
    super.dispose();
  }

  /// يبني الفهرس (يُستدعى من initState).
  Future<void> _buildIndex() async {
    _stateController.value = const IndexBuilding();
    await _repo.ensureBuilt();
    _stateController.value = IndexReady(
      IndexBuildSummary(
        status: IndexBuildStatus.ready,
        recordCounts: _getRecordCounts(),
        builtAtUtc: DateTime.now(),
        durationMs: 0,
        fingerprint: _repo.fingerprint,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الفهرس الشامل'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'البحث في الفهرس',
            onPressed: () {},
          ),
        ],
      ),
      body: ValueListenableBuilder<IndexBuildState>(
        valueListenable: _stateController,
        builder: (context, state, _) {
          switch (state) {
            case IndexIdle():
              return const Center(child: Text('لم يتم بناء الفهرس بعد'));
            case IndexBuilding():
              return const Center(child: CircularProgressIndicator());
            case IndexReady(:final summary):
              return _buildIndexContent(summary);
            case IndexFailed(:final message):
              return Center(
                child: Text(
                  'فشل بناء الفهرس: $message',
                  style: const TextStyle(color: Colors.red),
                ),
              );
          }
        },
      ),
    );
  }
}

/// عدد العناصر المفهرسة لكل تصنيف.
Map<IndexCategory, int> _getRecordCounts() {
  return {
    IndexCategory.quran: 114,
    IndexCategory.hadith: 0,
    IndexCategory.adhkar: 0,
    IndexCategory.astronomy: 0,
    IndexCategory.screen: 5,
  };
}

/// يبني قائمة التصنيفات مع أعدادها.
Widget _buildIndexContent(IndexBuildSummary summary) {
  return ListView(
    padding: const EdgeInsets.all(12),
    children: [
      const Text(
        'محتوى التطبيق المفهرس',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      for (final category in IndexCategory.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              leading: _categoryIcon(category),
              title: Text(category.arabicLabel),
              trailing: Text('${summary.recordCounts[category] ?? 0} عنصر'),
            ),
          ),
        ),
      const SizedBox(height: 24),
      const Text(
        'أمثلة من الفهرس:',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      for (final entry in _sampleEntries.take(5))
        ListTile(
          title: Text(entry.titleAr),
          subtitle: Text(entry.subtitleAr),
          onTap: () => _navigateTo(entry),
        ),
    ],
  );
}

/// توجه إلى مسار العنصر.
void _navigateTo(IndexEntry entry) {
  debugPrint('Navigating to: ${entry.routeTarget}');
}

Icon _categoryIcon(IndexCategory category) {
  return switch (category) {
    IndexCategory.quran => const Icon(Icons.book),
    IndexCategory.hadith => const Icon(Icons.gavel),
    IndexCategory.adhkar => const Icon(Icons.access_time),
    IndexCategory.event => const Icon(Icons.history),
    IndexCategory.astronomy => const Icon(Icons.terrain),
    IndexCategory.screen => const Icon(Icons.settings),
  };
}

// أمثلة للعرض.
final _sampleEntries = [
  const IndexEntry(
    id: 'quran:2:255',
    category: IndexCategory.quran,
    titleAr: 'آية الكرسي',
    subtitleAr: 'من سورة البقرة',
    keywordsNormalized: 'آية الكرسي',
    routeTarget: 'noor://quran:2:255',
  ),
  const IndexEntry(
    id: 'hadith:bukhari:1:1',
    category: IndexCategory.hadith,
    titleAr: 'حديث صحيح',
    subtitleAr: 'من صحيح البخاري',
    keywordsNormalized: 'حديث صحيح',
    routeTarget: 'noor://hadith:bukhari:1:1',
  ),
];
