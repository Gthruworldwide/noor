/// بطاقة حدث فلكي موثّق على خط زمني رأسي. تحترم دقة الوقت التي ذكرها المصدر:
/// لا تُخترع ساعة لحدث عُرف بتاريخ أو ليلة فقط، وتعرض شروط الرصد والمصدر دائمًا.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/noor_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
import '../models/sky_models.dart';
import 'design/sky_design.dart';
import 'design/sky_numbers.dart';
import 'design/sky_palette.dart';
import 'design/sky_painters.dart';

String skyEventDateAr(DateTime local) => SkyNumerals.digits(
  '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}',
);

String skyEventTimeLabel(BuildContext context, SkyEvent event) {
  final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
  switch (event.timePrecision) {
    case SkyEventTimePrecision.exactLocal:
      final time = SkyNumerals.digits(
        TimeOfDay.fromDateTime(event.startsAtLocal).format(context),
      );
      return l10n.eventTimeLocal(skyEventDateAr(event.startsAtLocal), time);
    case SkyEventTimePrecision.sourceNight:
      final end = event.endsAtLocal;
      return end == null
          ? l10n.eventNightSingle(skyEventDateAr(event.startsAtLocal))
          : l10n.eventNightRange(
              skyEventDateAr(end),
              skyEventDateAr(event.startsAtLocal),
            );
    case SkyEventTimePrecision.sourceDateOnly:
      return l10n.eventDateOnly(skyEventDateAr(event.startsAtLocal));
  }
}

String skyEventCategoryLabel(BuildContext context, SkyEventCategory category) {
  final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
  return switch (category) {
    SkyEventCategory.moonPhase => l10n.categoryMoonPhase,
    SkyEventCategory.meteorShower => l10n.categoryMeteorShower,
    SkyEventCategory.eclipse => l10n.categoryEclipse,
    SkyEventCategory.conjunction => l10n.categoryConjunction,
    SkyEventCategory.observation => l10n.categoryObservation,
    SkyEventCategory.season => l10n.categorySeason,
    SkyEventCategory.planetPhenomenon => l10n.categoryPlanetPhenomenon,
    SkyEventCategory.riseSet => l10n.categoryRiseSet,
  };
}

String skyEventSourceKindLabel(BuildContext context, SkyEventSourceKind kind) {
  final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
  return switch (kind) {
    SkyEventSourceKind.nasaCatalog => l10n.sourceNasaCatalog,
    SkyEventSourceKind.jplHorizons => l10n.sourceJplHorizons,
    SkyEventSourceKind.localCalculation => l10n.sourceLocalCalculation,
  };
}

class SkyEventCard extends StatelessWidget {
  const SkyEventCard({super.key, required this.event, this.onTap});

  final SkyEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    final color = skyEventColor(event.category);
    return Semantics(
      label: '${event.nameAr} — ${skyEventTimeLabel(context, event)}',
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: SkyPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  RepaintBoundary(
                    child: SizedBox.square(
                      dimension: 34,
                      child: CustomPaint(
                        painter: SkyEventMarkerPainter(
                          category: event.category,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: color.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      skyEventCategoryLabel(context, event.category),
                      style: TextStyle(color: color, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      event.nameAr,
                      style: const TextStyle(
                        color: NoorColors.sand,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                skyEventTimeLabel(context, event),
                style: const TextStyle(color: NoorColors.sand, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                () {
                  final isAr =
                      Localizations.localeOf(context).languageCode == 'ar';
                  return switch (event.timePrecision) {
                    SkyEventTimePrecision.exactLocal =>
                      isAr
                          ? 'توقيت محسوب محليًا (قد يختلف بدقائق حسب النموذج)'
                          : 'Computed local timestamp (model accuracy may vary by minutes)',
                    SkyEventTimePrecision.sourceNight =>
                      isAr
                          ? 'نافذة/ليلة ذروة تقريبية حسب المصدر (ليس وقتًا دقيقًا)'
                          : 'Approximate source night/window (not an exact timestamp)',
                    SkyEventTimePrecision.sourceDateOnly =>
                      isAr
                          ? 'تاريخ مصدر فقط (لا يوجد وقت دقيق منشور هنا)'
                          : 'Source date only (no exact time published here)',
                  };
                }(),
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.observationConditions(event.visibilityConditionsAr),
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.geographicVisibility(event.geographicVisibilityAr),
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 12,
                ),
              ),
              if (event.noteAr != null) ...[
                const SizedBox(height: 4),
                Text(
                  event.noteAr!,
                  style: const TextStyle(
                    color: SkyPalette.starDust,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                l10n.eventSource(
                  skyEventSourceKindLabel(context, event.sourceKind),
                  event.sourceName,
                ),
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 12,
                ),
              ),
              if (event.sourceUrl.isNotEmpty)
                SelectableText(
                  event.sourceUrl,
                  style: const TextStyle(
                    color: NoorColors.tealLight,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
