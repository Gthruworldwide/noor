import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../astronomy/domain/sky_calculator.dart';
import '../../astronomy/models/sky_models.dart';
import '../../astronomy/presentation/design/sky_dates.dart';
import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/index/presentation/global_index_screen.dart';
import '../../core/models.dart';
import '../../core/navigation/noor_link_bus.dart';
import '../../core/prefs.dart';
import '../../core/quranenc_models.dart';
import '../../core/surah_names.dart';
import '../../core/theme/noor_theme.dart';
import '../../hadith/models/hadith_entry.dart';
import '../../hadith/services/hadith_service.dart';
import '../../widgets/common.dart';
import '../athkar/athkar_data.dart';
import '../search/search_screen.dart';

/// يضيف كلمة «سورة» قبل الاسم فقط إن لم يكن الاسم يبدأ بها أصلًا،
/// حتى لا تظهر «سورة سُورَةُ الْفَاتِحَةِ».
String withSurahPrefix(String name) {
  final plain = name
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
      .trimLeft();
  return plain.startsWith('سورة') ? name : 'سورة $name';
}

/// الصفحة الرئيسية: مدخل موحّد لكل الميزات مع بطاقات سياقية.
class HomeDashboardScreen extends StatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  final ValueNotifier<Duration> _remaining = ValueNotifier(Duration.zero);
  Timer? _ticker;
  DateTime? _nextAt;
  String _nextKey = '';
  bool _prayerLoading = true;

  ({int surah, int ayah})? _lastPosition;
  int? _lastRecitation;

  Ayah? _ayahOfDay;
  String _ayahSurahName = '';
  int _ayahSurahNumber = 1;
  QuranEncPassage? _ayahTranslation;

  HadithEntry? _hadithOfDay;

  AthkarCategoryData? _wirdCategory;
  int _wirdDone = 0;
  int _wirdTotal = 0;

  bool _contentLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPrayer();
    _loadContent();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _remaining.dispose();
    super.dispose();
  }

  Future<void> _loadPrayer() async {
    try {
      final loc = await prayerService.locateDetailed();
      final today = prayerService.today(loc.lat, loc.lng);
      final tomorrow = prayerService.tomorrow(loc.lat, loc.lng);
      final next = prayerService.nextPrayer(today, tomorrow);
      if (!mounted) return;
      setState(() {
        _nextKey = next?.key ?? '';
        _nextAt = next?.time;
        _prayerLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _prayerLoading = false);
    }
    _tick();
  }

  void _tick() {
    final next = _nextAt;
    _remaining.value = next == null
        ? Duration.zero
        : next.difference(DateTime.now());
  }

  Future<void> _loadContent() async {
    final day = DateTime.now().difference(DateTime(2024)).inDays.abs();
    try {
      final saved = await AppPrefs.lastPosition();
      final lastRecitation = await AppPrefs.lastRecitation();

      final surahs = await quranService.surahs();
      Ayah? ayah;
      String surahName = '';
      var surahNumber = 1;
      QuranEncPassage? translation;
      if (surahs.isNotEmpty) {
        final surah = surahs[day % surahs.length];
        final ayahs = await quranService.ayahs(surah.number);
        if (ayahs.isNotEmpty) {
          ayah = ayahs[(day * 7) % ayahs.length];
          surahName = surahNameAr(surah.number);
          surahNumber = surah.number;
          translation = await quranService.quranEncPassage(
            surah.number,
            ayah.numberInSurah,
          );
        }
      }

      HadithEntry? hadith;
      final archive = await HadithService().loadCollection(
        'hadeethenc',
        language: HadithLanguage.arabic,
      );
      final all = <HadithEntry>[
        for (final chapter in archive.collection.chapters) ...chapter.hadiths,
      ];
      if (all.isNotEmpty) hadith = all[day % all.length];

      AthkarCategoryData? wird;
      var wirdDone = 0;
      var wirdTotal = 0;
      final athkar = await const AthkarRepository().load();
      if (athkar.isNotEmpty) {
        final counts = await AppPrefs.athkarProgress();
        wird = athkar[day % athkar.length];
        wirdTotal = wird.items.length;
        wirdDone = wird.items
            .where((item) => (counts[item.id] ?? item.repeat) <= 0)
            .length;
      }

      if (!mounted) return;
      setState(() {
        _lastPosition = saved;
        _lastRecitation = lastRecitation;
        _ayahOfDay = ayah;
        _ayahSurahName = surahName;
        _ayahSurahNumber = surahNumber;
        _ayahTranslation = translation;
        _hadithOfDay = hadith;
        _wirdCategory = wird;
        _wirdDone = wirdDone;
        _wirdTotal = wirdTotal;
        _contentLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _contentLoading = false);
    }
  }

  void _openSearch() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SearchScreen()));
  }

  void _openGlobalIndex() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const GlobalIndexScreen()));
  }

  String _format(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final hijri = SkyHijriDate.fromGregorian(now);
    final moon = const SkyCalculator().moonInfoAt(now);

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final searchBar = _searchBar(context);
          final prayerCard = _prayerCard(context, hijri, moon);
          final ayahTitle = const SectionTitle('آية اليوم');
          final ayahCard = _ayahCard(context);
          final hadithTitle = const SectionTitle('حديث اليوم');
          final hadithCard = _hadithCard(context);
          final wirdTitle = const SectionTitle('وِرد الأذكار');
          final wirdCard = _wirdCard(context);
          final continueTitle = const SectionTitle('متابعة القراءة والاستماع');
          final continueCard = _continueCard(context);

          if (constraints.maxWidth < 800) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                searchBar,
                const SizedBox(height: 14),
                prayerCard,
                const SizedBox(height: 18),
                ayahTitle,
                ayahCard,
                const SizedBox(height: 18),
                hadithTitle,
                hadithCard,
                const SizedBox(height: 18),
                wirdTitle,
                wirdCard,
                const SizedBox(height: 18),
                continueTitle,
                continueCard,
              ],
            );
          }
          // اللابتوب: عمودان متقابلان للبطاقات الثلاث.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchBar,
              const SizedBox(height: 14),
              prayerCard,
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ayahTitle,
                        ayahCard,
                        const SizedBox(height: 18),
                        wirdTitle,
                        wirdCard,
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        hadithTitle,
                        hadithCard,
                        const SizedBox(height: 18),
                        continueTitle,
                        continueCard,
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _searchBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _openSearch,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.search, color: scheme.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ابحث في القرآن والحديث…',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              IconButton(
                tooltip: 'الفهرس الشامل',
                onPressed: _openGlobalIndex,
                icon: Icon(
                  Icons.account_tree_outlined,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _prayerCard(
    BuildContext context,
    SkyHijriDate hijri,
    MoonPhaseInfo moon,
  ) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('الصلاة القادمة', style: theme.textTheme.titleSmall),
                      if (_prayerLoading)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(),
                        )
                      else if (_nextAt == null)
                        Text(
                          'تعذّر تحديد المواقيت',
                          style: theme.textTheme.bodySmall,
                        )
                      else ...[
                        Text(
                          kPrayerNamesAr[_nextKey] ?? _nextKey,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          '${_nextAt!.hour.toString().padLeft(2, '0')}:${_nextAt!.minute.toString().padLeft(2, '0')}',
                          style: theme.textTheme.titleMedium,
                        ),
                        ValueListenableBuilder<Duration>(
                          valueListenable: _remaining,
                          builder: (context, value, _) => Text(
                            'متبقٍ ${_format(value)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  children: [
                    Icon(
                      Icons.nights_stay_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${hijri.year}/${hijri.month}/${hijri.day}',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text('هجري تقريبي', style: theme.textTheme.labelSmall),
                    Text(
                      'قبطي: ${SkyCivilDateLabels.coptic(DateTime.now())}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.brightness_3,
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          moon.nameAr.isEmpty
                              ? 'حالة القمر غير متاحة'
                              : 'القمر: ${moon.nameAr} — إضاءة ${moon.illuminationPercent.round()}%',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => NoorLinkBus.instance.openPrayerTab(),
                  icon: const Icon(Icons.explore_outlined, size: 18),
                  label: const Text('القبلة'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _wirdCard(BuildContext context) {
    final category = _wirdCategory;
    if (category == null) {
      return const Card(
        child: ListTile(title: Text('وِرد الأذكار غير متاح حاليًا')),
      );
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.mosque_outlined),
        title: Text(category.titleAr),
        subtitle: Text('أُنجز $_wirdDone من $_wirdTotal'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => NoorLinkBus.instance.openAthkarCategory(category.id),
      ),
    );
  }

  Widget _ayahCard(BuildContext context) {
    final ayah = _ayahOfDay;
    final translation = _ayahTranslation;
    if (_contentLoading && ayah == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: LinearProgressIndicator(),
        ),
      );
    }
    if (ayah == null) {
      return const Card(
        child: ListTile(title: Text('آية اليوم غير متاحة حاليًا')),
      );
    }
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => NoorLinkBus.instance.openQuranAyah(
          _ayahSurahNumber,
          ayahNumber: ayah.numberInSurah,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                ayah.text,
                style: NoorText.quran(context, size: 22),
                textAlign: TextAlign.right,
              ),
              if (translation != null) ...[
                const SizedBox(height: 10),
                Text(
                  translation.ayah.text,
                  style: const TextStyle(fontFamily: 'Tajawal', height: 1.6),
                ),
                const SizedBox(height: 6),
                Text(
                  '${translation.info.sourceName} · الإصدار ${translation.info.version}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${withSurahPrefix(_ayahSurahName)} · الآية ${ayah.numberInSurah}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.open_in_new, size: 16),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hadithCard(BuildContext context) {
    final hadith = _hadithOfDay;
    if (_contentLoading && hadith == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: LinearProgressIndicator(),
        ),
      );
    }
    if (hadith == null) {
      return const Card(
        child: ListTile(title: Text('حديث اليوم غير متاح حاليًا')),
      );
    }
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => NoorLinkBus.instance.openHadith(
          hadith.sourceId ?? '${hadith.number}',
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                hadith.text,
                style: const TextStyle(fontSize: 17, height: 1.8),
                textAlign: TextAlign.right,
              ),
              if (hadith.hasGrade) ...[
                const SizedBox(height: 8),
                Text(
                  'الدرجة: ${hadith.grade!.label}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
              if (hadith.hasAttribution) ...[
                const SizedBox(height: 4),
                Text(
                  'التخريج: ${hadith.attribution}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'HadeethEnc.com · ${hadith.chapterTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.open_in_new, size: 16),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _continueCard(BuildContext context) {
    final position = _lastPosition;
    final recitation = _lastRecitation;
    if (position == null && recitation == null) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.history),
          title: Text('لا يوجد موضع محفوظ بعد'),
          subtitle: Text('افتح سورة أو شغّل تلاوة ليظهر هنا آخر موضع.'),
        ),
      );
    }
    return Card(
      child: Column(
        children: [
          if (position != null)
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(
                'متابعة القراءة: ${withSurahPrefix(surahNameAr(position.surah))}',
              ),
              subtitle: Text('الآية ${position.ayah}'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => NoorLinkBus.instance.openQuranAyah(
                position.surah,
                ayahNumber: position.ayah,
              ),
            ),
          if (recitation != null)
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: Text(
                'متابعة الاستماع: ${withSurahPrefix(surahNameAr(recitation))}',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => NoorLinkBus.instance.playSurahAudio(recitation),
            ),
        ],
      ),
    );
  }
}
