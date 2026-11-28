import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/prefs.dart';
import '../../services/prayer_service.dart';
import '../../widgets/common.dart';

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  PrayerTimes? _times;
  PrayerTimes? _tomorrow;
  ({double lat, double lng})? _location;
  AppFailure? _error;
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
    _compassSub = FlutterCompass.events?.listen((e) {
      if (!mounted) return;
      setState(() => _heading = e.heading);
    }, onError: (_) {});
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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loc = await prayerService.cachedOrLocate();
      if (loc == null) throw const PermissionFailure(what: 'الموقع');
      final now = DateTime.now();
      final times = prayerService.today(loc.lat, loc.lng);
      final tomorrow = prayerService.tomorrow(loc.lat, loc.lng);
      if (!mounted) return;
      setState(() {
        _location = loc;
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure
            ? e
            : const MessageFailure('تعذّر تحديد الموقع.');
      });
    }
  }

  void _tick() {
    final today = _times;
    final tomorrow = _tomorrow;
    if (today == null || tomorrow == null) return;

    // نبحث في يومي اليوم والغد، فلا يتجمّد العدّاد عند الفجر التالي أبدًا.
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

  String _format(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ جلب المواقيت…');
    if (_error != null) {
      return ErrorView(failure: _error!, onRetry: _load);
    }
    final times = _times!;
    final qibla = PrayerService.qiblaBearing(_location!.lat, _location!.lng);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      children: [
        // Card "الصلاة القادمة" بتصميم مضغوط
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الصلاة القادمة',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    kPrayerNamesAr[_nextKey] ?? '',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ValueListenableBuilder<Duration>(
                  valueListenable: _remaining,
                  builder: (context, value, _) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _format(value),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
                if (_nextAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'موعدها ${_nextAt!.hour.toString().padLeft(2, '0')}:${_nextAt!.minute.toString().padLeft(2, '0')}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'مواقيت اليوم',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        ...kPrayerOrder.map((key) {
          final time = prayerService.timeOf(times, key);
          if (time == null) return const SizedBox.shrink();
          return Card(
            margin: const EdgeInsets.only(bottom: 4),
            child: ListTile(
              minTileHeight: 48,
              title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  kPrayerNamesAr[key]!,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              trailing: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              subtitle: key == 'sunrise'
                  ? const Text('ليست صلاة')
                  : FutureBuilder<bool>(
                      future: AppPrefs.notificationEnabled(key),
                      initialData: true,
                      builder: (context, snap) => SwitchListTile(
                        value: snap.data ?? true,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: const Text(
                            'تنبيه الأذان',
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                        onChanged: (v) async {
                          await AppPrefs.setNotificationEnabled(key, v);
                          await _load();
                        },
                      ),
                    ),
            ),
          );
        }),
        const SizedBox(height: 12),
        const Text(
          'اتجاه القبلة',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_heading == null)
                  const Text(
                    'البوصلة غير متاحة على هذا الجهاز. يمكنك استخدام الزاوية التقريبية أدناه.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  )
                else
                  Transform.rotate(
                    angle: ((qibla - _heading!) * 3.1415926535 / 180),
                    child: Icon(
                      Icons.navigation,
                      size: 64,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'الزاوية من الشمال: ${qibla.toStringAsFixed(1)}°',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
