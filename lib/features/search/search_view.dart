import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/arabic.dart';
import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/models.dart';
import '../../core/snack.dart';
import '../../services/search_service.dart';
import '../../widgets/common.dart';
import '../hadith/hadith_screen.dart';
import '../quran/quran_screen.dart';

class SearchView extends StatefulWidget {
  const SearchView({super.key, required this.query});

  final String query;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  SearchResults _results = const SearchResults();
  bool _loading = true;
  AppFailure? _error;
  int _tab = 0;
  int _shown = AppConstants.searchPageSize;
  Timer? _debounce;
  bool _meaningLoading = false;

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
      _shown = AppConstants.searchPageSize;
    });
    try {
      final res = await searchService.search(widget.query);
      if (!mounted) return;
      setState(() {
        _results = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure ? e : const StorageFailure();
      });
    }
  }

  Future<void> _meaning() async {
    setState(() => _meaningLoading = true);
    try {
      final hits = await searchService.meaningSearch(widget.query);
      if (!mounted) return;
      setState(() {
        _results = SearchResults(
          ayahs: [
            ..._results.ayahs,
            ...hits.where((h) => h.kind == SearchKind.ayah),
          ],
          hadiths: [
            ..._results.hadiths,
            ...hits.where((h) => h.kind == SearchKind.hadith),
          ],
          surahs: _results.surahs,
        );
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hits.isEmpty
                ? 'لم يجد النموذج مراجع موجودة في مكتبتك المحلية.'
                : 'أُضيفت ${hits.length} نتيجة من مراجع موثّقة محليًا.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      if (e is NetworkFailure) {
        // منع تكرار SnackBar الشبكة؛ الشاشات المحلية لا تعتمد عليه.
        NoorSnack.networkOnce(context, message: e.message);
      } else {
        ScaffoldMessenger.of(context).removeCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is AppFailure ? e.message : 'تعذّر البحث بالمعنى'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _meaningLoading = false);
    }
  }

  List<SearchHit> get _current {
    switch (_tab) {
      case 0:
        return _results.ayahs;
      case 1:
        return _results.hadiths;
      default:
        return _results.surahs;
    }
  }

  void _open(SearchHit hit) {
    if (hit.kind == SearchKind.ayah || hit.kind == SearchKind.surah) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SurahReaderPage(
            surahNumber: hit.surahNumber,
            jumpToAyah: hit.ayahNumber == 0 ? null : hit.ayahNumber,
          ),
        ),
      );
    } else if (hit.kind == SearchKind.hadith) {
      final book = kHadithBooks.where((b) => b.key == hit.bookKey).firstOrNull;
      if (book == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => HadithBookPage(book: book)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ البحث في المكتبة…');
    if (_error != null) return ErrorView(failure: _error!, onRetry: _run);

    final counts = [
      _results.ayahs.length,
      _results.hadiths.length,
      _results.surahs.length,
    ];
    final labels = [
      'آيات (${counts[0]})',
      'أحاديث (${counts[1]})',
      'سور (${counts[2]})',
    ];
    final items = _current;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              ...List.generate(3, (i) {
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: FilterChip(
                    label: Text(labels[i]),
                    selected: _tab == i,
                    onSelected: (_) => setState(() {
                      _tab = i;
                      _shown = AppConstants.searchPageSize;
                    }),
                  ),
                );
              }),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? EmptyView(
                  'لا توجد نتائج محلية. جرّب كلمة أخرى أو ابحث بالمعنى.',
                  icon: Icons.search_off,
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: items.length > _shown ? _shown + 1 : items.length,
                  itemBuilder: (context, i) {
                    if (i == _shown) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: OutlinedButton(
                          onPressed: () => setState(
                            () => _shown += AppConstants.searchPageSize,
                          ),
                          child: const Text('المزيد'),
                        ),
                      );
                    }
                    final hit = items[i];
                    return Card(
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
                                  backgroundColor: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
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
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _meaningLoading ? null : _meaning,
              icon: _meaningLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              label: const Text('ابحث بالمعنى (مراجع فقط من الذكاء الاصطناعي)'),
            ),
          ),
        ),
      ],
    );
  }
}
