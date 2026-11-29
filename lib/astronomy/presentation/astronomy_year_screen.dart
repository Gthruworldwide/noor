/// متصفح أحداث السنة شهرًا بشهر على خط زمني رأسي. كل رقم وتوقيت يأتي من
/// المحرك المحلي أو من لقطة ناسا الثابتة؛ لا إدخال يدوي للحدث ولا تفسير تنجيمي.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/noor_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import '../services/astronomy_location.dart';
import '../services/astronomy_notification_scheduler.dart';
import 'design/sky_design.dart';
import 'design/sky_numbers.dart';
import 'design/sky_palette.dart';
import 'design/sky_painters.dart';
import 'sky_event_card.dart';

enum _YearEventFilter {
  all,
  moon,
  seasons,
  planets,
  riseSet,
  catalog;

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

String _monthName(AppLocalizations l10n, int month) => switch (month) {
  1 => l10n.monthJanuary,
  2 => l10n.monthFebruary,
  3 => l10n.monthMarch,
  4 => l10n.monthApril,
  5 => l10n.monthMay,
  6 => l10n.monthJune,
  7 => l10n.monthJuly,
  8 => l10n.monthAugust,
  9 => l10n.monthSeptember,
  10 => l10n.monthOctober,
  11 => l10n.monthNovember,
  12 => l10n.monthDecember,
  _ => l10n.monthJanuary,
};

String _filterLabel(_YearEventFilter filter, AppLocalizations l10n) =>
    switch (filter) {
      _YearEventFilter.all => l10n.filterAll,
      _YearEventFilter.moon => l10n.filterMoonPhases,
      _YearEventFilter.seasons => l10n.filterSeasons,
      _YearEventFilter.planets => l10n.filterPlanetary,
      _YearEventFilter.riseSet => l10n.filterRiseSet,
      _YearEventFilter.catalog => l10n.filterMeteorsEclipses,
    };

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

  /// كل سطر إما عنوان يوم أو حدث؛ الترتيب كما ورد من المصدر.
  List<({String? dayLabel, SkyEvent? event})> _timeline(
    List<SkyEvent> events,
    AppLocalizations l10n,
  ) {
    final entries = <({String? dayLabel, SkyEvent? event})>[];
    String? currentDay;
    for (final event in events) {
      final date = event.startsAtLocal;
      final day = '${date.year}/${date.month}/${date.day}';
      if (day != currentDay) {
        currentDay = day;
        entries.add((
          dayLabel: l10n.yearDayHeader(
            SkyNumerals.format(date.day),
            _monthName(l10n, date.month),
          ),
          event: null,
        ));
      }
      entries.add((dayLabel: null, event: event));
    }
    return entries;
  }

  String _countdown(List<SkyEvent> events, AppLocalizations l10n) {
    final now = DateTime.now();
    final next = events
        .where((event) => !event.startsAtLocal.isBefore(now))
        .firstOrNull;
    if (next == null) return l10n.noUpcomingThisMonth;
    final delta = next.startsAtLocal.difference(now);
    if (next.timePrecision != SkyEventTimePrecision.exactLocal) {
      return l10n.inDays(SkyNumerals.format(delta.inDays));
    }
    final days = delta.inDays;
    final hours = delta.inHours.remainder(24);
    if (days > 0) {
      return l10n.inDaysHours(
        SkyNumerals.format(days),
        SkyNumerals.format(hours),
      );
    }
    if (hours > 0) return l10n.inHours(SkyNumerals.format(hours));
    return l10n.nowShort;
  }

