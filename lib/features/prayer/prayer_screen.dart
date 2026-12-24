import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/navigation/noor_link_bus.dart';
import '../../core/prefs.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
import '../../services/prayer_service.dart';
import '../../widgets/common.dart';

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key, this.embedded = false});

  /// عند التضمين داخل «المواقيت والكون» نعرض المحتوى بلا Scaffold إضافي.
  final bool embedded;

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  PrayerTimes? _times;
  PrayerTimes? _tomorrow;
  ({double lat, double lng})? _location;
  AppFailure? _error;
  bool _errorIsPermission = false;
  bool _usingFallback = false;
  bool _loading = true;
  double? _heading;
  StreamSubscription<CompassEvent>? _compassSub;
  Timer? _ticker;
  final ValueNotifier<Duration> _remaining = ValueNotifier(Duration.zero);
  DateTime? _nextAt;
  String _nextKey = 'fajr';

  @override
  void initState() {
    super.initState();
    prayerSettingsRevision.addListener(_onSettingsChanged);
    _load();
    try {
      _compassSub = FlutterCompass.events?.listen((e) {
        if (!mounted) return;
        setState(() => _heading = e.heading);
      }, onError: (_) {});
    } catch (_) {
      // No compass sensor on this platform (e.g. Windows desktop).
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    prayerSettingsRevision.removeListener(_onSettingsChanged);
    _compassSub?.cancel();
    _ticker?.cancel();
    _remaining.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    _load();
  }

  Future<void> _load({bool requestLocation = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loc = await prayerService.locateDetailed(
        allowPermissionRequest: requestLocation,
      );
      final now = DateTime.now();
      final times = prayerService.today(loc.lat, loc.lng);
      final tomorrow = prayerService.tomorrow(loc.lat, loc.lng);
      if (!mounted) return;
      setState(() {
        _location = (lat: loc.lat, lng: loc.lng);
        _usingFallback = loc.fallback;
        _times = times;
        _tomorrow = tomorrow;
        _loading = false;
      });
      _tick();
      await notificationService.scheduleDay(
        now: now,
        timings: {
          for (final key in kActualPrayers)
            key: prayerService.timeOf(times, key)!,
        },
        tomorrowTimings: {
          for (final key in kActualPrayers)
            key: prayerService.timeOf(tomorrow, key)!,
        },
      );
      // يحدّث المنسق أيضًا حتى يلتقط تغيّر الموقع/الإعدادات فورًا دون انتظار الدورة.
      await prayerNotificationCoordinator.sync();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorIsPermission = e is PermissionFailure;
        _error = e is AppFailure ? e : const MessageFailure('locationFailed');
      });
    }
  }

  void _tick() {
    final today = _times;
    final tomorrow = _tomorrow;
    if (today == null || tomorrow == null) return;

    final next = prayerService.nextPrayer(today, tomorrow);
    if (next == null) return;
    if (mounted && (next.time != _nextAt || next.key != _nextKey)) {
      setState(() {
        _nextKey = next.key;
        _nextAt = next.time;
      });
    }
    _remaining.value = next.time.difference(DateTime.now());
  }

  String _prayerName(BuildContext context, String key) {
    final isEn = Localizations.localeOf(context).languageCode == 'en';
    final table = isEn ? kPrayerNamesEn : kPrayerNamesAr;
    return table[key] ?? kPrayerNamesAr[key] ?? key;
  }

  String _format(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    if (_loading) return LoadingView(l10n.loadingPrayer);
    if (_error != null) {
      return ErrorView(
        failure: MessageFailure(
          _errorIsPermission
              ? l10n.locationPermissionRequired
              : l10n.locationFailed,
        ),
        onRetry: _load,
      );
    }
    final usingFallback = _usingFallback;
    final times = _times!;
    final qibla = PrayerService.qiblaBearing(_location!.lat, _location!.lng);

    Widget? fallbackBanner;
    if (usingFallback) {
      fallbackBanner = Card(
        color: Colors.orange.shade700,
        margin: const EdgeInsets.only(bottom: 12),
        child: ListTile(
          leading: const Icon(Icons.location_off_outlined, color: Colors.white),
          title: Text(
            l10n.fallbackLocation,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
          subtitle: const Text(
            'يتم استخدام إحداثيات القاهرة/6 أكتوبر الاحتياطية. فعّل الموقع لتحديث المواقيت لمكانك.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          isThreeLine: true,
          trailing: TextButton(
            onPressed: () => _load(requestLocation: true),
            child: const Text(
              'تحديد موقعي',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      );
    }

    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?fallbackBanner,
          // Card "الصلاة القادمة" بتصميم مضغوط
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    l10n.nextPrayer,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _prayerName(context, _nextKey),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ValueListenableBuilder<Duration>(
                    valueListenable: _remaining,
                    builder: (context, value, _) => Text(
                      _format(value),
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontFamily: 'monospace'),
                    ),
                  ),
                  if (_nextAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.scheduledAt(
                          '${_nextAt!.hour.toString().padLeft(2, '0')}:${_nextAt!.minute.toString().padLeft(2, '0')}',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Text(
            l10n.todayTimes,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...kPrayerOrder.map((key) {
            final time = prayerService.timeOf(times, key);
            if (time == null) return const SizedBox.shrink();
            final isSunrise = key == 'sunrise';
            final formattedTime =
                '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _prayerName(context, key),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isSunrise ? l10n.notPrayer : l10n.adhanAlert,
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formattedTime,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (!isSunrise) ...[
                      const SizedBox(width: 8),
                      FutureBuilder<bool>(
                        future: AppPrefs.notificationEnabled(key),
                        initialData: true,
                        builder: (context, snap) => Switch(
                          value: snap.data ?? true,
                          onChanged: (v) async {
                            await AppPrefs.setNotificationEnabled(key, v);
                            await _load();
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          Text(
            l10n.qiblaDirection,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  if (_heading == null)
                    Text(
                      l10n.compassUnavailable,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    )
                  else ...[
                    Transform.rotate(
                      angle: ((qibla - _heading!) * 3.1415926535 / 180),
                      child: Icon(
                        Icons.navigation,
                        size: 64,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    l10n.angleFromNorth(qibla.toStringAsFixed(1)),
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'أذكار سريعة',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.mosque_outlined),
                  title: const Text('أذكار بعد الصلاة'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () =>
                      NoorLinkBus.instance.openAthkarCategory('afterPrayer'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.wb_sunny_outlined),
                  title: const Text('أذكار الصباح'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () =>
                      NoorLinkBus.instance.openAthkarCategory('morning'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.nightlight_outlined),
                  title: const Text('أذكار المساء'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () =>
                      NoorLinkBus.instance.openAthkarCategory('evening'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (widget.embedded) return content;
    return Scaffold(body: content);
  }
}
