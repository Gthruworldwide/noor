/// شاشة التراث الفلكي المصري. تُفتح من مدخل الفلك في الإعدادات فقط، وتعرض
/// مادة مُضمّنة محليًا بوسومها الثلاثة، مع تحويل قبطي/dورة سوتيس من المحرك.
library;

import 'package:material_ui/material_ui.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/core/theme/noor_theme.dart';
import 'package:noor/features/astronomy/engine/sky_engine.dart';
import 'package:noor/widgets/common.dart';

import '../data/egyptian_heritage_catalog.dart';
import '../models/education_models.dart';
import '../models/sky_models.dart';
import 'design/sky_dates.dart';
import 'design/sky_design.dart';
import 'design/sky_numbers.dart';
import 'design/sky_painters.dart';
import 'design/sky_palette.dart';

class _HeritageAssetFailure extends AppFailure {
  const _HeritageAssetFailure()
    : super('تعذّرت قراءة مادة الفلك المصري المضمّنة. أعد فتح الشاشة.');
}

class EgyptianHeritageScreen extends StatefulWidget {
  const EgyptianHeritageScreen({super.key, this.bundle});

  /// يُستخدم في الاختبارات لتمرير حزمة أصول بديلة.
  final AssetBundle? bundle;

  @override
  State<EgyptianHeritageScreen> createState() => _EgyptianHeritageScreenState();
}

class _EgyptianHeritageScreenState extends State<EgyptianHeritageScreen> {
  EgyptianHeritageCatalog? _catalog;
  Object? _error;
  bool _loading = true;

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
      final catalog = await EgyptianHeritageCatalog.load(bundle: widget.bundle);
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Color _badgeColor(EducationClaimKind kind, ColorScheme scheme) =>
      switch (kind) {
        EducationClaimKind.verifiedScience => scheme.primaryContainer,
        EducationClaimKind.historicalInterpretation => scheme.tertiaryContainer,
        EducationClaimKind.unverifiedClaim => scheme.errorContainer,
      };

  Color _badgeText(EducationClaimKind kind, ColorScheme scheme) =>
      switch (kind) {
        EducationClaimKind.verifiedScience => scheme.onPrimaryContainer,
        EducationClaimKind.historicalInterpretation =>
          scheme.onTertiaryContainer,
        EducationClaimKind.unverifiedClaim => scheme.onErrorContainer,
      };

