/// لوحة سماء اليوم: عرض سينمائي هادئ لقيم المحرك نفسها. لا تُغيَّر الحسابات،
/// ولا تُضاف أرقام أو أوصاف لم تأتِ من اللقطة أو من اشتقاق معلن منها.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../../core/theme/noor_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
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
      final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
      setState(() {
        _loading = false;
        _error = e is AppFailure ? e : MessageFailure(l10n.skyLoadFailed);
      });
    }
  }

  static double? _fraction(DateTime? value, DateTime localDate) {
    if (value == null) return null;
    final start = DateTime(localDate.year, localDate.month, localDate.day);
    return value.difference(start).inSeconds / 86400.0;
  }

  static String _durationLabel(AppLocalizations l10n, Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60);
    return l10n.skyDuration(
      SkyNumerals.format(hours),
      SkyNumerals.format(minutes),
    );
  }

  /// عمر تقريبي مشتق من الاستطالة الموقّعة، لا من ذاكرة النموذج ولا من مصدر خارجي.
  static double _moonAgeDays(double signedElongationDeg) {
    final normalized = ((signedElongationDeg % 360) + 360) % 360;
    return normalized / 360 * 29.530588853;
  }

  static String _timeLabel(
    BuildContext context,
    AppLocalizations l10n,
    DateTime? value,
  ) => value == null
      ? l10n.skyNoEventToday
      : SkyNumerals.digits(
          '${skyEventDateAr(value)} — ${TimeOfDay.fromDateTime(value).format(context)}',
        );

  Widget _timeRow(
    BuildContext context,
    AppLocalizations l10n,
    String label,
    DateTime? value,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Flexible(
          child: Text(
            _timeLabel(context, l10n, value),
            textAlign: TextAlign.left,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ],
    ),
  );

  Widget _timeColumn(
    BuildContext context,
    AppLocalizations l10n,
    String label,
    DateTime? value,
  ) => Semantics(
    label: '$label: ${_timeLabel(context, l10n, value)}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: SkyPalette.starDust, fontSize: 12),
        ),
        Text(
          value == null
              ? l10n.skyNoEvent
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
    AppLocalizations l10n,
    SkyPosition position,
    DailySkySnapshot snapshot,
    double? sunAltitudeDeg,
  ) {
    if (position.altitudeDeg == null) return l10n.skyNoAltitude;
    if (!position.isAboveHorizon) return l10n.skyNotAboveHorizon;
    if (sunAltitudeDeg != null && sunAltitudeDeg < -6) {
      return l10n.skyDarkNow;
    }
    if (position.kind == SkyObjectKind.moon &&
        snapshot.moon.illuminationPercent < 15) {
      return l10n.skyLowMoonlight;
    }
    return l10n.skyAboveHorizonNow;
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

  Widget _moonHero(
    AppLocalizations l10n,
    DailySkySnapshot snapshot,
  ) => SkyEntrance(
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
                label: l10n.moonDiscSemantics(
                  SkyNumerals.fixed(snapshot.moon.illuminationPercent),
                  snapshot.moon.nameAr,
                ),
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
                    Text(
                      l10n.moonTodayPhase,
                      style: const TextStyle(
                        color: SkyPalette.starDust,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      l10n.moonLabel(snapshot.moon.nameAr),
                      style: const TextStyle(
                        color: NoorColors.goldLight,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.moonAge(
                        SkyNumerals.fixed(
                          _moonAgeDays(snapshot.moon.elongationDeg),
                        ),
                      ),
                      style: const TextStyle(
                        color: NoorColors.sand,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      l10n.moonIllumination(
                        SkyNumerals.fixed(snapshot.moon.illuminationPercent),
                      ),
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
                label: l10n.phaseAngle,
                value: '${SkyNumerals.fixed(snapshot.moon.phaseAngleDeg)}°',
              ),
              StatChip(
                label: l10n.elongation,
                value: '${SkyNumerals.fixed(snapshot.moon.elongationDeg)}°',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.elongationNote,
            style: const TextStyle(color: SkyPalette.starDust, fontSize: 12),
          ),
        ],
      ),
    ),
  );

  Widget _arcCard(BuildContext context, DailySkySnapshot snapshot) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    return SkyEntrance(
      order: 1,
      child: SkyPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              eyebrow: l10n.timesEyebrow,
              title: l10n.sunMoonPath,
              subtitle: l10n.localTimesNote,
            ),
            Semantics(
              label: l10n.dayArcSemantics,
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
                _timeColumn(
                  context,
                  l10n,
                  l10n.sunrise,
                  snapshot.times.sunrise,
                ),
                _timeColumn(
                  context,
                  l10n,
                  l10n.solarNoon,
                  snapshot.times.solarNoon,
                ),
                _timeColumn(context, l10n, l10n.sunset, snapshot.times.sunset),
              ],
            ),
            const Divider(height: 24),
            _timeRow(context, l10n, l10n.moonrise, snapshot.times.moonrise),
            _timeRow(context, l10n, l10n.moonset, snapshot.times.moonSet),
            if (snapshot.times.sunrise != null && snapshot.times.sunset != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  l10n.dayLength(
                    _durationLabel(
                      l10n,
                      snapshot.times.sunset!.difference(
                        snapshot.times.sunrise!,
                      ),
                    ),
                  ),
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
                  snapshot.times.polarDay ? l10n.polarDay : l10n.polarNight,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _visibleObjectCard(
    BuildContext context,
    SkyPosition body,
    DailySkySnapshot snapshot,
    double? sunAltitudeDeg,
    int order,
  ) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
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
                  label: l10n.magnitudeUnavailable,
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
                      l10n.moonProximity(
                        SkyNumerals.fixed(proximity.separationDeg),
                      ),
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
              l10n.bestViewing(
                _bestObservingTime(l10n, body, snapshot, sunAltitudeDeg),
              ),
              style: const TextStyle(color: SkyPalette.starDust, fontSize: 13),
            ),
            if (body.altitudeDeg != null)
              Text(
                l10n.altitudeAzimuth(
                  SkyNumerals.fixed(body.altitudeDeg!),
                  SkyNumerals.fixed(body.azimuthDeg ?? 0),
                ),
                style: const TextStyle(
                  color: SkyPalette.starDust,
                  fontSize: 12,
                ),
              ),
            const SizedBox(height: 6),
            Text(
              l10n.magnitudeNote,
              style: const TextStyle(color: SkyPalette.starDust, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    if (_loading && _snapshot == null) {
      return SkyLoadingView(l10n.loadingSky);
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
        title: Text(l10n.skyToday),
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
                        eyebrow: l10n.localObservation,
                        title: l10n.skyToday,
                        subtitle: l10n.observingSite(widget.location.labelAr),
                      ),
                      if (widget.location.isDefault)
                        Text(
                          l10n.defaultLocationNote,
                          style: const TextStyle(
                            color: SkyPalette.starDust,
                            fontSize: 12,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.timeZoneDate(
                          snapshot.timeZoneName,
                          skyEventDateAr(snapshot.localDate),
                        ),
                        style: const TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.calculatedLocal(
                          snapshot.calculatedAtUtc.toLocal().toString(),
                        ),
                        style: const TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.timesEyebrow,
                        style: const TextStyle(
                          color: SkyPalette.starDust,
                          fontSize: 12,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.sunriseLabel(
                                _timeLabel(
                                  context,
                                  l10n,
                                  snapshot.times.sunrise,
                                ),
                              ),
                              style: const TextStyle(
                                color: SkyPalette.starDust,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: skyGap),
                          Expanded(
                            child: Text(
                              l10n.sunsetLabel(
                                _timeLabel(
                                  context,
                                  l10n,
                                  snapshot.times.sunset,
                                ),
                              ),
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
              _moonHero(l10n, snapshot),
              _arcCard(context, snapshot),
              SkyEntrance(
                order: 2,
                child: SkyPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(
                        eyebrow: l10n.skyNow,
                        title: l10n.visibleBodiesTitle,
                        subtitle: l10n.visibleBodies(
                          SkyNumerals.format(snapshot.positions.length),
                          SkyNumerals.format(visible.length),
                        ),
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
                eyebrow: l10n.nightObservation,
                title: l10n.worthWatching,
              ),
              for (var i = 0; i < others.length; i++)
                _visibleObjectCard(
                  context,
                  others[i],
                  snapshot,
                  sun,
                  i % 4 + 1,
                ),
              SkyEntrance(
                order: 3,
                child: SkyPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        eyebrow: l10n.observationGeometry,
                        title: l10n.angularConjunctions,
                      ),
                      if (snapshot.conjunctions.isEmpty)
                        Text(l10n.noConjunctions)
                      else
                        for (final conjunction in snapshot.conjunctions)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                              '${conjunction.labelAr}: ${SkyNumerals.fixed(conjunction.separationDeg, digits: 2)}°',
                            ),
                          ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.apparentConjunctionNote,
                        style: const TextStyle(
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
                  Expanded(
                    child: SectionHeader(
                      eyebrow: l10n.verifiedSources,
                      title: l10n.upcomingEvents(SkyNumerals.format(30)),
                    ),
                  ),
                  SizedBox(
                    height: skyTouchTarget,
                    child: FilledButton.icon(
                      onPressed: () => _load(force: true),
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.refresh),
                    ),
                  ),
                ],
              ),
              if (_events.isEmpty)
                SkyEmptyView(l10n.noVerifiedEvents)
              else
                for (final event in _events) SkyEventCard(event: event),
              const SizedBox(height: 10),
              if (_error != null)
                SkyErrorView(
                  l10n.alertPrefix(_error!.message),
                  onRetry: () => _load(),
                ),
              const SizedBox(height: 16),
              Text(
                l10n.astronomyDisclaimerFull,
                style: const TextStyle(color: NoorColors.sand, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              SourceBadge(source: l10n.localCalculationSourceFull),
            ],
          ),
        ),
      ),
    );
  }
}
