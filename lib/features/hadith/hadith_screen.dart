import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../../core/navigation/noor_link_bus.dart';
import '../../hadith/models/hadith_collection_ref.dart';
import '../../hadith/models/hadith_entry.dart';
import '../../hadith/presentation/book_screen.dart';
import '../../hadith/presentation/hadith_card.dart';
import '../../hadith/services/hadith_service.dart';
import '../../widgets/common.dart';

/// مكتبة الحديث الرسمية: أرشيف HadeethEnc.com المحلي، بلا أي شبكة.
///
/// كل النصوص والدرجات والتخريجات تُعرض كما وردت من المصدر، ولا يكتب
/// الذكاء الاصطناعي أي حديث.
class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  final HadithService _hadithService = HadithService();
  final TextEditingController _searchController = TextEditingController();
  late final NoorLinkBus _bus;

  List<HadithCollectionRef> _collections = [];
  List<HadithEntry> _results = [];
  String _query = '';
  bool _loading = true;
  bool _searching = false;
  AppFailure? _error;
  int _searchSeq = 0;
  HadithLanguage? _loadedLanguage;

  @override
  void initState() {
    super.initState();
    _bus = NoorLinkBus.instance;
    _bus.addListener(_onLink);
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePending());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = _language(context);
    if (_loadedLanguage == language) return;
    _loadedLanguage = language;
    _load(language);
  }

  HadithLanguage _language(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'en'
      ? HadithLanguage.english
      : HadithLanguage.arabic;

  @override
  void dispose() {
    _bus.removeListener(_onLink);
    _searchController.dispose();
    super.dispose();
  }

  void _onLink() => _consumePending();

  /// ينفّذ نية قادمة من أي شاشة أخرى: فتح حديث بعينه أو بحث بكلمة.
  void _consumePending() {
    if (!mounted) return;
    final open = _bus.consume<OpenHadithIntent>();
    if (open != null) {
      _openHadith(open);
      return;
    }
    final search = _bus.consume<OpenHadithSearchIntent>();
    if (search != null) {
      _searchController.text = search.query;
      _runSearch(search.query);
    }
  }

  Future<void> _openHadith(OpenHadithIntent intent) async {
    final collection = await _hadithService.collection(
      'hadeethenc',
      language: _language(context),
    );
    if (collection == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookScreen(
          book: collection,
          initialHadithId: intent.hadithId,
          initialSectionId: intent.sectionId,
        ),
      ),
    );
  }

  Future<void> _load(HadithLanguage language) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final collections = await _hadithService.availableCollections(language);
      if (!mounted) return;
      setState(() {
        _collections = collections;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = MessageFailure(
          language == HadithLanguage.english
              ? 'Could not load the local hadith library'
              : 'تعذّر تحميل مكتبة الحديث المحلية',
        );
      });
    }
  }

  Future<void> _runSearch(String value) async {
    final query = value.trim();
    final seq = ++_searchSeq;
    if (query.isEmpty) {
      setState(() {
        _query = '';
        _results = const [];
        _searching = false;
      });
      return;
    }
    setState(() {
      _query = query;
      _searching = true;
    });
    try {
      final results = await _hadithService.search(
        query,
        language: _language(context),
        limit: 40,
      );
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _results = results;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _results = const [];
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEn = _language(context) == HadithLanguage.english;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onChanged: _runSearch,
          decoration: InputDecoration(
            hintText: isEn
                ? 'Search the hadith encyclopedia…'
                : 'ابحث في الموسوعة الحديثية…',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: isEn ? 'Clear' : 'مسح',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      _runSearch('');
                    },
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (_query.isNotEmpty)
          ..._searchResults(context)
        else ...[
          if (_loading)
            const LinearProgressIndicator()
          else if (_error != null)
            ErrorView(
              failure: _error!,
              onRetry: () => _load(_language(context)),
            )
          else if (_collections.isEmpty)
            EmptyView(
              isEn
                  ? 'No hadith collections available on this device.'
                  : 'لا توجد مجموعة حديث متاحة على الجهاز.',
              icon: Icons.menu_book_outlined,
            )
          else
            ..._collections.map((collection) => _collectionCard(collection)),
          const SizedBox(height: 12),
          _islamHouseCard(context),
        ],
      ],
    );
  }

  List<Widget> _searchResults(BuildContext context) {
    final isEn = _language(context) == HadithLanguage.english;
    if (_searching) {
      return const [
        Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
      ];
    }
    if (_results.isEmpty) {
      return [
        Card(
          child: ListTile(
            leading: const Icon(Icons.search_off),
            title: Text(
              isEn
                  ? 'No matching results in the local archive'
                  : 'لا توجد نتائج مطابقة في الأرشيف المحلي',
            ),
          ),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          isEn
              ? 'Search results: ${_results.length} — Source: HadeethEnc.com'
              : 'نتائج البحث: ${_results.length} — المصدر: HadeethEnc.com',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      ..._results.map(
        (hadith) => HadithCard(hadith: hadith, onFavorite: () {}),
      ),
    ];
  }

  Widget _collectionCard(HadithCollectionRef collection) {
    final isEn = _language(context) == HadithLanguage.english;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        minTileHeight: 68,
        leading: Icon(
          Icons.menu_book,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(
          collection.titleFor(_language(context)),
          style: const TextStyle(fontSize: 18),
        ),
        subtitle: Text(
          isEn
              ? '${collection.chapterCount} chapters · '
                    '${collection.hadithCount} hadiths · HadeethEnc.com'
              : '${collection.chapterCount} بابًا · '
                    '${collection.hadithCount} حديثًا · HadeethEnc.com',
        ),
        trailing: const Icon(Icons.arrow_back_ios_new),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => BookScreen(book: collection)),
        ),
      ),
    );
  }

  Widget _islamHouseCard(BuildContext context) {
    final theme = Theme.of(context);
    final isEn = _language(context) == HadithLanguage.english;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.public_outlined),
            title: const Text('IslamHouse.com'),
            subtitle: Text(
              isEn
                  ? 'Books, articles and content in world languages'
                  : 'كتب ومقالات ومحتوى بلغات العالم',
            ),
          ),
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
          ListTile(
            leading: const Icon(Icons.hourglass_empty),
            title: Text(
              isEn
                  ? 'A section prepared for IslamHouse content'
                  : 'قسم مهيأ لمحتوى IslamHouse',
            ),
            subtitle: Text(
              isEn
                  ? 'IslamHouse content is not imported automatically in this '
                        'release; it appears here when a documented local '
                        'source of books or articles is added.'
                  : 'لا يُستورد محتوى IslamHouse تلقائيًا في هذا الإصدار؛ يظهر هنا '
                        'عند إضافة مصدر محلي موثّق من كتب أو مقالات.',
            ),
          ),
        ],
      ),
    );
  }
}
