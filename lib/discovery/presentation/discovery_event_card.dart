/// بطاقة حدث موثّق في التغذية اليومية. تعرض المصدر والدقة دون ادّعاء رؤية.
library;

import 'package:material_ui/material_ui.dart';

import '../models/discovery_models.dart';
import '../services/daily_discovery_engine.dart';

class DiscoveryEventCard extends StatelessWidget {
  const DiscoveryEventCard({super.key, required this.view});

  final DiscoveryEventView view;

  @override
  Widget build(BuildContext context) {
    final event = view.event;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.titleAr,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(discoveryCategoryAr(event.category)),
            Text(event.timeLabelAr),
            Text(discoveryConfidenceAr(event.scientificConfidence)),
            if (view.locallyVisible)
              const Text('وصف المصدر يذكر منطقتك المختارة صراحةً.'),
            if (!view.locallyVisible)
              const Text(
                'لم يطابق وصف المصدر منطقتك المختارة؛ لا ادّعاء رؤية.',
              ),
            const SizedBox(height: 8),
            Text(event.descriptionAr),
            const SizedBox(height: 6),
            Text('شروط الرصد: ${event.visibilityConditionsAr}'),
            const SizedBox(height: 4),
            Text('الرؤية الجغرافية: ${event.visibilityRegionAr}'),
            const SizedBox(height: 4),
            Text('المصدر: ${event.sourceName} — ${event.sourceUrl}'),
          ],
        ),
      ),
    );
  }
}
