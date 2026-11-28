/// متصفح أحداث السنة شهرًا بشهر، مع فلترة حسب النوع وتذكير محلي اختياري.
/// كل رقم وتوقيت يأتي من المحرك المحلي أو من لقطة ناسا الثابتة؛ لا إدخال
/// يدوي للحدث ولا تفسير تنجيمي.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../../widgets/common.dart';
import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import '../services/astronomy_location.dart';
import '../services/astronomy_notification_scheduler.dart';
import 'sky_event_card.dart';

const List<String> kAstroMonthNamesAr = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

enum _YearEventFilter {
  all('الكل'),
  moon('أطوار القمر'),
  seasons('الفصول'),
  planets('الظواهر الكوكبية'),
  riseSet('الشروق والغروب'),
  catalog('الشهب والكسوف');

  const _YearEventFilter(this.labelAr);

  final String labelAr;

  Set<SkyEventCategory> get categories => switch (this) {
    _YearEventFilter.all => SkyEventCategory.values.toSet(),
    _YearEventFilter.moon => const {SkyEventCategory.moonPhase},
    _YearEventFilter.seasons => const {SkyEventCategory.season},
    _YearEventFilter.planets => const {SkyEventCategory.planetPhenomenon},
    _YearEventFilter.riseSet => const {SkyEventCategory.riseSet},
    _YearEventFilter.catalog => const {
      SkyEventCategory.meteorShower,
      SkyEventCategory.eclipse,
    },
  };
}

class AstronomyYearScreen extends StatefulWidget {
  const AstronomyYearScreen({
    super.key,
    required this.repository,
    required this.scheduler,
    required this.location,
    this.initialDate,
  });

  final AstronomyRepository repository;
  final AstronomyNotificationScheduler scheduler;
  final AstronomyLocation location;

  /// اختياري لتثبيت السنة والشهر في الاختبارات؛ لا يغيّر سلوك التطبيق.
  final DateTime? initialDate;

  @override
  State<AstronomyYearScreen> createState() => _AstronomyYearScreenState();
}

class _AstronomyYearScreenState extends State<AstronomyYearScreen> {
  late int _year;
  late int _month;
  _YearEventFilter _filter = _YearEventFilter.all;
  List<SkyEvent> _allEvents = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDate ?? DateTime.now();
    _year = initial.year < AstronomyRepository.minYear
        ? AstronomyRepository.minYear
        : initial.year > AstronomyRepository.maxYear
        ? AstronomyRepository.maxYear
        : initial.year;
    _month = initial.month;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await widget.repository.eventsForMonth(
        year: _year,
        month: _month,
        latitude: widget.location.latitude,
        longitude: widget.location.longitude,
      );
      if (!mounted) return;
      setState(() {
        _allEvents = events;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _changeYear(int delta) {
    final next = _year + delta;
    if (next < AstronomyRepository.minYear ||
        next > AstronomyRepository.maxYear) {
      return;
    }
    setState(() => _year = next);
    _load();
  }

  void _changeMonth(int month) {
    if (_month == month) return;
    setState(() => _month = month);
    _load();
  }

  List<SkyEvent> get _visibleEvents => _allEvents
      .where((event) => _filter.categories.contains(event.category))
      .toList(growable: false);

  Future<void> _remind(SkyEvent event) async {
    try {
      final notice = await widget.scheduler.remind(event: event);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            notice == null
                ? 'هذا الحدث ماضٍ؛ لا يمكن جدولة تذكير له.'
                : 'تم جدولة تذكير محلي: ${notice.titleAr}',
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّرت جدولة التذكير على هذا الجهاز.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('أحداث السنة')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'موقع الرصد: ${widget.location.labelAr}'
              '${widget.location.isDefault ? ' (افتراضي مُعلَن)' : ''}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: _year > AstronomyRepository.minYear
                      ? () => _changeYear(-1)
                      : null,
                  tooltip: 'السنة السابقة',
                  icon: const Icon(Icons.keyboard_arrow_right),
                ),
                Expanded(
                  child: Text(
                    'سنة $_year',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: _year < AstronomyRepository.maxYear
                      ? () => _changeYear(1)
                      : null,
                  tooltip: 'السنة التالية',
                  icon: const Icon(Icons.keyboard_arrow_left),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (var month = 1; month <= 12; month++)
                  SizedBox(
                    height: 48,
                    child: ChoiceChip(
                      label: Text(kAstroMonthNamesAr[month - 1]),
                      selected: _month == month,
                      onSelected: (_) => _changeMonth(month),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final filter in _YearEventFilter.values)
                  SizedBox(
                    height: 48,
                    child: ChoiceChip(
                      label: Text(filter.labelAr),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              'الفصول والظواهر وأطوار القمر وشروق/غروب الشمس والقمر محسوبة محليًا؛ '
              'الكسوف والشهب من لقطة ناسا المراجعة. التذكيرات محلية ولا تُرسل بياناتك.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const LoadingView('جارٍ حساب أحداث الشهر…')
                : _error != null
                ? ErrorView(failure: MessageFailure(_error!), onRetry: _load)
                : _visibleEvents.isEmpty
                ? const EmptyView(
                    'لا توجد أحداث موثّقة في هذا الشهر ضمن البيانات المتاحة.',
                    icon: Icons.event_outlined,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    itemCount: _visibleEvents.length,
                    itemBuilder: (context, index) {
                      final event = _visibleEvents[index];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SkyEventCard(event: event),
                          FilledButton.tonalIcon(
                            onPressed: () => _remind(event),
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            label: const Text('ذكّرني'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              backgroundColor: scheme.secondaryContainer,
                              foregroundColor: scheme.onSecondaryContainer,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
