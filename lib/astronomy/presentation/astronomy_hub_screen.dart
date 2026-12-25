/// مدخل الميزة الفلكية مستقل عن التبويبات الخمسة؛ يُفتح من الإعدادات.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import '../services/astronomy_location.dart';
import '../services/astronomy_notification_scheduler.dart';
import '../domain/sky_calculator.dart';
import './planetarium/planetarium_controller.dart';
import './planetarium/dome_projection.dart';
import './planetarium/touch_handler.dart';
import './planetarium/sky_dome_canvas.dart';
import './egyptian_heritage_screen.dart';
import './notification_screen.dart';
import './astronomy_sources_screen.dart';
import './astronomy_year_screen.dart';
import './planetarium/planetarium_screen.dart';

class AstronomyHubScreen extends StatefulWidget {
  const AstronomyHubScreen({
    super.key,
    required this.repository,
    required this.scheduler,
    this.locationResolver = const AstronomyLocationResolver(),
    this.embedded = false,
  });

  /// عند التضمين داخل «المواقيت والكون» نعرض المحتوى بلا Scaffold إضافي.
  final bool embedded;

  final AstronomyRepository repository;
  final AstronomyNotificationScheduler scheduler;
  final AstronomyLocationResolver locationResolver;

  @override
  State<AstronomyHubScreen> createState() => _AstronomyHubScreenState();
}

