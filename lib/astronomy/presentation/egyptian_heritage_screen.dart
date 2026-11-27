/// شاشة التراث الفلكي المصري. تُفتح من مدخل الفلك في الإعدادات فقط، وتعرض
/// مادة مُضمّنة محليًا بوسومها الثلاثة، مع تحويل قبطي/dورة سوتيس من المحرك.
library;

import 'package:material_ui/material_ui.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/features/astronomy/engine/engine.dart' as engine;
import 'package:noor/widgets/common.dart';

import '../data/egyptian_heritage_catalog.dart';
import '../models/education_models.dart';
import '../models/sky_models.dart';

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
      appBar: AppBar(title: const Text('الفلك المصري القديم')),
      body: switch ((_loading, _error, _catalog)) {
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
    );
  }

  Widget _content(
    BuildContext context,
    EgyptianHeritageCatalog catalog,
    ColorScheme scheme,
  ) {
    final exampleDate = DateTime.utc(2026, 11, 28);
    final coptic = engine.copticFromGregorian(exampleDate);
    final copticExample = const engine.CopticDate(year: 1743, month: 1, day: 1);
    final gregorianBack = engine.gregorianFromCoptic(copticExample);
    final progress = engine.sothicCycleProgress(coptic.year);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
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
              Text(
                catalog.scope,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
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
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              Text(
                kAstronomyDisclaimer,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'التقويم القبطي — حساب محلي',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'الميلادي ${exampleDate.toIso8601String().substring(0, 10)} '
                  '→ القبطي $coptic (${coptic.seasonAr})',
                ),
                const SizedBox(height: 4),
                Text(
                  'القبطي $copticExample → الميلادي '
                  '${gregorianBack.toIso8601String().substring(0, 10)}',
                ),
                const SizedBox(height: 8),
                _badge(EducationClaimKind.historicalInterpretation, scheme),
                const SizedBox(height: 6),
                Text(
                  'دورة سوتيس التقديرية: ${engine.sothicCycleYears} سنة؛ '
                  'موضع السنة المذكورة من الدورة: '
                  '${(progress * 100).toStringAsFixed(1)}٪. '
                  'هذا تصنيف تاريخي للتقويم، لا تنبؤ.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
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
                Text('المصادر:', style: Theme.of(context).textTheme.bodySmall),
                for (final source in catalog.sourcesOf(entry)) ...[
                  Text(
                    '${source.publisher} — ${source.title}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  SelectableText(
                    source.url,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.primary),
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
