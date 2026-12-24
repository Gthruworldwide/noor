import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';
import '../../core/arabic.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/models.dart';
import '../../core/navigation/noor_link_bus.dart';
import '../../core/prefs.dart';
import '../../core/surah_names.dart';
import '../../core/surah_names_en.dart';
import '../../core/surah_names_latin.dart';
import '../../core/theme/noor_theme.dart';
import '../../services/quran_service.dart';
import '../../widgets/common.dart';
import 'quran_enc_card.dart';

/// أسماء وعدد آيات الكتالوج متاحة من الأصل حتى لو فشلت مزامنة نص المصحف.
List<Surah> catalogSurahs(BuildContext context) {
  final isEn = Localizations.localeOf(context).languageCode == 'en';
  return [
    for (final m in kSurahCatalog)
      Surah(
        number: m.number,
        name: isEn ? surahNameEnDisplay(m.number) : m.name,
        englishName: surahNameEn(m.number),
        ayahCount: m.ayahCount,
        revelationType: m.revelationType,
      ),
  ];
}

enum _QuranBrowseMode { surahs, juz, pages }

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  List<Surah> _surahs = [];
  Map<int, QuranAyahHit> _juzStarts = const {};
  Map<int, QuranAyahHit> _pageStarts = const {};
  AppFailure? _error;
  bool _loading = true;
  ({int surah, int ayah})? _last;
  _QuranBrowseMode _mode = _QuranBrowseMode.surahs;
  final TextEditingController _search = TextEditingController();
  String _query = '';
  List<QuranAyahHit> _ayahHits = const [];
  bool _searching = false;
  late final NoorLinkBus _bus;

  @override
  void initState() {
    super.initState();
    _bus = NoorLinkBus.instance;
    _bus.addListener(_onLink);
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumeLink());
    _load();
  }

  @override
  void dispose() {
    _bus.removeListener(_onLink);
    _search.dispose();
    super.dispose();
  }

  void _onLink() => _consumeLink();

  /// يستهلك نية فتح آية ويذهب إلى قارئ السورة.
  void _consumeLink() {
    if (!mounted) return;
    final intent = _bus.consume<OpenQuranAyahIntent>();
    if (intent == null) return;
    _open(intent.surahId.clamp(1, 114), ayah: intent.ayahNumber);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final surahs = await quranService.surahsFromBundle();
      final last = await AppPrefs.lastPosition();
      final juz = await quranService.juzStarts();
      final pages = await quranService.pageStarts();
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _last = last;
        _juzStarts = juz;
        _pageStarts = pages;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _surahs = catalogSurahs(context);
        _loading = false;
        _error = e is AppFailure ? e : const StorageFailure();
      });
    }
  }

  void _open(int surah, {int? ayah}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SurahReaderPage(surahNumber: surah, jumpToAyah: ayah),
      ),
    );
  }

  Future<void> _onSearchChanged(String v) async {
    setState(() => _query = v);
    final q = ArabicText.normalize(v);
    if (q.length < 2) {
      setState(() {
        _ayahHits = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    final hits = await quranService.searchAyahs(v, limit: 40);
    if (!mounted) return;
    if (_query != v) return;
    setState(() {
      _ayahHits = hits;
      _searching = false;
    });
  }

  List<Surah> get _filteredSurahs {
    final q = ArabicText.normalize(_query);
    if (q.isEmpty) return _surahs;
    return _surahs.where((s) {
      final name = ArabicText.normalize(surahNameAr(s.number));
      final plain = ArabicText.normalize(s.name);
      return name.contains(q) ||
          plain.contains(q) ||
          s.number.toString() == _query.trim();
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_loading) {
      return LoadingView(l10n.loadingMushaf('100'));
    }
    final hasQuery = ArabicText.normalize(_query).length >= 2;
    return Column(
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.mushafUpdateFailed,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text(l10n.retry),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            controller: _search,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'ابحث في الآيات أو السور…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        _onSearchChanged('');
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              isDense: true,
            ),
          ),
        ),
        if (!hasQuery) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: SegmentedButton<_QuranBrowseMode>(
              segments: const [
                ButtonSegment(
                  value: _QuranBrowseMode.surahs,
                  label: Text('السور'),
                  icon: Icon(Icons.menu_book_outlined),
                ),
                ButtonSegment(
                  value: _QuranBrowseMode.juz,
                  label: Text('الأجزاء'),
                  icon: Icon(Icons.layers_outlined),
                ),
                ButtonSegment(
                  value: _QuranBrowseMode.pages,
                  label: Text('الصفحات'),
                  icon: Icon(Icons.auto_stories_outlined),
                ),
              ],
              selected: {_mode},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
          ),
          if (_last != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _open(_last!.surah, ayah: _last!.ayah),
                  icon: const Icon(Icons.bookmark_outlined),
                  label: Text(
                    'متابعة الختمة — ${surahNameAr(_last!.surah)}، الآية ${_last!.ayah}',
                  ),
                ),
              ),
            ),
        ],
        if (_searching)
          const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          ),
        Expanded(child: hasQuery ? _buildSearchResults() : _buildBrowseList()),
      ],
    );
  }

  Widget _buildSearchResults() {
    final surahMatches = _filteredSurahs;
    final hits = _ayahHits;
    if (surahMatches.isEmpty && hits.isEmpty && !_searching) {
      return const Center(child: Text('لا توجد نتائج'));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        if (surahMatches.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Text('السور', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ...surahMatches.map(
            (s) => Card(
              child: ListTile(
                leading: CircleAvatar(child: Text('${s.number}')),
                title: Text(_surahTitle(s.number)),
                subtitle: Text(_ayahCountLabel(s)),
                onTap: () => _open(s.number),
              ),
            ),
          ),
        ],
        if (hits.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(
              'الآيات (${hits.length})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ...hits.map(
            (h) => Card(
              child: ListTile(
                title: Text(
                  _surahTitle(h.surahNumber),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${h.text}\nالآية ${h.ayahNumber} • الصفحة ${h.page} • الجزء ${h.juz}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
                onTap: () => _open(h.surahNumber, ayah: h.ayahNumber),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBrowseList() {
    switch (_mode) {
      case _QuranBrowseMode.surahs:
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          itemCount: _surahs.length,
          itemBuilder: (context, i) {
            final s = _surahs[i];
            final isEn = Localizations.localeOf(context).languageCode == 'en';
            return Card(
              child: ListTile(
                minTileHeight: 66,
                leading: CircleAvatar(child: Text('${s.number}')),
                title: Text(
                  _surahTitle(s.number),
                  style: const TextStyle(fontSize: 18),
                ),
                subtitle: Text(
                  _surahSubtitle(s),
                  textDirection: isEn ? TextDirection.ltr : TextDirection.rtl,
                  textAlign: isEn ? TextAlign.left : TextAlign.right,
                ),
                onTap: () => _open(s.number),
              ),
            );
          },
        );
      case _QuranBrowseMode.juz:
        final items = List<int>.generate(30, (i) => i + 1);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final j = items[i];
            final start = _juzStarts[j];
            final label = start == null ? 'الجزء $j' : 'الجزء $j';
            final sub = start == null
                ? ''
                : 'يبدأ من ${surahNameAr(start.surahNumber)} — الآية ${start.ayahNumber}';
            return Card(
              child: ListTile(
                minTileHeight: 64,
                leading: CircleAvatar(child: Text('$j')),
                title: Text(label, style: const TextStyle(fontSize: 18)),
                subtitle: sub.isEmpty ? null : Text(sub),
                onTap: start == null
                    ? null
                    : () => _open(start.surahNumber, ayah: start.ayahNumber),
              ),
            );
          },
        );
      case _QuranBrowseMode.pages:
        final items = List<int>.generate(604, (i) => i + 1);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final p = items[i];
            final start = _pageStarts[p];
            final sub = start == null
                ? ''
                : '${surahNameAr(start.surahNumber)} — الآية ${start.ayahNumber}';
            return Card(
              child: ListTile(
                minTileHeight: 56,
                leading: CircleAvatar(
                  child: Text('$p', style: const TextStyle(fontSize: 13)),
                ),
                title: Text('الصفحة $p', style: const TextStyle(fontSize: 17)),
                subtitle: sub.isEmpty ? null : Text(sub),
                onTap: start == null
                    ? null
                    : () => _open(start.surahNumber, ayah: start.ayahNumber),
              ),
            );
          },
        );
    }
  }

  bool _isEnglish(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'en';

  String _surahTitle(int number) =>
      surahDisplayTitle(number, isEnglish: _isEnglish(context));

  String _ayahCountLabel(Surah s) =>
      surahAyahCountLabel(s.ayahCount, isEnglish: _isEnglish(context));

  /// مثال عربي: «7 آيات · مكية»، وبالإنجليزية: «7 verses · Meccan».
  String _surahSubtitle(Surah s) =>
      surahSubtitleLabel(s, isEnglish: _isEnglish(context));
}

/// اسم السورة للعرض حسب لغة الواجهة: العربي من كتالوج المصحف، والإنجليزي
/// من الأسماء الإنجليزية الرسمية.
String surahDisplayTitle(int number, {required bool isEnglish}) =>
    isEnglish ? surahNameEnDisplay(number) : surahNameAr(number);

/// صياغة عدد الآيات بالعربية أو الإنجليزية مع مراعاة المفرد والمثنى والجمع.
String surahAyahCountLabel(int count, {required bool isEnglish}) {
  if (isEnglish) return count == 1 ? '1 verse' : '$count verses';
  if (count == 2) return '2 آيتان';
  final isPlural = count >= 3 && count <= 10;
  return '$count ${isPlural ? 'آيات' : 'آية'}';
}

/// النص الفرعي لبطاقة السورة بالترتيب المناسب للعرض من اليمين لليسار:
/// «7 آيات · مكية» بالعربية و«7 verses · Meccan» بالإنجليزية.
String surahSubtitleLabel(Surah s, {required bool isEnglish}) {
  final countLabel = surahAyahCountLabel(s.ayahCount, isEnglish: isEnglish);
  final revelation = isEnglish
      ? (s.revelationType == 'Meccan'
            ? 'Meccan'
            : s.revelationType == 'Medinan'
            ? 'Medinan'
            : s.revelationType)
      : (s.revelationType == 'Meccan'
            ? 'مكية'
            : s.revelationType == 'Medinan'
            ? 'مدنية'
            : s.revelationType);
  return '$countLabel · $revelation';
}

class SurahReaderPage extends StatefulWidget {
  const SurahReaderPage({
    super.key,
    required this.surahNumber,
    this.jumpToAyah,
  });

  final int surahNumber;
  final int? jumpToAyah;

  @override
  State<SurahReaderPage> createState() => _SurahReaderPageState();
}

class _SurahReaderPageState extends State<SurahReaderPage> {
  List<Ayah> _ayahs = [];
  List<Ayah> _enAyahs = [];
  String _surahName = '';
  SurahInfo? _surahInfo;
  double _fontSize = 26;
  bool _loading = true;
  AppFailure? _error;
  final ScrollController _scroll = ScrollController();
  final GlobalKey _targetKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    try {
      final size = await AppPrefs.quranFontSize();
      final name = isEn
          ? surahNameEnDisplay(widget.surahNumber)
          : surahNameAr(widget.surahNumber);
      final ayahs = await quranService.ayahsFromBundle(
        widget.surahNumber,
        normalized: true,
      );
      if (ayahs.isEmpty) {
        throw StateError('لا توجد آيات محفوظة لهذه السورة');
      }
      final enAyahs = isEn
          ? await quranService.enAyahsFromBundle(widget.surahNumber)
          : <Ayah>[];
      final info = await quranService.surahInfo(widget.surahNumber);
      if (!mounted) return;
      setState(() {
        _ayahs = ayahs;
        _enAyahs = enAyahs;
        _surahName = name;
        _surahInfo = info;
        _fontSize = size;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _surahName = isEn
            ? surahNameEnDisplay(widget.surahNumber)
            : surahNameAr(widget.surahNumber);
        _loading = false;
        _error = e is AppFailure ? e : const StorageFailure();
      });
      return;
    }
    final target = widget.jumpToAyah;
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _targetKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          alignment: 0.25,
        );
      }
    });
  }

  Future<void> _changeFont(double delta) async {
    final next = (_fontSize + delta).clamp(18.0, 48.0);
    setState(() => _fontSize = next);
    await AppPrefs.setQuranFontSize(next);
  }

  String? _englishText(int numberInSurah) {
    try {
      return _enAyahs.firstWhere((e) => e.numberInSurah == numberInSurah).text;
    } catch (_) {
      return null;
    }
  }

  static const Set<String> _searchStopwords = {
    'الله',
    'في',
    'من',
    'على',
    'الى',
    'إلى',
    'الذين',
    'التي',
    'الذي',
    'ما',
    'لا',
    'هو',
    'هم',
    'عن',
    'ان',
    'أن',
    'إن',
    'كان',
    'كانوا',
    'يا',
  };

  /// كلمة مفتاحية من نص الآية لبحث HadeethEnc؛ لا تُعدّل النص المعروض.
  String _relatedKeyword(Ayah ayah) {
    final words = ArabicText.normalize(ayah.text)
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3 && !_searchStopwords.contains(w))
        .toList();
    if (words.isEmpty) return surahNameAr(widget.surahNumber);
    words.sort((a, b) => b.length.compareTo(a.length));
    return words.first;
  }

  void _listenToSurah() {
    NoorLinkBus.instance.playSurahAudio(widget.surahNumber);
  }

  void _openRelatedHadiths(String keyword) {
    NoorLinkBus.instance.searchHadith(keyword);
  }

  static String _stripHtml(String input) {
    var t = input.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    t = t.replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n');
    t = t.replaceAll(RegExp(r'<[^>]+>'), '');
    t = t
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    t = t.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return t;
  }

  Future<void> _showSurahInfo() async {
    final info = _surahInfo;
    final revelation = info?.revelationPlaceAr.isNotEmpty == true
        ? info!.revelationPlaceAr
        : (info?.revelationType == 'Medinan' ? 'مدنية' : 'مكية');
    final ayahCount = info?.ayahCount ?? _ayahs.length;
    final summary = _stripHtml(info?.summary ?? '');
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(
            _surahName.isEmpty ? surahNameAr(widget.surahNumber) : _surahName,
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _infoRow('مكان النزول', revelation),
                _infoRow('عدد الآيات', '$ayahCount'),
                if (info != null && info.pageStart > 0)
                  _infoRow('الصفحات', '${info.pageStart} - ${info.pageEnd}'),
                if (info != null && info.juzStart > 0)
                  _infoRow(
                    'الأجزاء',
                    info.juzStart == info.juzEnd
                        ? '${info.juzStart}'
                        : '${info.juzStart} - ${info.juzEnd}',
                  ),
                const SizedBox(height: 12),
                const Text(
                  'نبذة عن السورة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  summary.isNotEmpty ? summary : 'النبذة التفصيلية غير متوفرة حاليًا في الحزمة المحلية، وتتوفر البيانات الأساسية للسورة أعلاه.',
                  style: const TextStyle(height: 1.6),
                ),
                if (info?.source.isNotEmpty == true) ...[
                  const SizedBox(height: 10),
                  Text(
                    'المصدر: ${info!.source}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  Future<void> _showTafsirSheet(Ayah a) async {
    await quranService.saveLastPosition(widget.surahNumber, a.numberInSurah);
    final raw = await quranService.tafsirFor(
      widget.surahNumber,
      a.numberInSurah,
    );
    final tafsir = _stripHtml(raw ?? '');
    final quranEncPassage = await quranService.quranEncPassage(
      widget.surahNumber,
      a.numberInSurah,
    );
    if (!mounted) return;
    final surahName = _surahName.isEmpty
        ? surahNameAr(widget.surahNumber)
        : _surahName;
    final ref = '$surahName — الآية ${a.numberInSurah}';
    final quranEncCopy = quranEncPassage == null
        ? ''
        : '\n\n${quranEncPassage.info.attributionAr}\n${quranEncPassage.ayah.text}'
              '${quranEncPassage.ayah.footnotes == null ? '' : '\n\nالحواشي:\n${quranEncPassage.ayah.footnotes}'}';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.62,
          minChildSize: 0.35,
          maxChildSize: 0.92,
          builder: (ctx, scrollController) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ref,
                  style: Theme.of(ctx).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(ctx)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          a.text,
                          style: NoorText.quran(ctx, size: 22),
                          textAlign: TextAlign.right,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'التفسير الميسر',
                        style: Theme.of(ctx).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tafsir.isNotEmpty ? tafsir : 'التفسير غير متوفر لهذه الآية في الحزمة المحلية الحالية.',
                        style: const TextStyle(height: 1.7, fontSize: 16),
                      ),
                      if (tafsir.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'المصدر: التفسير الميسر — مجمع الملك فهد لطباعة المصحف الشريف (عبر Quran.com API)',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ],
                      if (quranEncPassage != null) ...[
                        const SizedBox(height: 18),
                        QuranEncTranslationCard(passage: quranEncPassage),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _listenToSurah();
                        },
                        icon: const Icon(Icons.headphones_outlined),
                        label: const Text('استماع للسورة'),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openRelatedHadiths(_relatedKeyword(a));
                        },
                        icon: const Icon(Icons.library_books_outlined),
                        label: const Text('أحاديث ذات صلة'),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final text =
                              '$ref\n\n${a.text}\n\nالتفسير الميسر:\n${tafsir.isNotEmpty ? tafsir : "غير متوفر"}$quranEncCopy';
                          await Clipboard.setData(ClipboardData(text: text));
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(content: Text('تم النسخ')),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_outlined),
                        label: const Text('نسخ'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final text =
                              '$ref\n\n${a.text}\n\nالتفسير الميسر:\n${tafsir.isNotEmpty ? tafsir : "غير متوفر"}$quranEncCopy';
                          await SharePlus.instance.share(
                            ShareParams(text: text),
                          );
                        },
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('مشاركة'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final dir = isEn ? TextDirection.ltr : TextDirection.rtl;
    return Scaffold(
      appBar: AppBar(
        title: Text(_surahName),
        actions: [
          IconButton(
            tooltip: 'استماع للسورة',
            onPressed: _listenToSurah,
            icon: const Icon(Icons.headphones_outlined),
          ),
          IconButton(
            tooltip: 'أحاديث ذات صلة',
            onPressed: () =>
                _openRelatedHadiths(surahNameAr(widget.surahNumber)),
            icon: const Icon(Icons.library_books_outlined),
          ),
          IconButton(
            tooltip: 'نبذة عن السورة',
            onPressed: _loading ? null : _showSurahInfo,
            icon: const Icon(Icons.info_outline),
          ),
          IconButton(
            tooltip: l10n.decreaseFont,
            onPressed: () => _changeFont(-2),
            icon: const Icon(Icons.text_decrease),
          ),
          IconButton(
            tooltip: l10n.increaseFont,
            onPressed: () => _changeFont(2),
            icon: const Icon(Icons.text_increase),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView('جارٍ فتح السورة…')
          : _error != null
          ? ErrorView(failure: _error!, onRetry: _load)
          : ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              itemCount: _ayahs.length,
              itemBuilder: (context, i) {
                final a = _ayahs[i];
                final isTarget = a.numberInSurah == widget.jumpToAyah;
                final enText = isEn ? _englishText(a.numberInSurah) : null;
                return Container(
                  key: isTarget ? _targetKey : null,
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: isTarget ? const EdgeInsets.all(8) : EdgeInsets.zero,
                  decoration: isTarget
                      ? BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer
                              .withValues(alpha: .6),
                          borderRadius: BorderRadius.circular(12),
                        )
                      : null,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showTafsirSheet(a),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: dir == TextDirection.rtl
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                ...ArabicText.highlightSpans(
                                  a.text,
                                  '',
                                  NoorText.quran(context, size: _fontSize),
                                  NoorText.quran(context, size: _fontSize),
                                ),
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primaryContainer,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text('${a.numberInSurah}'),
                                  ),
                                ),
                              ],
                            ),
                            textAlign: dir == TextDirection.rtl
                                ? TextAlign.right
                                : TextAlign.left,
                          ),
                          if (enText != null && enText.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                              ),
                              child: Text(
                                enText,
                                style: TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: _fontSize * 0.62,
                                  height: 1.5,
                                  color: Theme.of(context).colorScheme.onSurface
                                      .withValues(alpha: 0.8),
                                  fontStyle: FontStyle.italic,
                                ),
                                textAlign: TextAlign.left,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