  Widget _badge(EducationClaimKind kind, ColorScheme scheme) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: _badgeColor(kind, scheme),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      educationKindAr(kind),
      style: TextStyle(
        color: _badgeText(kind, scheme),
        fontSize: 12,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: SkyPalette.nightStart,
      appBar: AppBar(
        title: const Text('الفلك المصري القديم'),
        backgroundColor: SkyPalette.nightStart,
        foregroundColor: NoorColors.sand,
      ),
      body: SkyBackground(
        child: switch ((_loading, _error, _catalog)) {
          (true, _, _) => const LoadingView(
            'جارٍ قراءة المادة الفلكية المحلية...',
          ),
          (false, _?, _) => ErrorView(
            failure: const _HeritageAssetFailure(),
            onRetry: _load,
          ),
          (false, _, final catalog?) => _content(context, catalog, scheme),
          _ => const LoadingView('جارٍ قراءة المادة الفلكية المحلية...'),
        },
      ),
    );
  }

  Widget _content(
    BuildContext context,
    EgyptianHeritageCatalog catalog,
    ColorScheme scheme,
  ) {
    final exampleDate = DateTime.utc(2026, 11, 28);
    final coptic = SkyEngine.copticFromGregorian(exampleDate);
    const copticExample = CopticDate(year: 1743, month: 1, day: 1);
    final gregorianBack = SkyEngine.gregorianFromCoptic(copticExample);
    final progress = SkyEngine.sothicCycleProgress(coptic.year);
    final monthLabels = List<String>.generate(12, (index) {
      return CopticDate(
        year: coptic.year,
        month: index + 1,
        day: 1,
      ).monthNameAr;
    });
    final seasonLabels = List<String>.generate(4, (index) {
      return CopticDate(
        year: coptic.year,
        month: index == 3 ? 13 : index * 4 + 1,
        day: 1,
      ).seasonAr;
    });
    final seasonIndex = coptic.month == 13 ? 3 : (coptic.month - 1) ~/ 4;
    final sirius = SkyEngine.siriusHeliacalRising(
      year: exampleDate.year,
      latitudeDeg: 30.0444,
    );
    final yearStart = DateTime.utc(exampleDate.year);
    final yearEnd = DateTime.utc(exampleDate.year + 1);
    final siriusProgress = sirius == null
        ? null
        : (sirius.dateUtc.difference(yearStart).inDays /
                  yearEnd.difference(yearStart).inDays)
              .clamp(0.0, 1.0)
              .toDouble();
    final text = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(catalog.scope, style: text.bodyMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final kind in EducationClaimKind.values)
                      _badge(kind, scheme),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'تاريخ لقطة المصادر: ${catalog.retrieved}. لا نتنبأ بالمناخ '
                  'أو بالرؤية في ليلة بعينها.',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  kAstronomyDisclaimer,
                  style: text.bodySmall?.copyWith(color: scheme.primary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SkyPanel(
            padding: const EdgeInsets.all(14),
            semanticsLabel:
                'عجلة التقويم القبطي: الشهر الحالي '
                '${coptic.monthNameAr}، الفصل ${coptic.seasonAr}؛ '
                'موضع دورة سوتيس ${SkyNumerals.percent(progress * 100)}. '
                'لا تنبؤ في العجلة.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'التقويم القبطي — حساب محلي',
                  subtitle: 'اثنا عشر شهرًا، ثلاثة فصول، وأيام نسيئة مرسومة',
                ),
                Text(
                  'الميلادي ${SkyCivilDateLabels.gregorian(exampleDate)} '
                  '→ القبطي $coptic (${coptic.seasonAr})',
                  style: text.bodyMedium?.copyWith(color: NoorColors.sand),
                ),
                const SizedBox(height: 4),
                Text(
                  'القبطي $copticExample → الميلادي '
                  '${SkyCivilDateLabels.gregorian(gregorianBack)}',
                  style: text.bodyMedium?.copyWith(color: NoorColors.sand),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Semantics(
                    label:
                        'رسم عجلة التقويم القبطي: الفصول الأربعة والأشهر '
                        'الاثنا عشر والأيام النسيئة وقوس دورة سوتيس',
                    child: RepaintBoundary(
                      child: SizedBox.square(
                        dimension: 240,
                        child: CustomPaint(
                          painter: SkyCalendarWheelPainter(
                            currentMonth: coptic.month,
                            seasonIndex: seasonIndex,
                            sothicProgress: progress,
                            monthLabels: monthLabels,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    for (var index = 0; index < seasonLabels.length; index++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: SkyCalendarWheelPainter.seasonColor(index),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            seasonLabels[index],
                            style: text.bodySmall?.copyWith(
                              color: NoorColors.sand,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _badge(EducationClaimKind.historicalInterpretation, scheme),
                const SizedBox(height: 6),
                Text(
                  'دورة سوتيس التقديرية: ${SkyEngine.sothicCycleYears} سنة؛ '
                  'موضع السنة المذكورة من الدورة: '
                  '${SkyNumerals.percent(progress * 100)}. '
                  'هذا تصنيف تاريخي للتقويم، لا تنبؤ.',
                  style: text.bodySmall?.copyWith(color: NoorColors.sand),
                ),
              ],
            ),
          ),
          SkyPanel(
            padding: const EdgeInsets.all(14),
            semanticsLabel: sirius == null
                ? 'شريط الشعرى الزمني: لا يوجد تقدير محسوب'
                : 'شريط الشعرى الزمني: تقدير نموذجي في '
                      '${SkyCivilDateLabels.gregorian(sirius.dateUtc)} بالتوقيت العالمي',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  eyebrow: 'الشعرى اليمانية',
                  title: 'الموضع التقديري للشعرى',
                  subtitle: 'معيار منشور وقيود هندسية، بلا وعد برؤية',
                ),
                if (sirius == null)
                  Text(
                    'لا يوجد تقدير محسوب لهذه السنة في البيانات المتاحة.',
                    style: text.bodyMedium?.copyWith(color: NoorColors.sand),
                  )
                else ...[
                  Text(
                    'التقدير النموذجي: '
                    '${SkyCivilDateLabels.gregorian(sirius.dateUtc)} (UTC)',
                    style: text.bodyMedium?.copyWith(color: NoorColors.sand),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sirius.noteAr,
                    style: text.bodySmall?.copyWith(color: SkyPalette.starDust),
                  ),
                  const SizedBox(height: 6),
                  SourceBadge(source: sirius.criterion.sourceName),
                  SelectableText(
                    sirius.criterion.sourceUrl,
                    style: text.bodySmall?.copyWith(
                      color: NoorColors.tealLight,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Semantics(
                  label:
                      'شريط زمني أفقي لطلوع الشعرى التقديري؛ '
                      'العلامة تأتي من تقدير المحرك فقط',
                  child: RepaintBoundary(
                    child: SizedBox(
                      height: 72,
                      child: CustomPaint(
                        painter: SkySiriusTimelinePainter(
                          progress: siriusProgress,
                          hasEstimate: sirius != null,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final entry in catalog.entries)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ExpansionTile(
                initiallyExpanded: entry.id == 'sirius-heliacal-rising',
                title: Text(entry.titleAr),
                subtitle: _badge(entry.kind, scheme),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  Text(entry.bodyAr),
                  const SizedBox(height: 8),
                  for (final highlight in entry.highlights) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• '),
                        Expanded(child: Text(highlight)),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  const SizedBox(height: 6),
                  Text('المصادر:', style: text.bodySmall),
                  for (final source in catalog.sourcesOf(entry)) ...[
                    Text(
                      '${source.publisher} — ${source.title}',
                      style: text.bodySmall,
                    ),
                    SelectableText(
                      source.url,
                      style: text.bodySmall?.copyWith(color: scheme.primary),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
