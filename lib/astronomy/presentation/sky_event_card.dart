/// بطاقة حدث فلكي موثّق. تحترم دقة الوقت التي ذكرها المصدر: لا تُخترع ساعة
/// لحدث عُرف بتاريخ أو ليلة فقط، وتعرض شروط الرصد والمصدر دائمًا.
library;

import 'package:material_ui/material_ui.dart';

import '../models/sky_models.dart';

String skyEventDateAr(DateTime local) =>
    '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';

String skyEventTimeLabel(BuildContext context, SkyEvent event) {
  switch (event.timePrecision) {
    case SkyEventTimePrecision.exactLocal:
      final time = TimeOfDay.fromDateTime(event.startsAtLocal).format(context);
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
  const SkyEventCard({super.key, required this.event});

  final SkyEvent event;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '${event.nameAr}، ${skyEventTimeLabel(context, event)}',
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      skyEventCategoryAr(event.category),
                      style: TextStyle(
                        color: scheme.onSecondaryContainer,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      event.nameAr,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(skyEventTimeLabel(context, event)),
              const SizedBox(height: 6),
              Text('شروط الرصد: ${event.visibilityConditionsAr}'),
              const SizedBox(height: 4),
              Text('الرؤية الجغرافية: ${event.geographicVisibilityAr}'),
              if (event.noteAr != null) ...[
                const SizedBox(height: 4),
                Text(
                  event.noteAr!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'المصدر (${skyEventSourceKindAr(event.sourceKind)}): '
                '${event.sourceName}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (event.sourceUrl.isNotEmpty)
                SelectableText(
                  event.sourceUrl,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
