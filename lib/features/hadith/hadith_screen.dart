import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/models.dart';
import '../../widgets/common.dart';

/// لا نعرض أي عنوان باب غير عربي؛ العناوين تأتي من sections_ar.json.
bool _hasArabic(String value) =>
    RegExp(r'[\u0600-\u06FF]').hasMatch(value);

String _arabicSection(String value) => _hasArabic(value) ? value : '';

class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  List<String> _cached = [];
  bool _loading = true;
  AppFailure? _error;
  String? _downloadingKey;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cached = await hadithService.cachedBooks();
      if (!mounted) return;
      setState(() {
        _cached = cached;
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

  Future<void> _open(HadithBookDef book) async {
    if (!_cached.contains(book.key)) {
      setState(() {
        _downloadingKey = book.key;
        _progress = 0;
      });
      try {
        await hadithService.downloadBook(
          book,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e is AppFailure ? e.message : 'تعذّر التحميل'),
              action: SnackBarAction(
                label: 'إعادة',
                onPressed: () => _open(book),
              ),
            ),
          );
        }
        if (mounted) setState(() => _downloadingKey = null);
        return;
      }
      if (mounted) setState(() => _downloadingKey = null);
      await _load();
    }
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => HadithBookPage(book: book)));
  }
  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ قراءة الكتب المحمّلة…');
    if (_error != null) return ErrorView(failure: _error!, onRetry: _load);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Text(
          'النصوص من المصدر فقط، ولا يكتب الذكاء الاصطناعي أي حديث.',
          style: TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 12),
        ...kHadithBooks.map((b) {
          final cached = _cached.contains(b.key);
          final downloading = _downloadingKey == b.key;
          return Card(
            child: ListTile(
              minTileHeight: 68,
              leading: Icon(
                cached ? Icons.check_circle : Icons.download_outlined,
                color: cached ? Theme.of(context).colorScheme.primary : null,
              ),
              title: Text(b.arabicName, style: const TextStyle(fontSize: 18)),
              subtitle: downloading
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: _progress > 0 ? _progress : null,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _progress > 0
                              ? 'جارٍ التحميل… ${(_progress * 100).round()}%'
                              : 'جارٍ التحميل من المصدر…',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    )
                  : Text(cached ? 'محمّل على الجهاز' : 'اضغط للتحميل والتصفح'),
              onTap: downloading ? null : () => _open(b),
            ),
          );
        }),
      ],
    );
  }
}

class HadithBookPage extends StatefulWidget {
  const HadithBookPage({super.key, required this.book});

  final HadithBookDef book;

  @override
  State<HadithBookPage> createState() => _HadithBookPageState();
}

class _HadithBookPageState extends State<HadithBookPage> {
  List<Hadith> _hadiths = [];
  bool _loading = true;
  AppFailure? _error;
  String _sectionFilter = '';
  List<String> _favorites = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await hadithService.hadiths(widget.book.key);
      final favs = await database.favorites('hadith');
      if (!mounted) return;
      setState(() {
        _hadiths = items;
        _favorites = favs;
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

  @override
  Widget build(BuildContext context) {
    final sections = <String>{
      ..._hadiths.map((h) => _arabicSection(h.sectionName)),
    }.where((s) => s.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.book.arabicName)),
      body: _loading
          ? const LoadingView('جارٍ فتح الكتاب…')
          : _error != null
          ? ErrorView(failure: _error!, onRetry: _load)
          : Column(
              children: [
                if (sections.isNotEmpty)
                  SizedBox(
                    height: 56,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        FilterChip(
                          label: const Text('الكل'),
                          selected: _sectionFilter.isEmpty,
                          onSelected: (_) =>
                              setState(() => _sectionFilter = ''),
                        ),
                        ...sections.map(
                          (s) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FilterChip(
                              label: Text(s),
                              selected: _sectionFilter == s,
                              onSelected: (_) =>
                                  setState(() => _sectionFilter = s),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _hadiths.length,
                    itemBuilder: (context, i) {
                      final h = _hadiths[i];
                      if (_sectionFilter.isNotEmpty &&
                          _arabicSection(h.sectionName) != _sectionFilter) {
                        return const SizedBox.shrink();
                      }
                      return _HadithCard(
                        hadith: h,
                        bookName: widget.book.arabicName,
                        isFavorite: _favorites.contains(
                          '${widget.book.key}:${h.hadithNumber}',
                        ),
                        onFavorite: () async {
                          await database.toggleFavorite(
                            'hadith',
                            '${widget.book.key}:${h.hadithNumber}',
                          );
                          await _load();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _HadithCard extends StatelessWidget {
  const _HadithCard({
    required this.hadith,
    required this.bookName,
    required this.isFavorite,
    required this.onFavorite,
  });

  final Hadith hadith;
  final String bookName;
  final bool isFavorite;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final section = _arabicSection(hadith.sectionName);
    final reference = section.isEmpty
        ? 'حديث ${hadith.hadithNumber}'
        : '$section · حديث ${hadith.hadithNumber}';
    final full = '$bookName $reference\n\n${hadith.text}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reference, style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            // النص يُعرض كما ورد من المصدر، دون محاولة فصل السند آليًا.
            Text(
              hadith.text,
              style: const TextStyle(fontSize: 19, height: 1.8),
              textAlign: TextAlign.right,
            ),
            if (hadith.grades.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'الدرجة: ${hadith.grades.join(' | ')}',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'نسخ',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: full));
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                  },
                  icon: const Icon(Icons.copy_all_outlined),
                ),
                IconButton(
                  tooltip: 'مشاركة',
                  onPressed: () =>
                      SharePlus.instance.share(ShareParams(text: full)),
                  icon: const Icon(Icons.share_outlined),
                ),
                IconButton(
                  tooltip: 'مفضلة',
                  onPressed: onFavorite,
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: isFavorite
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
