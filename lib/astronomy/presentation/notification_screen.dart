/// إعدادات إشعارات الفلك ومعاينة الأحداث التي قد تُبلّغ عنها. كل حدث يعرض
/// اسمه وتوقيته المحلي بدقته المعلنة وشروط رصده ومنطقته ومصدره الموثّق.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/prefs.dart';
import '../../widgets/common.dart';
import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import '../services/astronomy_notification_scheduler.dart';
import '../services/astronomy_notification_types.dart';
import 'sky_event_card.dart';

class AstronomyNotificationScreen extends StatefulWidget {
  const AstronomyNotificationScreen({
    super.key,
    required this.repository,
    required this.scheduler,
  });

  final AstronomyRepository repository;
  final AstronomyNotificationScheduler scheduler;

  @override
  State<AstronomyNotificationScreen> createState() =>
      _AstronomyNotificationScreenState();
}

class _AstronomyNotificationScreenState
    extends State<AstronomyNotificationScreen> {
  final Map<String, bool> _enabled = {
    for (final category in kAstroNotificationCategories) category.key: false,
  };
  List<SkyEvent> _events = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await Future.wait(
      kAstroNotificationCategories.map(
        (c) => AppPrefs.astroNotificationEnabled(c.key),
      ),
    );
    for (var i = 0; i < kAstroNotificationCategories.length; i++) {
      _enabled[kAstroNotificationCategories[i].key] = entries[i];
    }
    try {
      final events = await widget.repository.upcomingEvents(
        now: DateTime.now(),
        days: 30,
      );
      if (!mounted) return;
      setState(() {
        _events = events;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    for (final entry in _enabled.entries) {
      await AppPrefs.setAstroNotificationEnabled(entry.key, entry.value);
    }
    try {
      final scheduled = await widget.scheduler.sync(
        repository: widget.repository,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            scheduled.isEmpty
                ? 'تم حفظ الإعدادات؛ لا توجد أحداث قابلة للتنبيه حاليًا.'
                : 'تم حفظ الإعدادات وجدولة ${scheduled.length} تنبيهًا محليًا.',
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'حُفظت الإعدادات، لكن تعذّرت جدولة التنبيهات على هذا الجهاز.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('إشعارات الفلك')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          for (final category in kAstroNotificationCategories)
            SwitchListTile(
              title: Text(category.labelAr),
              value: _enabled[category.key] ?? false,
              onChanged: (value) =>
                  setState(() => _enabled[category.key] = value),
            ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'الافتراض مغلق. الاختيارات محفوظة على جهازك فقط، ولا تُرسل بيانات موقعك مع أي إشعار.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('حفظ الإعدادات'),
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),
          SectionTitle('معاينة أحداث الفترة القادمة'),
          const SizedBox(height: 8),
          Text(
            'عندما لا يذكر المصدر ساعة الحدث، يُرسل التنبيه في بداية التاريخ المحلي '
            'مع بيان أن المصدر ذكر التاريخ فقط. لا نخترع ساعة للذروة.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Text(
            'الرؤية المحلية للكسوف لا تُحسب آليًا؛ راجع وصف المصدر في كل حدث.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (_loading)
            const LoadingView('جارٍ جلب الأحداث…')
          else if (_events.isEmpty)
            const EmptyView(
              'لا توجد أحداث موثّقة في الفترة القادمة ضمن البيانات المتاحة.',
              icon: Icons.event_outlined,
            )
          else
            for (final event in _events)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'النوع: ${_enabled[astroCategoryKey(event.category)] == true ? 'مفعّل' : 'غير مفعّل'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: _enabled[astroCategoryKey(event.category)] == true
                          ? scheme.primary
                          : scheme.outline,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SkyEventCard(event: event),
                ],
              ),
        ],
      ),
    );
  }
}
