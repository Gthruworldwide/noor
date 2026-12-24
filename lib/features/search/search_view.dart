import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/arabic.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/models.dart';
import '../../core/navigation/noor_link_bus.dart';
import '../../core/prefs.dart';
import '../../services/compound_recitation_parser.dart';
import '../../services/search_service.dart';
import '../../widgets/common.dart';
import 'search_filter_category.dart';

class SearchView extends StatefulWidget {
  const SearchView({super.key, required this.query, this.service, this.onResults});

  final String query;

  /// خدمة بديلة في الاختبارات فقط؛ الافتراضية `searchService`.
  final SearchService? service;

  /// يُستدعى عند اكتمال البحث (للاختبارات/شاشة البحث لتفعيل Enter).
  final ValueChanged<SearchResults>? onResults;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  SearchResults _results = const SearchResults();
  bool _loading = true;
  AppFailure? _error;
  SearchFilterCategory _selectedFilter = SearchFilterCategory.all;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(covariant SearchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), _run);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await (widget.service ?? searchService).search(widget.query);
      if (!mounted) return;
      setState(() {
        _results = res;
        _loading = false;
      });
      widget.onResults?.call(res);
      unawaited(_rememberQuery());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure ? e : const StorageFailure();
      });
    }
  }

  /// يحفظ الاستعلام في سجل البحث (اختياري؛ لا يُفشل البحث عند تعذّره).
  Future<void> _rememberQuery() async {
    try {
      await AppPrefs.addRecentSearch(widget.query);
    } catch (_) {}
  }

  /// شرائح الفلترة مع عدّاد لكل فئة.
  ///
  /// `quranCount` يشمل الآيات والسور المطابقة، و`athkarCount`/`astronomyCount`
  /// اختياريان حتى يطابق مجموع «الكل» القائمة المعروضة فعلًا.
  Widget _buildFilterChips({
    required int quranCount,
    required int hadithCount,
    required int reciterCount,
    int athkarCount = 0,
    int astronomyCount = 0,
  }) {
    final totalCount =
        quranCount + hadithCount + reciterCount + athkarCount + astronomyCount;

    int countFor(SearchFilterCategory category) {
      return switch (category) {
        SearchFilterCategory.all => totalCount,
        SearchFilterCategory.ayahs => quranCount,
        SearchFilterCategory.hadiths => hadithCount,
        SearchFilterCategory.reciters => reciterCount,
      };
    }

    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: SearchFilterCategory.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = SearchFilterCategory.values[index];
          final count = countFor(category);
          final isSelected = _selectedFilter == category;

          return FilterChip(
            label: Text('${category.label} ($count)'),
            selected: isSelected,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            onSelected: (_) {
              setState(() => _selectedFilter = category);
            },
          );
        },
      ),
    );
  }

  Future<void> _onReciterTap(
    BuildContext context,
    SearchReciterHit hit, {
    int? preferredSurahId,
  }) async {
    // 1. تحديد السورة الأنسب للمتابعة الفورية.
    final lastSurah = await AppPrefs.lastRecitation();
    final lastPos = await AppPrefs.lastPosition();
    final targetSurahId = preferredSurahId ?? lastSurah ?? lastPos?.surah ?? 1;

    if (!context.mounted) return;

    // 2. إطلاق نية التشغيل عبر الناقل المركزي.
    NoorLinkBus.instance.playSurahAudio(
      targetSurahId,
      reciterId: hit.reciterId,
    );

    // 3. إغلاق شاشة البحث قبل تبديل التبويب (نفس سلوك القرآن والحديث).
    Navigator.of(context).pop();
  }

  Future<void> _open(SearchHit hit) async {
    if (hit.kind == SearchKind.reciter) {
      await _onReciterTap(
        context,
        SearchReciterHit(
          reciterId: hit.bookKey,
          nameAr: hit.title,
          nameEn: '',
          riwaya: hit.snippet.isEmpty ? null : hit.snippet,
        ),
        preferredSurahId: hit.surahNumber > 0 ? hit.surahNumber : null,
      );
      return;
    }
    // نغلق شاشة البحث أولًا حتى لا يُدفع القارئ/الكتاب فوقها ثم يُغلق بالخطأ.
    final navigator = Navigator.of(context);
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
        break; // عُولجت أعلاه.
      case SearchKind.astronomy:
        bus.openAstronomy(subTab: hit.subTab);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ البحث في المكتبة…');
    if (_error != null) return ErrorView(failure: _error!, onRetry: _run);
    return _buildResultsBody(_results);
  }

  Widget _buildResultsBody(SearchResults results) {
    final quranCount = results.surahs.length + results.ayahs.length;
    final hadithCount = results.hadiths.length;
    final reciterCount = results.reciters.length;

    final showQuran =
        _selectedFilter == SearchFilterCategory.all ||
        _selectedFilter == SearchFilterCategory.ayahs;
    final showHadiths =
        _selectedFilter == SearchFilterCategory.all ||
        _selectedFilter == SearchFilterCategory.hadiths;
    final showReciters =
        _selectedFilter == SearchFilterCategory.all ||
        _selectedFilter == SearchFilterCategory.reciters;
    // الأذكار والفلك تظهران في «الكل» فقط (لا فلاتر مستقلة لهما).
    final showExtras = _selectedFilter == SearchFilterCategory.all;

    return Column(
      children: [
        _buildFilterChips(
          quranCount: quranCount,
          hadithCount: hadithCount,
          reciterCount: reciterCount,
          athkarCount: results.athkar.length,
          astronomyCount: results.astronomy.length,
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(
              bottom: 88,
            ), // مساحة لـ MiniPlayerBar
            children: [
              if (results.compound != null)
                _buildCompoundPlaybackBanner(context, results.compound!),
              if (showReciters && results.reciters.isNotEmpty) ...[
                _buildSectionHeader('القراء (${results.reciters.length})'),
                ...results.reciters.map(_buildReciterTile),
              ],
              if (showQuran && results.surahs.isNotEmpty) ...[
                _buildSectionHeader('السور (${results.surahs.length})'),
                ...results.surahs.map(_buildSurahTile),
              ],
              if (showQuran && results.ayahs.isNotEmpty) ...[
                _buildSectionHeader('الآيات (${results.ayahs.length})'),
                ...results.ayahs.map(_buildAyahTile),
              ],
              if (showHadiths && results.hadiths.isNotEmpty) ...[
                _buildSectionHeader('الأحاديث (${results.hadiths.length})'),
                ...results.hadiths.map(_buildHadithTile),
              ],
              if (showExtras && results.athkar.isNotEmpty) ...[
                _buildSectionHeader('الأذكار (${results.athkar.length})'),
                ...results.athkar.map(_buildAthkarTile),
              ],
              if (showExtras && results.astronomy.isNotEmpty) ...[
                _buildSectionHeader('الفلك (${results.astronomy.length})'),
                ...results.astronomy.map(_buildAstronomyTile),
              ],
              if (_isFilteredEmpty(
                showQuran,
                showHadiths,
                showReciters,
                results,
              ))
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: Text('لا توجد نتائج مطابقة في هذا القسم'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  bool _isFilteredEmpty(
    bool showQuran,
    bool showHadiths,
    bool showReciters,
    SearchResults results,
  ) {
    final hasVisibleQuran =
        showQuran && (results.surahs.isNotEmpty || results.ayahs.isNotEmpty);
    final hasVisibleHadith = showHadiths && results.hadiths.isNotEmpty;
    final hasVisibleReciters = showReciters && results.reciters.isNotEmpty;
    final hasVisibleExtras =
        _selectedFilter == SearchFilterCategory.all &&
        (results.athkar.isNotEmpty || results.astronomy.isNotEmpty);
    return !hasVisibleQuran &&
        !hasVisibleHadith &&
        !hasVisibleReciters &&
        !hasVisibleExtras;
  }

  Widget _buildCompoundPlaybackBanner(
    BuildContext context,
    CompoundRecitationMatch match,
  ) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Card(
        elevation: 0,
        color: theme.colorScheme.primaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.3),
          ),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          leading: CircleAvatar(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
            child: const Icon(Icons.play_arrow_rounded),
          ),
          title: Text(
            'تشغيل ${match.surahNameAr}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          subtitle: Text(
            'بصوت ${match.reciterNameAr}'
            '${match.riwaya != null ? ' • ${match.riwaya}' : ''}',
            style: TextStyle(
              color: theme.colorScheme.onPrimaryContainer.withValues(
                alpha: 0.85,
              ),
            ),
          ),
          trailing: FilledButton.icon(
            onPressed: () => _launchCompoundRecitation(context, match),
            icon: const Icon(Icons.headphones_rounded, size: 18),
            label: const Text('استماع'),
          ),
          onTap: () => _launchCompoundRecitation(context, match),
        ),
      ),
    );
  }

  void _launchCompoundRecitation(
    BuildContext context,
    CompoundRecitationMatch match,
  ) {
    NoorLinkBus.instance.playSurahAudio(
      match.surahId,
      reciterId: match.reciterId,
    );
    Navigator.of(context).pop();
  }

  Widget _buildSectionHeader(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.bold),
    ),
  );

  Widget _buildHitTile(SearchHit hit) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: ListTile(
      minTileHeight: 72,
      title: Text(
        hit.title,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text.rich(
          TextSpan(
            children: ArabicText.highlightSpans(
              hit.snippet.length > 240
                  ? '${hit.snippet.substring(0, 240)}…'
                  : hit.snippet,
              widget.query,
              const TextStyle(fontSize: 15),
              TextStyle(
                fontSize: 15,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      onTap: () => _open(hit),
    ),
  );

  Widget _buildReciterTile(SearchHit hit) => _buildHitTile(hit);
  Widget _buildSurahTile(SearchHit hit) => _buildHitTile(hit);
  Widget _buildAyahTile(SearchHit hit) => _buildHitTile(hit);
  Widget _buildHadithTile(SearchHit hit) => _buildHitTile(hit);
  Widget _buildAthkarTile(SearchHit hit) => _buildHitTile(hit);
  Widget _buildAstronomyTile(SearchHit hit) => _buildHitTile(hit);
}
