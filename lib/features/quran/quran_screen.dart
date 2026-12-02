import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../core/arabic.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/models.dart';
import '../../core/prefs.dart';
import '../../core/surah_names.dart';
import '../../core/surah_names_en.dart';
import '../../core/surah_names_latin.dart';
import '../../core/theme/noor_theme.dart';
import '../../widgets/common.dart';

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

class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  List<Surah> _surahs = [];
  AppFailure? _error;
  double _progress = 0;
  bool _loading = true;
  ({int surah, int ayah})? _last;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _progress = 0;
    });
    try {
      await quranService.ensureCached(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      final surahs = await quranService.surahs();
      final last = await AppPrefs.lastPosition();
      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _last = last;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // لا نفقد قائمة السور عند فشل الشبكة: الأسماء من الكتالوج المحلي.
        _surahs = catalogSurahs(context);
        _loading = false;
        _error = e is AppFailure ? e : const ServerFailure();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_loading) {
      return LoadingView(
        l10n.loadingMushaf((_progress * 100).toInt().toString()),
      );
    }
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
        if (_last != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _open(_last!.surah, ayah: _last!.ayah),
                icon: const Icon(Icons.bookmark_outlined),
                label: Text(
                  l10n.continueReading(
                    surahNameAr(_last!.surah),
                    _last!.ayah.toString(),
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
            itemCount: _surahs.length,
            itemBuilder: (context, i) {
              final s = _surahs[i];
              final isEn = Localizations.localeOf(context).languageCode == 'en';
              return Card(
                child: ListTile(
                  minTileHeight: 66,
                  leading: CircleAvatar(child: Text('${s.number}')),
                  title: Text(
                    isEn ? surahNameEnDisplay(s.number) : surahNameAr(s.number),
                    style: const TextStyle(fontSize: 18),
                  ),
                  subtitle: Text('${s.ayahCount} آية · ${s.revelationType}'),
                  onTap: () => _open(s.number),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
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
      // اسم موحّد من جدول الـ114 بحسب اللغة المختارة.
      final name = isEn
          ? surahNameEnDisplay(widget.surahNumber)
          : surahNameAr(widget.surahNumber);
      final ayahs = await quranService
          .ayahs(widget.surahNumber)
          .timeout(const Duration(seconds: 5));
      if (ayahs.isEmpty) {
        throw StateError('لا توجد آيات محفوظة لهذه السورة');
      }
      // تُحمل ترجمة Sahih International فقط عند اختيار الإنجليزية، من الأصل المحلي دون شبكة.
      final enAyahs = isEn
          ? await quranService
                .enAyahs(widget.surahNumber)
                .timeout(const Duration(seconds: 5))
          : <Ayah>[];
      if (!mounted) return;
      setState(() {
        _ayahs = ayahs;
        _enAyahs = enAyahs;
        _surahName = name;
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
      final context = _targetKey.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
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

  /// translation للآية الحالية حسب رقمها في السورة، أو null إن لم تتوفر.
  String? _englishText(int numberInSurah) {
    try {
      return _enAyahs.firstWhere((e) => e.numberInSurah == numberInSurah).text;
    } catch (_) {
      return null;
    }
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
                  child: GestureDetector(
                    onTap: () async {
                      await quranService.saveLastPosition(
                        widget.surahNumber,
                        a.numberInSurah,
                      );
                    },
                    child: Column(
                      crossAxisAlignment: dir == TextDirection.rtl
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        // النص العثماني العربي أولًا (أبدًا لا يُعدّل).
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
                          // ترجمة Sahih International الرسمية مباشرة تحت النص العربي.
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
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
                );
              },
            ),
    );
  }
}
