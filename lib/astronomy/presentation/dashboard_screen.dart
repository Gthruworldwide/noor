/// لوحة سماء اليوم: أوقات محلية، طور القمر، مواضع الأجرام، تقاربات زاوية،
/// وأحداث موثّقة من ناسا. كل قيمة تحمل مصدرها ووقت حسابها.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../../widgets/common.dart';
import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import '../services/astronomy_location.dart';
import 'sky_event_card.dart';
import 'sky_map.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.repository,
    required this.location,
  });

  final AstronomyRepository repository;
  final AstronomyLocation location;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DailySkySnapshot? _snapshot;
  List<SkyEvent> _events = const [];
  AppFailure? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final now = DateTime.now();
    try {
      final snapshot = await widget.repository.snapshotForDay(
        localDate: now,
        observingAtLocal: now,
        latitude: widget.location.latitude,
        longitude: widget.location.longitude,
        forceRefresh: force,
      );
      final events = await widget.repository.upcomingEvents(now: now, days: 30);
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _events = events;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure
            ? e
            : const MessageFailure('تعذّر حساب سماء اليوم.');
      });
    }
  }

  Widget _timeRow(
    BuildContext context,
    String label,
    DateTime? value,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value == null
              ? 'لا يحدث في هذا اليوم'
              : '${skyEventDateAr(value)} — ${TimeOfDay.fromDateTime(value).format(context)}',
          textAlign: TextAlign.left,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading && _snapshot == null) {
      return const LoadingView('جارٍ حساب سماء اليوم…');
    }
    if (_error != null && _snapshot == null) {
      return ErrorView(failure: _error!, onRetry: () => _load());
    }
    final snapshot = _snapshot!;
    final scheme = Theme.of(context).colorScheme;
    final sun = snapshot.positions
        .where((p) => p.id == 'sun')
        .map((p) => p.altitudeDeg)
        .firstOrNull;
    final visibleCount = snapshot.positions
        .where((p) => p.isAboveHorizon)
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('سماء اليوم')),
      body: RefreshIndicator(
        onRefresh: () => _load(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'موقع الرصد: ${widget.location.labelAr}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (widget.location.isDefault)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'موقع تقريبي؛ اضبط موقعك من شاشة المواقيت للحصول على أوقات أدق.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'المنطقة الزمنية: ${snapshot.timeZoneName} — التاريخ: ${skyEventDateAr(snapshot.localDate)}',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'المصدر: ${snapshot.sourceLabel}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      'وقت الحساب (المحلي): ${snapshot.calculatedAtUtc.toLocal()}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.nightlight_outlined),
                        const SizedBox(width: 8),
                        Text(
                          'القمر: ${snapshot.moon.nameAr}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      label:
                          'إضاءة القمر ${snapshot.moon.illuminationPercent.toStringAsFixed(0)} بالمئة',
                      child: LinearProgressIndicator(
                        value: (snapshot.moon.illuminationPercent / 100)
                            .clamp(0, 1)
                            .toDouble(),
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الإضاءة: ${snapshot.moon.illuminationPercent.toStringAsFixed(1)}% · '
                      'زاوية الطور: ${snapshot.moon.phaseAngleDeg.toStringAsFixed(1)}°',
                    ),
                    Text(
                      'الاستطالة: ${snapshot.moon.elongationDeg.toStringAsFixed(1)}° — وصف فلكي فقط.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'أوقات اليوم (بالتوقيت المحلي)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    _timeRow(context, 'شروق الشمس', snapshot.times.sunrise),
                    _timeRow(context, 'الظهر الفلكي', snapshot.times.solarNoon),
                    _timeRow(context, 'غروب الشمس', snapshot.times.sunset),
                    _timeRow(context, 'طلوع القمر', snapshot.times.moonrise),
                    _timeRow(context, 'غروب القمر', snapshot.times.moonSet),
                    if (snapshot.times.polarDay || snapshot.times.polarNight)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          snapshot.times.polarDay
                              ? 'نهار قطبي: لا شروق ولا غروب اليوم.'
                              : 'ليل قطبي: لا شروق ولا غروب اليوم.',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الأجرام فوق الأفق: $visibleCount من ${snapshot.positions.length}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    SkyMap(positions: snapshot.positions, sunAltitudeDeg: sun),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تقاربات زاوية وقت الرصد',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    if (snapshot.conjunctions.isEmpty)
                      const Text('لا تقاربات ضمن 5 درجات في لحظة الرصد هذه.')
                    else
                      for (final conjunction in snapshot.conjunctions)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '${conjunction.labelAr}: ${conjunction.separationDeg.toStringAsFixed(2)}°',
                          ),
                        ),
                    const SizedBox(height: 6),
                    Text(
                      'التقارب الزاوي حساب ظاهري، وليس تنبؤًا.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SectionTitle(
              'الأحداث القادمة (30 يومًا)',
              trailing: FilledButton.icon(
                onPressed: () => _load(force: true),
                icon: const Icon(Icons.refresh),
                label: const Text('تحديث'),
              ),
            ),
            const SizedBox(height: 10),
            if (_events.isEmpty)
              const EmptyView(
                'لا توجد أحداث موثّقة في هذه الفترة ضمن البيانات المتاحة.',
                icon: Icons.event_outlined,
              )
            else
              for (final event in _events) SkyEventCard(event: event),
            const SizedBox(height: 10),
            Text(
              kAstronomyDisclaimer,
              style: TextStyle(color: scheme.primary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'تنبيه: ${_error!.message}',
                  style: TextStyle(color: scheme.error),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
