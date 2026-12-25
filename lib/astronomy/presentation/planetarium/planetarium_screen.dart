/// شاشة القبة السماوية التفاعلية.
///
/// تعرض القبة مع تحكم باللمس والتكبير، توجيه حي بالبوصلة، شريط زمني،
/// وبطاقة «دليل الرؤية» عند اختيار أي جرم. تعمل بالكامل دون إنترنت.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../features/astronomy/engine/sky_engine.dart';
import '../../domain/sky_calculator.dart';
import '../../models/sky_models.dart';
import '../design/sky_design.dart';
import '../design/sky_numbers.dart';
import 'celestial_body_model.dart';
import 'dome_projection.dart';
import 'orientation_manager.dart';
import 'planetarium_controller.dart';
import 'planetarium_l10n.dart';
import 'sky_dome_canvas.dart';
import 'sky_gradient.dart';
import 'time_scrubber.dart';
import 'touch_handler.dart';
import 'vision_inspector.dart';

class PlanetariumScreen extends StatefulWidget {
  const PlanetariumScreen({
    super.key,
    required this.latitude,
    required this.longitude,
    this.initialTime,
    this.locationLabel,
    this.isDefaultLocation = false,
  });

  final double latitude;
  final double longitude;
  final DateTime? initialTime;

  /// اسم موقع الرصد المعروض للمستخدم (للشفافية عند استخدام موقع افتراضي).
  final String? locationLabel;
  final bool isDefaultLocation;

  @override
  State<PlanetariumScreen> createState() => _PlanetariumScreenState();
}