class _AstronomyHubScreenState extends State<AstronomyHubScreen>
    with SingleTickerProviderStateMixin {
  AstronomyLocation? _location;
  DailySkySnapshot? _snapshot;
  Timer? _refreshTimer;
  SkyCalculator? _calculator;
  PlanetariumController? _planetarium;
  AnimationController? _twinkle;
  double _domeLatitude = 30.0444;
  double _domeLongitude = 31.2357;

  @override
  void initState() {
    super.initState();
    _calculator = SkyCalculator();
    _twinkle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    _planetarium = PlanetariumController(
      positionsAt: (time) => _calculator!.positionsAt(
        atLocal: time,
        latitude: _domeLatitude,
        longitude: _domeLongitude,
      ),
      moonAt: (time) => _calculator!.moonInfoAt(time),
      latitude: _domeLatitude,
      longitude: _domeLongitude,
      initialTime: DateTime.now(),
    );
    _planetarium!.loadConstellations();
    _locationResolverResolve();
    _startRefreshTimer();
  }

  Future<void> _locationResolverResolve() async {
    final location = await widget.locationResolver.resolve();
    if (!mounted) return;
    setState(() => _location = location);
    _domeLatitude = location.latitude;
    _domeLongitude = location.longitude;
    _planetarium?.setTime(DateTime.now());
  }

  void _startRefreshTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (!mounted) return;
      setState(() {});
      await _refreshSnapshot();
    });
  }

  Future<void> _refreshSnapshot() async {
    if (_location == null) return;
    final now = DateTime.now();
    try {
      final snapshot = await widget.repository.snapshotForDay(
        localDate: now,
        observingAtLocal: now,
        latitude: _location!.latitude,
        longitude: _location!.longitude,
        forceRefresh: true,
      );
      if (!mounted) return;
      setState(() => _snapshot = snapshot);
    } catch (_) {
      // silently retry next period
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _twinkle?.dispose();
    _planetarium?.dispose();
    super.dispose();
  }

  /// يبني لوحة القبة السماوية التفاعلية المدمجة داخل الـ hero.
  Widget _buildSkyDome() {
    final controller = _planetarium;
    if (controller == null) {
      return const SizedBox(
        height: 240,
        child: ColoredBox(color: Color(0xFF081530)),
      );
    }
    final heading = controller.liveOrientation ? controller.heading : null;
    return SizedBox(
      height: 240,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final center = size.center(Offset.zero);
            final radius = math.min(size.width, size.height) / 2 - 16;
            final projection = DomeProjection(
              size: size,
              center: center,
              radius: radius,
              transform: controller.transform,
              headingDeg: heading,
            );
            return DomeGestureZone(
              onGesture: (gesture) {
                controller.applyGesture(gesture);
              },
              child: CustomPaint(
                painter: SkyDomePainter(
                  bodies: controller.bodies,
                  sunAltitudeDeg: controller.sunAltitudeDeg,
                  time: controller.shownTime,
                  latitude: _domeLatitude,
                  longitude: _domeLongitude,
                  constellations: controller.constellations,
                  isArabic: true,
                  projection: projection,
                  repaint: _twinkle,
                  twinkle: _twinkle!,
                  twinklePhase: _twinkle!.value,
                  moonIlluminationPercent: controller.moon.illuminationPercent,
                  moonWaxing: controller.moon.elongationDeg >= 0,
                  selectedBodyId: controller.selectedBodyId,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final location = _location ?? AstronomyLocation.cairo;

    // --- LIVE SKYDOME HERO CARD ---
    final skyHero = Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // header with title + location + refresh
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.thumb_up_alt_outlined,
                  color: Colors.blue,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'القبة السماوية الحية',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                // expand button -> full screen planetarium
                Tooltip(
                  message: 'توسيع',
                  child: IconButton(
                    icon: const Icon(Icons.fullscreen_outlined, size: 20),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PlanetariumScreen(
                          latitude: _domeLatitude,
                          longitude: _domeLongitude,
                          locationLabel:
                              _location?.labelAr ??
                              AstronomyLocation.cairo.labelAr,
                          isDefaultLocation: _location?.isDefault ?? true,
                        ),
                      ),
                    ),
                  ),
                ),
                // refresh button
                Tooltip(
                  message: 'تحديث',
                  child: IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: () async {
                      setState(() {});
                      await _refreshSnapshot();
                    },
                  ),
                ),
              ],
            ),
          ),
          // status bar with location + time
          _statusBar(),
          const SizedBox(height: 8),
          // live SkyDome canvas (fixed height, clipped, interactive)
          _buildSkyDome(),
          const SizedBox(height: 8),
          // live status chips: moon phase & illumination, visible bodies
          _liveStatusChips(),
        ],
      ),
    );

    // --- SECONDARY SECTIONS BELOW HERO ---
    // Exact order requested:
    // 1. أحداث السنة
    // 2. الفلك المصري القديم
    // 3. إشعارات الفلك
    // 4. مصادر الفلك
    final secondarySections = <Widget>[
      // أحداث السنة
      Card(
        child: ListTile(
          leading: const Icon(Icons.event_note_outlined),
          title: const Text('أحداث السنة'),
          subtitle: const Text(
            'تصفّح شهرًا بشهر: أطوار وفصول وظواهر وشروق/غروب محسوبة، '
            'والكسوف والشهب من لقطة موثّقة',
          ),
          trailing: const Icon(Icons.arrow_back_ios_new),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AstronomyYearScreen(
                repository: widget.repository,
                scheduler: widget.scheduler,
                location: location,
              ),
            ),
          ),
        ),
      ),
      // الفلك المصري القديم
      Card(
        child: ListTile(
          leading: const Icon(Icons.history_edu_outlined),
          title: const Text('الفلك المصري القديم'),
          subtitle: const Text(
            'الشعرى وسوبدت، التقويم القبطي، دورة سوتيس، والمصادر',
          ),
          trailing: const Icon(Icons.arrow_back_ios_new),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const EgyptianHeritageScreen(),
            ),
          ),
        ),
      ),
      // إشعارات الفلك
      Card(
        child: ListTile(
          leading: const Icon(Icons.notifications_outlined),
          title: const Text('إشعارات الفلك'),
          subtitle: const Text('اختر الأحداث التي تهمك، وافحص مصادرها'),
          trailing: const Icon(Icons.arrow_back_ios_new),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AstronomyNotificationScreen(
                repository: widget.repository,
                scheduler: widget.scheduler,
              ),
            ),
          ),
        ),
      ),
      // مصادر الفلك
      Card(
        child: ListTile(
          leading: const Icon(Icons.gavel_outlined),
          title: const Text('مصادر الفلك وتراخيصه'),
          subtitle: const Text(
            'Meeus وIAU وNASA وastronomy-engine بإسناد محلي',
          ),
          trailing: const Icon(Icons.arrow_back_ios_new),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AstronomySourcesScreen(),
            ),
          ),
        ),
      ),
    ];

    // --- LAYOUT ---
    // SkyDome hero at top, then secondary sections, then footer text.
    // We use a SingleChildScrollView to avoid RenderFlex overflow on small screens.
    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          skyHero,
          const SizedBox(height: 24),
          ...secondarySections,
          const SizedBox(height: 12),
          const Text(
            'الحسابات المحلية مبنية على خوارزميات Meeus عبر astronomia 1.1.1. '
            'أحداث ناسا مراجعة من صفحاتها الرسمية، وكل حدث يحمل مصدرها.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: const Text('الفلك وأسرار السماء')),
      body: content,
    );
  }

  Widget _statusBar() {
    final now = DateTime.now();
    final locLabel = _location?.labelAr ?? AstronomyLocation.cairo.labelAr;
    final moonInfo =
        _snapshot?.moon ??
        MoonPhaseInfo(
          nameAr: '',
          illuminationPercent: 0,
          phaseAngleDeg: 0,
          elongationDeg: 0,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          // location badge
          Chip(
            label: Text(locLabel, style: const TextStyle(fontSize: 10)),
            avatar: const Icon(Icons.location_on, size: 14),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          ),
          const Spacer(),
          // live timestamp
          Text(
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
            style: const TextStyle(fontSize: 10, color: Colors.grey),
          ),
          // moon phase chip
          Chip(
            label: Text(
              moonInfo.nameAr.isNotEmpty ? moonInfo.nameAr : '−',
              style: const TextStyle(fontSize: 10),
            ),
            avatar: const Icon(Icons.wb_sunny, size: 14),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          ),
          // refresh action
          Tooltip(
            message: 'Refresh',
            child: IconButton(
              icon: const Icon(Icons.refresh, size: 16),
              onPressed: () async {
                setState(() {});
                await _refreshSnapshot();
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Chips حية: مرحلة القمر ونسبة الإضاءة، الأجرام الظاهرة الآن.
  Widget _liveStatusChips() {
    final moonInfo = _snapshot?.moon;
    final moonName = moonInfo != null && moonInfo.nameAr.isNotEmpty
        ? moonInfo.nameAr
        : '—';
    final moonIllum = moonInfo != null
        ? moonInfo.illuminationPercent.toStringAsFixed(0)
        : '—';
    // جرّب إيجاد أقوى جرم ظاهر من الـ snapshot أو من الحساب الحالي.
    final bodies = <String>[];
    if (_snapshot != null) {
      for (final p in _snapshot!.positions) {
        if (p.isAboveHorizon) bodies.add(p.id);
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          // moon phase & illumination chip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wb_sunny, size: 14, color: Colors.blue),
                const SizedBox(width: 6),
                Text(
                  'القمر: $moonName — $moonIllum%',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
          // visible bodies chip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star, size: 14, color: Colors.amber),
                const SizedBox(width: 6),
                Text(
                  bodies.isNotEmpty
                      ? 'الأجرام الظاهرة: ${bodies.length}'
                      : 'الأجرام الظاهرة: —',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
          // sidereal/local state chip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.schedule, size: 14, color: Colors.green),
                const SizedBox(width: 6),
                Text(
                  'الوضع: ${_snapshot?.times.polarNight == true
                      ? 'ليل قطبي'
                      : _snapshot?.times.polarDay == true
                      ? 'نهار قطبي'
                      : 'عادي'}',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