  Future<void> _remind(SkyEvent event) async {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    try {
      final notice = await widget.scheduler.remind(event: event);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            notice == null
                ? l10n.pastReminder
                : l10n.reminderScheduled(notice.titleAr),
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.reminderFailed)));
    }
  }

  void _showDetails(SkyEvent event) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SkyPalette.nightEnd,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(skyRadius)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: SkyPanel(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.eventDetails,
                          style: const TextStyle(
                            color: NoorColors.goldLight,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: skyTouchTarget,
                        child: IconButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: const Icon(Icons.close),
                          tooltip: l10n.close,
                        ),
                      ),
                    ],
                  ),
                  Semantics(
                    label: l10n.eventIllustration(
                      skyEventCategoryLabel(sheetContext, event.category),
                    ),
                    child: RepaintBoundary(
                      child: SizedBox(
                        height: 110,
                        child: CustomPaint(
                          painter: SkyEventDetailPainter(
                            category: event.category,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: skyGap),
                  SkyEventCard(event: event),
                  const SizedBox(height: skyGap),
                  SizedBox(
                    height: skyTouchTarget,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _remind(event);
                      },
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: Text(l10n.reminder),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _chip(String label, bool selected, VoidCallback? onSelected) =>
      SizedBox(
        height: skyTouchTarget,
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: onSelected == null ? null : (_) => onSelected(),
          showCheckmark: false,
          backgroundColor: SkyPalette.panelGlow,
          selectedColor: SkyPalette.tealGlow,
          side: BorderSide(
            color: selected ? NoorColors.tealLight : SkyPalette.goldGlow,
          ),
          labelStyle: TextStyle(
            color: selected ? NoorColors.tealLight : NoorColors.sand,
            fontSize: 12,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    final visible = _visibleEvents;
    final entries = _timeline(visible, l10n);
    return Scaffold(
      backgroundColor: SkyPalette.nightStart,
      appBar: AppBar(
        title: Text(l10n.yearEvents),
        backgroundColor: SkyPalette.nightStart,
        foregroundColor: NoorColors.sand,
      ),
      body: SkyBackground(
        child: Column(
          children: [
            SkyPanel(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 2),
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: skyGap),
                    child: Text(
                      '${l10n.observingSite(widget.location.labelAr)}'
                      '${widget.location.isDefault ? l10n.defaultSiteSuffix : ''}',
                      style: const TextStyle(
                        color: SkyPalette.starDust,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      SizedBox(
                        width: skyTouchTarget,
                        height: skyTouchTarget,
                        child: IconButton(
                          onPressed: _year > AstronomyRepository.minYear
                              ? () => _changeYear(-1)
                              : null,
                          tooltip: l10n.previousYear,
                          icon: const Icon(Icons.keyboard_arrow_right),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          l10n.yearLabel(_year),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: NoorColors.sand,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: skyTouchTarget,
                        height: skyTouchTarget,
                        child: IconButton(
                          onPressed: _year < AstronomyRepository.maxYear
                              ? () => _changeYear(1)
                              : null,
                          tooltip: l10n.nextYear,
                          icon: const Icon(Icons.keyboard_arrow_left),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: skyTouchTarget,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var month = 1; month <= 12; month++)
                            _chip(
                              _monthName(l10n, month),
                              _month == month,
                              _month == month
                                  ? null
                                  : () => _changeMonth(month),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final filter in _YearEventFilter.values)
                        _chip(
                          _filterLabel(filter, l10n),
                          _filter == filter,
                          _filter == filter
                              ? null
                              : () => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                  const SizedBox(height: skyGap),
                  StatChip(
                    label: l10n.nextEvent,
                    value: _countdown(visible, l10n),
                    icon: Icons.schedule_outlined,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Text(
                l10n.yearDisclaimer,
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 11,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: _loading
                  ? _StateScroll(child: SkyLoadingView(l10n.loadingMonthEvents))
                  : _error != null
                  ? _StateScroll(child: SkyErrorView(_error!, onRetry: _load))
                  : entries.isEmpty
                  ? _StateScroll(child: SkyEmptyView(l10n.noMonthEvents))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final event = entry.event;
                        if (event == null) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
                            child: Row(
                              children: [
                                Text(
                                  entry.dayLabel ?? '',
                                  style: const TextStyle(
                                    color: NoorColors.goldLight,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: SkyPalette.goldGlow,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        final isLast =
                            index == entries.length - 1 ||
                            entries[index + 1].event == null;
                        return Stack(
                          children: [
                            Positioned.directional(
                              textDirection: Directionality.of(context),
                              start: 0,
                              top: 0,
                              bottom: 0,
                              width: 28,
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: SkyTimelineRailPainter(
                                    category: event.category,
                                    isLast: isLast,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 28,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SkyEventCard(
                                    event: event,
                                    onTap: () => _showDetails(event),
                                  ),
                                  SizedBox(
                                    height: skyTouchTarget,
                                    child: FilledButton.tonalIcon(
                                      onPressed: () => _remind(event),
                                      icon: const Icon(
                                        Icons.notifications_active_outlined,
                                      ),
                                      label: Text(l10n.reminder),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: SkyPalette.tealGlow,
                                        foregroundColor: NoorColors.tealLight,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// الحالات غير القابلة للتمرير تُوضع في ارتفاع محدد داخل تمرير صغير حتى لا
/// تفيض على الشاشات القصيرة؛ قائمة الأحداث تبقى ListView طبيعية.
class _StateScroll extends StatelessWidget {
  const _StateScroll({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SingleChildScrollView(child: SizedBox(height: 280, child: child));
}