class _PlanetariumScreenState extends State<PlanetariumScreen>
    with SingleTickerProviderStateMixin {
  late final PlanetariumController _controller;
  late final OrientationManager _orientation;
  late final AnimationController _twinkle;

  void _onHeadingChanged() {
    if (!_controller.liveOrientation) return;
    _controller.setHeading(_orientation.heading.value);
  }

  void _onCompassStateChanged() {
    if (!_controller.liveOrientation) return;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    const calculator = SkyCalculator();
    _controller = PlanetariumController(
      positionsAt: (time) => calculator.positionsAt(
        atLocal: time,
        latitude: widget.latitude,
        longitude: widget.longitude,
      ),
      moonAt: (time) => calculator.moonInfoAt(time),
      latitude: widget.latitude,
      longitude: widget.longitude,
      initialTime: widget.initialTime,
    );
    _orientation = OrientationManager();
    _orientation.heading.addListener(_onHeadingChanged);
    _orientation.state.addListener(_onCompassStateChanged);
    _twinkle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    _controller.loadConstellations();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _twinkle.stop();
    } else if (!_twinkle.isAnimating) {
      _twinkle.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _orientation.heading.removeListener(_onHeadingChanged);
    _orientation.state.removeListener(_onCompassStateChanged);
    _orientation.dispose();
    _twinkle.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _toggleLive() {
    final next = !_controller.liveOrientation;
    _controller.setLiveOrientation(next);
    if (next) {
      _orientation.start();
    } else {
      _orientation.stop();
      _controller.setHeading(null);
    }
  }

  void _onGesture(DomeGesture gesture) {
    _controller.applyGesture(gesture);
    if (gesture.onTapPosition != null) {
      _handleTap(gesture.onTapPosition!, gesture.translation, gesture.scale);
    }
  }

  void _handleTap(Offset local, Offset translation, double scale) {
    final box = _domeKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final size = box.size;
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 32;
    final projection = DomeProjection(
      size: size,
      center: center,
      radius: radius,
      transform: DomeTransform(translation: translation, scale: scale),
      headingDeg: _controller.liveOrientation ? _controller.heading : null,
    );

    final idx = pickNearestBodyIndex(
      screenPoint: local,
      projection: projection,
      bodies: [
        for (final body in _controller.bodies)
          (altitudeDeg: body.altitudeDeg, azimuthDeg: body.azimuthDeg),
      ],
      size: size,
      center: center,
      radius: radius,
      tolerancePx: 28.0,
    );
    if (idx != null) _openInspector(_controller.bodies[idx]);
  }

  final GlobalKey _domeKey = GlobalKey();

  void _openInspector(CelestialBody body) {
    _controller.selectBody(body.visual.id);
    final catalog = SkyEngine.iauCatalog();
    final constellation = SkyEngine.iauConstellationNameAr(
      raDeg: body.position.raHours * 15.0,
      decDeg: body.position.decDeg,
      catalog: catalog,
    );
    final l10n = PlanetariumL10n(Localizations.localeOf(context));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B1B3A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => VisionInspectorSheet(
        l10n: l10n,
        body: body,
        sunAltitudeDeg: _controller.sunAltitudeDeg,
        time: _controller.shownTime,
        moonPhase: body.visual.id == 'moon' ? _controller.moon : null,
        constellation: constellation == null
            ? null
            : '${l10n.constellationPrefix} $constellation',
        onClose: () => Navigator.of(sheetContext).pop(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = PlanetariumL10n(Localizations.localeOf(context));
    final condition = skyConditionLabel(
      skyConditionForSunAltitude(_controller.sunAltitudeDeg),
      l10n.isAr,
    );
    final visibleCount = _controller.bodies
        .where((b) => b.isAboveHorizon)
        .length;

    return Scaffold(
      backgroundColor: const Color(0xFF081530),
      appBar: AppBar(
        title: Text(l10n.title),
        backgroundColor: const Color(0xFF081530),
        foregroundColor: const Color(0xFFFBF7EE),
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final heading = _controller.liveOrientation
              ? _controller.heading
              : null;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              SectionHeader(
                eyebrow: l10n.subtitle,
                title: l10n.title,
                subtitle:
                    '${l10n.skyConditionLabel}: $condition · '
                    '${SkyNumerals.format(visibleCount)} ${l10n.bodiesAboveHorizon}',
              ),
              const SizedBox(height: 6),
              Semantics(
                label: l10n.domeSemantics,
                child: RepaintBoundary(
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: Container(
                      key: _domeKey,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0x33D9A441)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final size = constraints.biggest;
                          final center = size.center(Offset.zero);
                          final radius =
                              math.min(size.width, size.height) / 2 - 32;
                          final projection = DomeProjection(
                            size: size,
                            center: center,
                            radius: radius,
                            transform: _controller.transform,
                            headingDeg: heading,
                          );
                          return DomeGestureZone(
                            onGesture: _onGesture,
                            child: CustomPaint(
                              painter: SkyDomePainter(
                                bodies: _controller.bodies,
                                sunAltitudeDeg: _controller.sunAltitudeDeg,
                                time: _controller.shownTime,
                                latitude: widget.latitude,
                                longitude: widget.longitude,
                                constellations: _controller.constellations,
                                isArabic: l10n.isAr,
                                projection: projection,
                                repaint: _twinkle,
                                twinkle: _twinkle,
                                twinklePhase: _twinkle.value,
                                moonIlluminationPercent:
                                    _controller.moon.illuminationPercent,
                                moonWaxing: _controller.moon.elongationDeg >= 0,
                                selectedBodyId: _controller.selectedBodyId,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // زر البوصلة الحية + شريط الزمن.
              Row(
                children: [
                  SizedBox(
                    height: skyTouchTarget,
                    child: FilledButton.tonalIcon(
                      onPressed: _toggleLive,
                      icon: Icon(
                        _controller.liveOrientation
                            ? Icons.explore
                            : Icons.explore_off_outlined,
                        size: 18,
                      ),
                      label: Text(
                        _controller.liveOrientation
                            ? l10n.liveCompassOn
                            : l10n.liveCompassOff,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _controller.liveOrientation
                          ? l10n.liveCompassTooltipOn
                          : l10n.liveCompassTooltipOff,
                      style: const TextStyle(
                        color: Color(0xFFA9C7E8),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              if (_controller.liveOrientation &&
                  _orientation.state.value != CompassState.active)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _orientation.state.value == CompassState.denied
                        ? l10n.compassPermissionDenied
                        : l10n.compassUnavailable,
                    style: const TextStyle(
                      color: Color(0xFFE4A79A),
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              // موقع الرصد الفعلي (شفافية عند استخدام موقع افتراضي).
              Row(
                children: [
                  Icon(
                    widget.isDefaultLocation
                        ? Icons.location_off_outlined
                        : Icons.location_on_outlined,
                    size: 14,
                    color: widget.isDefaultLocation
                        ? const Color(0xFFE4A79A)
                        : const Color(0xFFA9C7E8),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      () {
                        final label =
                            (widget.locationLabel == null ||
                                widget.locationLabel!.trim().isEmpty)
                            ? (l10n.isAr
                                  ? 'موقع غير محدد'
                                  : 'Location unavailable')
                            : widget.locationLabel!.trim();
                        if (widget.isDefaultLocation) {
                          return l10n.isAr
                              ? '$label — إحداثيات افتراضية تُستخدم للحساب حتى يحدد المستخدم موقعه'
                              : '$label — default coordinates used until you set a location';
                        }
                        return l10n.isAr
                            ? 'موقع الرصد: $label'
                            : 'Observer location: $label';
                      }(),
                      style: TextStyle(
                        color: widget.isDefaultLocation
                            ? const Color(0xFFE4A79A)
                            : const Color(0xFFA9C7E8),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TimeScrubber(
                baseTime: _controller.baseTime,
                shownTime: _controller.shownTime,
                nowLabel: l10n.nowButton,
                onChanged: (time) => _controller.setTime(time),
              ),
              if (_controller.scrubError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.skyComputationError,
                    style: const TextStyle(
                      color: Color(0xFFE4A79A),
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              // أزرار بديلة لchoose الجرم (بدائل لمسية لا تقل عن 48dp).
              Wrap(
                spacing: skyGap,
                runSpacing: skyGap,
                children: [
                  for (final body in _controller.bodies)
                    Semantics(
                      button: true,
                      label:
                          '${l10n.viewLabel} '
                          '${l10n.isAr ? body.visual.nameAr : body.visual.nameEn}',
                      child: SizedBox(
                        height: skyTouchTarget,
                        child: InkWell(
                          onTap: () => _openInspector(body),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: body.isAboveHorizon
                                  ? const Color(0x336FD0C8)
                                  : const Color(0x14142A55),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0x33D9A441),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  switch (body.visual.kind) {
                                    SkyObjectKind.sun =>
                                      Icons.wb_sunny_outlined,
                                    SkyObjectKind.moon =>
                                      Icons.nightlight_outlined,
                                    SkyObjectKind.planet => Icons.circle,
                                  },
                                  size: 16,
                                  color: body.visual.color,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  l10n.isAr
                                      ? body.visual.nameAr
                                      : body.visual.nameEn,
                                  style: TextStyle(
                                    color: body.isAboveHorizon
                                        ? const Color(0xFFFBF7EE)
                                        : const Color(0xFFA9C7E8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SourceBadge(
                source: l10n.skySource,
                fetchedAt: _controller.shownTime,
              ),
              const SizedBox(height: 10),
              Text(
                l10n.skyDisclaimer,
                style: const TextStyle(color: Color(0xFFA9C7E8), fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}
