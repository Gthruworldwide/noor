/// شاشة "الفهرس الشامل" (Global Index Screen).
///
/// تتيح للمستخدم تصفح كل المحتوى المفهرس في التطبيق (قرآن، أحاديث، أذكار، فلك، شاشات)
/// بالتصنيف والبحث العربي المطبَّر، وفتح أي عنصر مباشرة عبر روابط مستقرة `noor://`.
///
/// الإحصائيات والسجلات من `MasterIndexRepository` الفعلي (لا عدادات/عينات ثابتة)،
/// وزر البحث يفتح بحثًا محليًا. التنقل عبر `NoorRouteHandler`.
library;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../l10n/app_localizations_ar.dart';
import '../../../features/athkar/athkar_data.dart';
import '../../navigation/noor_link_bus.dart';
import '../domain/noor_route_handler.dart';
import '../domain/search_normalizer.dart';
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
  List<IndexEntry> _athkarEntries = const [];

  @override
  void initState() {
    super.initState();
    _buildIndex();
    _loadAthkarEntries();
  }

  /// فئات الأذكار ليست داخل master_index.json، فنضيفها محليًا للفهرس.
  Future<void> _loadAthkarEntries() async {
    try {
      final categories = await const AthkarRepository().load();
      if (!mounted) return;
      setState(() {
        _athkarEntries = [
          for (final category in categories)
            IndexEntry(
              id: 'athkar:${category.id}',
              category: IndexCategory.adhkar,
              titleAr: category.titleAr,
              subtitleAr: '${category.items.length} ذكرًا',
              keywordsNormalized: category.items
                  .map((item) => '${item.titleAr} ${item.text}')
                  .join(' '),
              routeTarget: 'noor://athkar:${category.id}',
            ),
        ];
      });
    } catch (_) {
      // غياب أصول الأذكار لا يُفشل الفهرس.
    }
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
    final normalizedQuery = SearchNormalizer.normalize(q);
    final athkarMatches = _athkarEntries.where((entry) {
      final hay = SearchNormalizer.normalize(
        '${entry.titleAr} ${entry.keywordsNormalized}',
      );
      return hay.contains(normalizedQuery);
    });
    setState(() {
      _searchResults = [
        ...hits.map(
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
        ),
        ...athkarMatches,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.globalIndex),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: l10n.searchInIndex,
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
              return Center(child: Text(l10n.notBuilt));
            case IndexBuilding():
              return const Center(child: CircularProgressIndicator());
            case IndexReady(:final summary):
              return _buildIndexContent(context, summary);
            case IndexFailed(:final message):
              return Center(
                child: Text(
                  l10n.indexFailed(message),
                  style: const TextStyle(color: Colors.red),
                ),
              );
          }
        },
      ),
    );
  }

  Widget _buildIndexContent(BuildContext context, IndexBuildSummary summary) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    final entries = _isSearching && _query.isNotEmpty
        ? _searchResults
        : [..._repo.entries, ..._athkarEntries];
    return Column(
      children: [
        if (_isSearching)
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              textAlign: TextAlign.right,
              onChanged: _performSearch,
              decoration: InputDecoration(
                hintText: l10n.indexSearchHint,
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(
                l10n.indexedContent,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              for (final category in IndexCategory.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: _categoryIcon(category),
                      title: Text(_categoryLabel(l10n, category)),
                      trailing: Text(
                        l10n.itemCount(
                          (summary.recordCounts[category] ?? 0) +
                              (category == IndexCategory.adhkar
                                  ? _athkarEntries.length
                                  : 0),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                l10n.records,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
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

  /// توجه إلى مسار العنصر: عبر ناقل الربط للوجهات المعروفة، وإلا بفتح شاشة.
  Future<void> _navigateTo(BuildContext context, IndexEntry entry) async {
    final bus = NoorLinkBus.instance;
    final parts = NoorRouteHandler.normalizeTarget(entry.routeTarget)
        .split(':');
    final kind = parts.isEmpty ? '' : parts[0];
    switch (kind) {
      case 'quran':
        final surah = parts.length > 1 ? int.tryParse(parts[1]) : null;
        if (surah != null) {
          final ayah = parts.length > 2 ? int.tryParse(parts[2]) : null;
          Navigator.of(context).pop();
          bus.openQuranAyah(surah, ayahNumber: ayah);
          return;
        }
      case 'hadith':
        final id = parts.length > 1 ? parts[1] : '';
        if (int.tryParse(id) != null) {
          Navigator.of(context).pop();
          bus.openHadith(id);
          return;
        }
      case 'athkar':
        final id = parts.length > 1 ? parts[1] : '';
        if (id.isNotEmpty) {
          Navigator.of(context).pop();
          bus.openAthkarCategory(id);
          return;
        }
      case 'astronomy':
      case 'event':
        Navigator.of(context).pop();
        bus.openAstronomy(subTab: 1);
        return;
    }
    if (!context.mounted) return;
    await NoorRouteHandler.open(context, entry.routeTarget);
  }
}

String _categoryLabel(AppLocalizations l10n, IndexCategory category) =>
    switch (category) {
      IndexCategory.quran => l10n.indexCategoryQuran,
      IndexCategory.hadith => l10n.indexCategoryHadith,
      IndexCategory.adhkar => l10n.indexCategoryAdhkar,
      IndexCategory.event => l10n.indexCategoryEvent,
      IndexCategory.astronomy => l10n.indexCategoryAstronomy,
      IndexCategory.screen => l10n.indexCategoryScreen,
    };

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
