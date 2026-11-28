/// بطاقة حدث فلكي موثّق على خط زمني رأسي. تحترم دقة الوقت التي ذكرها المصدر:
/// لا تُخترع ساعة لحدث عُرف بتاريخ أو ليلة فقط، وتعرض شروط الرصد والمصدر دائمًا.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/noor_theme.dart';
import '../models/sky_models.dart';
import 'design/sky_design.dart';
import 'design/sky_numbers.dart';
import 'design/sky_palette.dart';
import 'design/sky_painters.dart';

String skyEventDateAr(DateTime local) => SkyNumerals.digits(
  '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}',
);

String skyEventTimeLabel(BuildContext context, SkyEvent event) {
  switch (event.timePrecision) {
    case SkyEventTimePrecision.exactLocal:
      final time = SkyNumerals.digits(
        TimeOfDay.fromDateTime(event.startsAtLocal).format(context),
      );
      return '${skyEventDateAr(event.startsAtLocal)} — $time (توقيت محلي)';
    case SkyEventTimePrecision.sourceNight:
      final end = event.endsAtLocal;
      return end == null
          ? 'ليلة ${skyEventDateAr(event.startsAtLocal)} — لا يوجد وقت محدد في المصدر'
          : 'ليلة ${skyEventDateAr(event.startsAtLocal)} – ${skyEventDateAr(end)} — لا يوجد وقت محدد في المصدر';
    case SkyEventTimePrecision.sourceDateOnly:
      return '${skyEventDateAr(event.startsAtLocal)} — التاريخ في المصدر، بدون وقت محدد';
  }
}

String skyEventCategoryAr(SkyEventCategory category) => switch (category) {
  SkyEventCategory.moonPhase => 'طور القمر',
  SkyEventCategory.meteorShower => 'زخة شهب',
  SkyEventCategory.eclipse => 'كسوف',
  SkyEventCategory.conjunction => 'تقارب',
  SkyEventCategory.observation => 'فرصة رصد',
  SkyEventCategory.season => 'فصل فلكي',
  SkyEventCategory.planetPhenomenon => 'ظاهرة كوكبية',
  SkyEventCategory.riseSet => 'شروق وغروب',
};

String skyEventSourceKindAr(SkyEventSourceKind kind) => switch (kind) {
  SkyEventSourceKind.nasaCatalog => 'كتالوج NASA',
  SkyEventSourceKind.jplHorizons => 'NASA/JPL Horizons',
  SkyEventSourceKind.localCalculation => 'حساب محلي موثّق',
};

class SkyEventCard extends StatelessWidget {
  const SkyEventCard({super.key, required this.event, this.onTap});

  final SkyEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = skyEventColor(event.category);
    return Semantics(
      label: '${event.nameAr}، ${skyEventTimeLabel(context, event)}',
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
                      skyEventCategoryAr(event.category),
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
              const SizedBox(height: 6),
              Text(
                'شروط الرصد: ${event.visibilityConditionsAr}',
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'الرؤية الجغرافية: ${event.geographicVisibilityAr}',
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
                'المصدر (${skyEventSourceKindAr(event.sourceKind)}): '
                '${event.sourceName}',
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
