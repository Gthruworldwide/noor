/// لوحة سماء اليوم: عرض سينمائي هادئ لقيم المحرك نفسها. لا تُغيَّر الحسابات،
/// ولا تُضاف أرقام أو أوصاف لم تأتِ من اللقطة أو من اشتقاق معلن منها.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../../core/theme/noor_theme.dart';
import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import '../services/astronomy_location.dart';
import 'design/sky_design.dart';
import 'design/sky_numbers.dart';
import 'design/sky_painters.dart';
import 'design/sky_palette.dart';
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

  static double? _fraction(DateTime? value, DateTime localDate) {
    if (value == null) return null;
    final start = DateTime(localDate.year, localDate.month, localDate.day);
    return value.difference(start).inSeconds / 86400.0;
  }

  static String _durationAr(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60);
    return '${SkyNumerals.format(hours)} ساعة و${SkyNumerals.format(minutes)} دقيقة';
  }

  /// عمر تقريبي مشتق من الاستطالة الموقّعة، لا من ذاكرة النموذج ولا من مصدر خارجي.
  static double _moonAgeDays(double signedElongationDeg) {
    final normalized = ((signedElongationDeg % 360) + 360) % 360;
    return normalized / 360 * 29.530588853;
  }

  static String _timeAr(BuildContext context, DateTime? value) => value == null
      ? 'لا يحدث في هذا اليوم'
      : SkyNumerals.digits(
          '${skyEventDateAr(value)} — ${TimeOfDay.fromDateTime(value).format(context)}',
        );

  Widget _timeRow(BuildContext context, String label, DateTime? value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Flexible(
              child: Text(
                _timeAr(context, value),
                textAlign: TextAlign.left,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      );

  Widget _timeColumn(BuildContext context, String label, DateTime? value) =>
      Semantics(
        label: '$label: ${_timeAr(context, value)}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: SkyPalette.starDust, fontSize: 12),
            ),
            Text(
              value == null
                  ? 'لا يحدث'
                  : SkyNumerals.digits(
                      TimeOfDay.fromDateTime(value).format(context),
                    ),
              style: const TextStyle(
                color: NoorColors.sand,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  String _bestObservingTime(
    SkyPosition position,
    DailySkySnapshot snapshot,
    double? sunAltitudeDeg,
  ) {
    if (position.altitudeDeg == null) return 'الارتفاع غير محسوب لهذا الموقع';
    if (!position.isAboveHorizon) return 'ليس فوق الأفق الآن';
    if (sunAltitudeDeg != null && sunAltitudeDeg < -6) {
      return 'الآن — السماء مظلمة';
    }
    if (position.kind == SkyObjectKind.moon &&
        snapshot.moon.illuminationPercent < 15) {
      return 'فوق الأفق الآن — الإضاءة قليلة';
    }
    return 'الآن — فوق الأفق';
  }

  SkyConjunction? _lunarProximity(DailySkySnapshot snapshot, SkyPosition body) {
    for (final conjunction in snapshot.conjunctions) {
      if (body.id == 'moon' &&
          (conjunction.firstId == 'moon' || conjunction.secondId == 'moon')) {
        return conjunction;
      }
      if (body.id != 'moon' &&
          (conjunction.firstId == 'moon' || conjunction.secondId == 'moon') &&
          (conjunction.firstId == body.id || conjunction.secondId == body.id)) {
        return conjunction;
      }
    }
    return null;
  }

  Widget _moonHero(DailySkySnapshot snapshot) => SkyEntrance(
    order: 0,
    child: SkyPanel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Semantics(
                label:
                    'قرص القمر: ${snapshot.moon.nameAr}، إضاءة ${SkyNumerals.fixed(snapshot.moon.illuminationPercent)} بالمئة',
                child: RepaintBoundary(
                  child: SizedBox.square(
                    dimension: 124,
                    child: CustomPaint(
                      painter: SkyMoonPainter(
                        illuminationPercent: snapshot.moon.illuminationPercent,
                        waxing: snapshot.moon.elongationDeg >= 0,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'القمر — طور اليوم',
                      style: TextStyle(
                        color: SkyPalette.starDust,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      'القمر: ${snapshot.moon.nameAr}',
                      style: const TextStyle(
                        color: NoorColors.goldLight,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'العمر التقريبي: ${SkyNumerals.fixed(_moonAgeDays(snapshot.moon.elongationDeg))} يوم',
                      style: const TextStyle(
                        color: NoorColors.sand,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      'الإضاءة: ${SkyNumerals.fixed(snapshot.moon.illuminationPercent)}٪',
                      style: const TextStyle(
                        color: NoorColors.sand,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: skyGap,
            runSpacing: skyGap,
            children: [
              StatChip(
                label: 'زاوية الطور',
                value: '${SkyNumerals.fixed(snapshot.moon.phaseAngleDeg)}°',
              ),
              StatChip(
                label: 'الاستطالة',
                value: '${SkyNumerals.fixed(snapshot.moon.elongationDeg)}°',
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'الاستطالة وصف هندسي فلكي فقط، وليس تنبؤًا.',
            style: TextStyle(color: SkyPalette.starDust, fontSize: 12),
          ),
        ],
      ),
    ),
  );

  Widget _arcCard(
    BuildContext context,
    DailySkySnapshot snapshot,
  ) => SkyEntrance(
    order: 1,
    child: SkyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            eyebrow: 'أوقات اليوم',
            title: 'مسار الشمس والقمر',
            subtitle: 'كل الأوقات بالتوقيت المحلي لموقع الرصد',
          ),
          Semantics(
            label: 'قوس يومي يوضّح شروق الشمس وظهرها وغروبها، مع طلوع القمر وغروبه إن وُجدا',
            child: RepaintBoundary(
              child: SizedBox(
                height: 150,
                child: CustomPaint(
                  painter: SkyDayArcPainter(
                    sunrise: _fraction(
                      snapshot.times.sunrise,
                      snapshot.localDate,
                    ),
                    noon: _fraction(
                      snapshot.times.solarNoon,
                      snapshot.localDate,
                    ),
                    sunset: _fraction(
                      snapshot.times.sunset,
                      snapshot.localDate,
                    ),
                    moonrise: _fraction(
                      snapshot.times.moonrise,
                      snapshot.localDate,
                    ),
                    moonset: _fraction(
                      snapshot.times.moonSet,
                      snapshot.localDate,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _timeColumn(context, 'شروق الشمس', snapshot.times.sunrise),
              _timeColumn(context, 'الظهر الفلكي', snapshot.times.solarNoon),
              _timeColumn(context, 'غروب الشمس', snapshot.times.sunset),
            ],
          ),
          const Divider(height: 24),
          _timeRow(context, 'طلوع القمر', snapshot.times.moonrise),
          _timeRow(context, 'غروب القمر', snapshot.times.moonSet),
          if (snapshot.times.sunrise != null && snapshot.times.sunset != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'طول النهار: ${_durationAr(snapshot.times.sunset!.difference(snapshot.times.sunrise!))}',
                style: const TextStyle(
                  color: NoorColors.goldLight,
                  fontSize: 15,
                ),
              ),
            ),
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
  );

  Widget _visibleObjectCard(
    SkyPosition body,
    DailySkySnapshot snapshot,
    double? sunAltitudeDeg,
    int order,
  ) {
    final proximity = _lunarProximity(snapshot, body);
    return SkyEntrance(
      order: order,
      child: SkyPanel(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Semantics(
                  label: 'القدر غير متاح من البيانات المحلية',
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: switch (body.kind) {
                        SkyObjectKind.sun => NoorColors.goldLight,
                        SkyObjectKind.moon => NoorColors.parchment,
                        SkyObjectKind.planet => NoorColors.tealLight,
                      },
                      boxShadow: [
                        BoxShadow(
                          color: switch (body.kind) {
                            SkyObjectKind.sun => SkyPalette.goldGlow,
                            SkyObjectKind.moon => SkyPalette.moonRim,
                            SkyObjectKind.planet => SkyPalette.tealGlow,
                          },
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    body.nameAr,
                    style: const TextStyle(
                      color: NoorColors.sand,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (proximity != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: SkyPalette.tealGlow,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'قرب القمر · ${SkyNumerals.fixed(proximity.separationDeg)}°',
                      style: const TextStyle(
                        color: NoorColors.tealLight,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'أفضل وقت للرصد: ${_bestObservingTime(body, snapshot, sunAltitudeDeg)}',
              style: const TextStyle(color: SkyPalette.starDust, fontSize: 13),
            ),
            if (body.altitudeDeg != null)
              Text(
                'الارتفاع: ${SkyNumerals.fixed(body.altitudeDeg!)}° — السمت: ${SkyNumerals.fixed(body.azimuthDeg ?? 0)}°',
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 12,
                ),
              ),
            const SizedBox(height: 6),
            const Text(
              'القدر: غير متاح في البيانات المحلية؛ النقطة تمييز بصري فقط.',
              style: TextStyle(color: SkyPalette.starDust, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _snapshot == null) {
      return const SkyLoadingView('جارٍ حساب سماء اليوم…');
    }
    if (_error != null && _snapshot == null) {
      return SkyBackground(
        animate: false,
        child: SkyErrorView(_error!.message, onRetry: () => _load()),
      );
    }
    final snapshot = _snapshot!;
    final sun = snapshot.positions
        .where((p) => p.id == 'sun')
        .map((p) => p.altitudeDeg)
        .firstOrNull;
    final visible = snapshot.positions.where((p) => p.isAboveHorizon).toList();
    final others = snapshot.positions
        .where((p) => p.id != 'sun' && p.id != 'moon')
        .take(6)
        .toList();

    return Scaffold(
      backgroundColor: SkyPalette.nightStart,
      appBar: AppBar(
        title: const Text('سماء اليوم'),
        backgroundColor: SkyPalette.nightStart,
        foregroundColor: NoorColors.sand,
      ),
      body: SkyBackground(
        child: RefreshIndicator(
          onRefresh: () => _load(force: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              SkyEntrance(
                child: SkyPanel(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        eyebrow: 'رصد محلي',
                        title: 'سماء اليوم',
                        subtitle: 'موقع الرصد: ${widget.location.labelAr}',
                      ),
                      if (widget.location.isDefault)
                        const Text(
                          'موقع تقريبي؛ اضبط موقعك من شاشة المواقيت للحصول على أوقات أدق.',
                          style: TextStyle(
                            color: SkyPalette.starDust,
                            fontSize: 12,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'المنطقة الزمنية: ${snapshot.timeZoneName} — التاريخ: ${skyEventDateAr(snapshot.localDate)}',
                        style: const TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'وقت الحساب (المحلي): ${snapshot.calculatedAtUtc.toLocal()}',
                        style: const TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'أوقات اليوم',
                        style: TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 12,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'شروق الشمس: ${_timeAr(context, snapshot.times.sunrise)}',
                              style: const TextStyle(
                                color: SkyPalette.starDust,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: skyGap),
                          Expanded(
                            child: Text(
                              'غروب الشمس: ${_timeAr(context, snapshot.times.sunset)}',
                              style: const TextStyle(
                                color: SkyPalette.starDust,
                                fontSize: 12,
                              ),
                              textAlign: TextAlign.left,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SourceBadge(
                        source: snapshot.sourceLabel,
                        fetchedAt: snapshot.calculatedAtUtc.toLocal(),
                      ),
                    ],
                  ),
                ),
              ),
              _moonHero(snapshot),
              _arcCard(context, snapshot),
              SkyEntrance(
                order: 2,
                child: SkyPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(
                        eyebrow: 'السماء الآن',
                        title: 'الأجرام الظاهرة',
                        subtitle:
                            '${SkyNumerals.format(visible.length)} من ${SkyNumerals.format(snapshot.positions.length)} فوق الأفق',
                      ),
                      SkyMap(
                        positions: snapshot.positions,
                        sunAltitudeDeg: sun,
                        observingAtLocal: snapshot.calculatedAtUtc.toLocal(),
                        positionsAt: (atLocal) =>
                            widget.repository.calculator.positionsAt(
                              atLocal: atLocal,
                              latitude: widget.location.latitude,
                              longitude: widget.location.longitude,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SectionHeader(
                eyebrow: 'الرصد الليلي',
                title: 'أجرام تستحق النظر',
              ),
              for (var i = 0; i < others.length; i++)
                _visibleObjectCard(others[i], snapshot, sun, i % 4 + 1),
              SkyEntrance(
                order: 3,
                child: SkyPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        eyebrow: 'هندسة لحظة الرصد',
                        title: 'تقاربات زاوية وقت الرصد',
                      ),
                      if (snapshot.conjunctions.isEmpty)
                        const Text('لا تقاربات ضمن ٥ درجات في لحظة الرصد هذه.')
                      else
                        for (final conjunction in snapshot.conjunctions)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                              '${conjunction.labelAr}: ${SkyNumerals.fixed(conjunction.separationDeg, digits: 2)}°',
                            ),
                          ),
                      const SizedBox(height: 6),
                      const Text(
                        'التقارب الزاوي حساب ظاهري، وليس تنبؤًا.',
                        style: TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: SectionHeader(
                      eyebrow: 'مصادر موثّقة',
                      title: 'الأحداث القادمة (30 يومًا)',
                    ),
                  ),
                  SizedBox(
                    height: skyTouchTarget,
                    child: FilledButton.icon(
                      onPressed: () => _load(force: true),
                      icon: const Icon(Icons.refresh),
                      label: const Text('تحديث'),
                    ),
                  ),
                ],
              ),
              if (_events.isEmpty)
                const SkyEmptyView(
                  'لا توجد أحداث موثّقة في هذه الفترة ضمن البيانات المتاحة.',
                )
              else
                for (final event in _events) SkyEventCard(event: event),
              const SizedBox(height: 10),
              if (_error != null)
                SkyErrorView(
                  'تنبيه: ${_error!.message}',
                  onRetry: () => _load(),
                ),
              const SizedBox(height: 16),
              const Text(
                kAstronomyDisclaimer,
                style: TextStyle(color: NoorColors.sand, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const SourceBadge(source: kLocalCalculationSource),
            ],
          ),
        ),
      ),
    );
  }
}
