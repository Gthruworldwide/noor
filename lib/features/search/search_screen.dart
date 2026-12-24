import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/navigation/noor_link_bus.dart';
import '../../core/prefs.dart';
import '../../services/compound_recitation_parser.dart';
import '../../services/search_service.dart';
import '../../widgets/common.dart';
import 'search_view.dart';

/// البحث الموحّد في صفحة مستقلة، يُفتح من شريط البحث في الرئيسية.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery = '', this.searchService});

  final String initialQuery;

  /// خدمة بديلة في الاختبارات فقط.
  final SearchService? searchService;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _searchController = TextEditingController(
    text: widget.initialQuery,
  );
  late String _query = widget.initialQuery.trim();
  List<String> _recentSearches = const [];
  final FocusNode _searchFocusNode = FocusNode();
  SearchResults? _latestResults;
  CompoundRecitationMatch? _compoundMatch;
  bool _pendingSubmit = false;

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
  }

  Future<void> _loadRecentSearches() async {
    try {
      final items = await AppPrefs.recentSearches();
      if (!mounted) return;
      setState(() => _recentSearches = items);
    } catch (_) {
      // غياب التخزين لا يمنع البحث.
    }
  }

  Future<void> _recordSearchQuery(String query) async {
    try {
      final updated = await AppPrefs.addRecentSearch(query);
      if (!mounted) return;
      setState(() => _recentSearches = updated);
    } catch (_) {}
  }

  Future<void> _clearHistory() async {
    try {
      await AppPrefs.clearRecentSearches();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _recentSearches = const []);
  }

  /// الدالة التي تشغّل البحث الموحّد.
  void _onSearchChanged(String value) {
    setState(() {
      _query = value.trim();
      _latestResults = null;
      _compoundMatch = null;
      _pendingSubmit = false;
    });
  }

  Future<void> _submitQuery(String value) async {
    final q = value.trim();
    setState(() {
      _query = q;
      _latestResults = null;
      _compoundMatch = null;
      _pendingSubmit = true;
    });
    if (q.length < 2) {
      _pendingSubmit = false;
      return;
    }
    await _recordSearchQuery(q);
    if (!mounted) return;
    _tryLaunchPending();
  }

  void _tryLaunchPending() {
    if (!_pendingSubmit) return;
    final results = _latestResults;
    if (results == null) return; // results not ready yet
    _pendingSubmit = false;
    final compound = _compoundMatch ?? results.compound;
    if (compound != null) {
      _launchCompound(compound);
      return;
    }
    final first = _firstVisibleResult(results);
    if (first != null) {
      _openHit(first);
    }
  }

  SearchHit? _firstVisibleResult(SearchResults? results) {
    if (results == null) return null;
    // ترتيب الأولوية كما يظهر في العرض: مركب (يعالج أعلاه) ثم قرآن ثم حديث ثم قارئ.
    if (results.ayahs.isNotEmpty) return results.ayahs.first;
    if (results.surahs.isNotEmpty) return results.surahs.first;
    if (results.hadiths.isNotEmpty) return results.hadiths.first;
    if (results.reciters.isNotEmpty) return results.reciters.first;
    if (results.athkar.isNotEmpty) return results.athkar.first;
    if (results.astronomy.isNotEmpty) return results.astronomy.first;
    return null;
  }

  void _launchCompound(CompoundRecitationMatch match) {
    NoorLinkBus.instance.playSurahAudio(match.surahId, reciterId: match.reciterId);
    Navigator.of(context).maybePop();
  }

  void _openHit(SearchHit hit) {
    final navigator = Navigator.of(context);
    if (hit.kind == SearchKind.reciter) {
      final surahId = hit.surahNumber > 0 ? hit.surahNumber : 1;
      NoorLinkBus.instance.playSurahAudio(surahId, reciterId: hit.bookKey);
      navigator.maybePop();
      return;
    }
    if (navigator.canPop()) navigator.pop();
    final bus = NoorLinkBus.instance;
    switch (hit.kind) {
      case SearchKind.ayah:
      case SearchKind.surah:
        bus.openQuranAyah(
          hit.surahNumber,
          ayahNumber: hit.ayahNumber == 0 ? 1 : hit.ayahNumber,
        );
      case SearchKind.hadith:
        bus.openHadith('${hit.hadithNumber}');
      case SearchKind.athkar:
        bus.openAthkarCategory(hit.bookKey);
      case SearchKind.reciter:
        break;
      case SearchKind.astronomy:
        bus.openAstronomy(subTab: hit.subTab);
    }
  }

  void _applyRecentQuery(String query) {
    _searchController.text = query;
    _searchController.selection = TextSelection.fromPosition(
      TextPosition(offset: query.length),
    );
    _onSearchChanged(query);
    _recordSearchQuery(query);
  }

  void _focusSearchField() {
    _searchFocusNode.requestFocus();
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.escape): const DismissIntent(),
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            const _FocusSearchIntent(),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            const _FocusSearchIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              Navigator.of(context).maybePop();
              return null;
            },
          ),
          _FocusSearchIntent: CallbackAction<_FocusSearchIntent>(
            onInvoke: (_) {
              _focusSearchField();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              title: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onSearchChanged,
                onSubmitted: _submitQuery,
                decoration: const InputDecoration(
                  hintText: 'ابحث بكلمة، جزء آية، أو حديث…',
                  border: InputBorder.none,
                ),
              ),
              actions: [
                if (_query.isNotEmpty)
                  IconButton(
                    tooltip: 'مسح',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      _onSearchChanged('');
                    },
                  ),
              ],
            ),
            body: _query.isEmpty
                ? _recentBody(context)
                : SearchView(
                    query: _query,
                    service: widget.searchService,
                    onResults: (results) {
                      if (!mounted) return;
                      setState(() {
                        _latestResults = results;
                        _compoundMatch = results.compound;
                      });
                      _tryLaunchPending();
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Widget _recentBody(BuildContext context) {
    if (_recentSearches.isEmpty) {
      return const EmptyView(
        'اكتب كلمة للبحث في القرآن والحديث المحفوظين محليًا.',
        icon: Icons.search,
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Text(
                'آخر عمليات البحث',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const Spacer(),
              TextButton(
                onPressed: _clearHistory,
                child: const Text('مسح السجل'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final query in _recentSearches)
                ActionChip(
                  avatar: const Icon(Icons.history, size: 18),
                  label: Text(query),
                  onPressed: () => _applyRecentQuery(query),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FocusSearchIntent extends Intent {
  const _FocusSearchIntent();
}
