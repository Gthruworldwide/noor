/// تعليم الفلك المصري والآثار على حياة الإنسان. يفصل العرض بين «علم مؤكد»
/// و«تفسير تاريخي» و«ادعاء غير موثّق» بشارات واضحة في كل بطاقة.
library;

import 'package:material_ui/material_ui.dart';

import '../data/education_content.dart';
import '../models/education_models.dart';
import '../models/sky_models.dart';

String educationKindAr(EducationClaimKind kind) => switch (kind) {
  EducationClaimKind.verifiedScience => 'علم مؤكد',
  EducationClaimKind.historicalInterpretation => 'تفسير تاريخي',
  EducationClaimKind.unverifiedClaim => 'ادعاء غير موثّق',
};

class EducationScreen extends StatelessWidget {
  const EducationScreen({super.key});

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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final topics = EducationContent.topics();
    return Scaffold(
      appBar: AppBar(title: const Text('التعليم الفلكي')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Text(
              'نفرّق هنا بين ما تؤكده المصادر العلمية، وما كان الناس يعتقدونه تاريخيًا، '
              'وما يُروى من ادعاءات غير موثّقة. لا تُستخدم المادة للتنبؤ.',
            ),
          ),
          const SizedBox(height: 12),
          for (final topic in topics)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ExpansionTile(
                title: Text(topic.titleAr),
                subtitle: Text(topic.summaryAr),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  if (topic.id == 'decans')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'الديكان: ${EducationContent.decanNumbers.join('، ')}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  for (final claim in topic.claims)
                    Semantics(
                      label: '${educationKindAr(claim.kind)}: ${claim.titleAr}',
                      child: Card(
                        color: scheme.surfaceContainerLowest,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _badgeColor(claim.kind, scheme),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  educationKindAr(claim.kind),
                                  style: TextStyle(
                                    color: _badgeText(claim.kind, scheme),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                claim.titleAr,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(claim.bodyAr),
                              if (claim.noteAr != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  claim.noteAr!,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                              if (claim.sourceName.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'المصدر: ${claim.sourceName}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                SelectableText(
                                  claim.sourceUrl,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: scheme.primary),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Text(
            kAstronomyDisclaimer,
            style: TextStyle(color: scheme.primary, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
