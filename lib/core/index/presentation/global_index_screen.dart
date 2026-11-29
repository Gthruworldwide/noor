/// شاشة "الفهرس الشامل" (Global Index Screen).
///
/// تتيح للمستخدم تصفح كل المحتوى المفهرس في التطبيق (قرآن، أحاديث، أذكار، فلك، شاشات)
/// بالتصنيف والبحث العربي المطبَّر، وفتح أي عنصر مباشرة عبر روابط مستقرة `noor://`.
///
/// الإحصائيات والسجلات من `MasterIndexRepository` الفعلي (لا عدادات/عينات ثابتة)،
/// وزر البحث يفتح بحثًا محليًا. التنقل عبر `NoorRouteHandler`.
library;

import 'package:material_ui/material_ui.dart';

import '../domain/noor_route_handler.dart';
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
  final TextEditingController _searchController = TextEditingController();

  bool _isSearching = false;
  String _query = '';
  List<IndexEntry> _searchResults = const [];

  @override
  void initState() {
    super.initState();
    _buildIndex();
  }

  @override
  void dispose() {
    _stateController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// يبني الفهرس من الحالة الفعلية للمستودع (لا يفرض IndexReady).
  Future<void> _buildIndex() async {
    _stateController.value = const IndexBuilding();
    try {
      await _repo.ensureBuilt();
      _stateController.value = _repo.state;
    } on Object catch (e) {
      _stateController.value = IndexFailed('$e');
    }
  }

  Future<void> _performSearch(String query) async {
    final q = query.trim();
    setState(() {
      _query = q;
      _isSearching = q.isNotEmpty;
    });
    if (q.isEmpty) {
      setState(() => _searchResults = const []);
      return;
    }
    final hits = await _repo.search((
      text: q,
      kinds: IndexCategory.values.toSet(),
      limit: kMaxSearchLimit,
    ));
    if (!mounted) return;
    setState(() {
      _searchResults = hits
          .map(
            (h) => _repo.entries.firstWhere(
              (e) => e.id == h.recordId,
              orElse: () => IndexEntry(
                id: h.recordId,
                category: h.kind,
                titleAr: h.title,
                subtitleAr: h.subtitle,
                keywordsNormalized: h.body,
                routeTarget: h.target,
              ),
            ),
          )
          .toList();
    });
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
            onPressed: () {
              setState(() => _isSearching = !_isSearching);
              if (!_isSearching) {
                _searchController.clear();
                _performSearch('');
              }
            },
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
              return _buildIndexContent(context, summary);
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

  Widget _buildIndexContent(BuildContext context, IndexBuildSummary summary) {
    final entries = _isSearching && _query.isNotEmpty
        ? _searchResults
        : _repo.entries;
    return Column(
      children: [
        if (_isSearching)
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              textAlign: TextAlign.right,
              onChanged: _performSearch,
              decoration: const InputDecoration(
                hintText: 'بحث في الفهرس...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
        Expanded(
          child: ListView(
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
                      trailing: Text(
                        '${summary.recordCounts[category] ?? 0} عنصر',
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              const Text(
                'السجلات:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final entry in entries)
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    title: Text(
                      entry.titleAr,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: entry.subtitleAr.isEmpty
                        ? null
                        : Text(entry.subtitleAr),
                    onTap: () => _navigateTo(context, entry),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// توجه إلى مسار العنصر عبر `noor://`. لا `debugPrint`.
  Future<void> _navigateTo(BuildContext context, IndexEntry entry) async {
    await NoorRouteHandler.open(context, entry.routeTarget);
  }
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
