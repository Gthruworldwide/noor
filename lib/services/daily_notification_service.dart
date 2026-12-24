// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../astronomy/data/astronomy_repository.dart';
import '../astronomy/data/education_content.dart';
import '../astronomy/models/education_models.dart';
import '../core/db.dart';
import '../core/prefs.dart';
import '../features/athkar/athkar_data.dart';
import 'device_timezone.dart';
import 'notification_service.dart';

/// الفئات الأربع للإشعار اليومي الموحّد.
enum DailyNotifyCategory { religious, astronomical, historical, scientific }

extension DailyNotifyCategoryKey on DailyNotifyCategory {
  String get key => switch (this) {
    DailyNotifyCategory.religious => 'religious',
    DailyNotifyCategory.astronomical => 'astronomical',
    DailyNotifyCategory.historical => 'historical',
    DailyNotifyCategory.scientific => 'scientific',
  };

  String get labelAr => switch (this) {
    DailyNotifyCategory.religious => 'ديني',
    DailyNotifyCategory.astronomical => 'فلكي',
    DailyNotifyCategory.historical => 'تاريخي',
    DailyNotifyCategory.scientific => 'علمي',
  };
}

class DailyNotificationPlan {
  const DailyNotificationPlan({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAtLocal,
    required this.payload,
  });

  static const int notificationId = 3000;
  static const String channelId = 'noor_daily_summary';
  static const String channelName = 'التذكير اليومي';
  static const String channelDescription =
      'ملخص يومي واحد للفئات المفعّلة (ديني/فلكي/تاريخي/علمي).';

  final int id;
  final String title;
  final String body;
  final DateTime scheduledAtLocal;
  final String payload;
}

class DailyNotificationContent {
  const DailyNotificationContent({
    this.religious,
    this.astronomical,
    this.historical,
    this.scientific,
  });

  final String? religious;
  final String? astronomical;
  final String? historical;
  final String? scientific;

  String? forCategory(DailyNotifyCategory category) => switch (category) {
    DailyNotifyCategory.religious => religious,
    DailyNotifyCategory.astronomical => astronomical,
    DailyNotifyCategory.historical => historical,
    DailyNotifyCategory.scientific => scientific,
  };
}

class DailyNotificationSyncResult {
  const DailyNotificationSyncResult({
    required this.supported,
    required this.scheduled,
    required this.cancelled,
    required this.enabledCategories,
    this.scheduledAtLocal,
    this.message,
  });

  final bool supported;
  final bool scheduled;
  final bool cancelled;
  final List<DailyNotifyCategory> enabledCategories;
  final DateTime? scheduledAtLocal;
  final String? message;
}

class DailyNotificationPlanner {
  const DailyNotificationPlanner();

  static const int notificationId = DailyNotificationPlan.notificationId;

  DailyNotificationPlan? buildPlan({
    required DateTime now,
    required String time,
    required Map<String, bool> enabledCategories,
    required DailyNotificationContent content,
  }) {
    final enabled = DailyNotifyCategory.values
        .where((c) => enabledCategories[c.key] == true)
        .toList(growable: false);
    if (enabled.isEmpty) return null;

    final lines = <String>[];
    for (final category in enabled) {
      final summary = content.forCategory(category)?.trim();
      if (summary != null && summary.isNotEmpty) {
        lines.add('${category.labelAr}: $summary');
      } else {
        lines.add('${category.labelAr}: محتوى اليوم متاح داخل التطبيق.');
      }
    }

    final scheduledAtLocal = nextOccurrence(now, time);
    final body = lines.join('\n');
    return DailyNotificationPlan(
      id: notificationId,
      title: 'ملخص نور اليومي',
      body: body,
      scheduledAtLocal: scheduledAtLocal,
      payload: 'daily_summary:${scheduledAtLocal.toIso8601String()}',
    );
  }

  DateTime nextOccurrence(DateTime now, String time) {
    final parsed = AppPrefs.parseDailyNotificationTime(time);
    final today = DateTime(
      now.year,
      now.month,
      now.day,
      parsed.hour,
      parsed.minute,
    );
    if (today.isAfter(now)) return today;
    return today.add(const Duration(days: 1));
  }
}

class DailyNotificationService {
  DailyNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    AppDatabase? db,
    AstronomyRepository? astronomyRepository,
    AthkarRepository? athkarRepository,
    Future<String> Function()? timezoneReader,
    DateTime Function()? now,
    bool Function()? supportsNotifications,
    this.planner = const DailyNotificationPlanner(),
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _db = db ?? AppDatabase.instance,
       _astronomyRepository = astronomyRepository,
       _athkarRepository = athkarRepository ?? const AthkarRepository(),
       _timezoneReader = timezoneReader ?? (() => resolveDeviceTimezone()),
       _now = now ?? DateTime.now,
       _supportsNotificationsOverride = supportsNotifications;

  final FlutterLocalNotificationsPlugin _plugin;
  final AppDatabase _db;
  final AstronomyRepository? _astronomyRepository;
  final AthkarRepository _athkarRepository;
  final Future<String> Function() _timezoneReader;
  final DateTime Function() _now;
  final bool Function()? _supportsNotificationsOverride;
  final DailyNotificationPlanner planner;

  bool _ready = false;
  bool _unsupported = false;
  bool _mockPlatform = false;
  String? _lastSignature;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      DailyNotificationPlan.channelId,
      DailyNotificationPlan.channelName,
      channelDescription: DailyNotificationPlan.channelDescription,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: 'ic_stat_noor',
    ),
    iOS: DarwinNotificationDetails(),
  );

  bool get _supportsNotifications =>
      _supportsNotificationsOverride?.call() ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  Future<void> init() async {
    if (_ready || _unsupported) return;
    if (!_supportsNotifications) {
      _unsupported = true;
      return;
    }
    try {
      tzdata.initializeTimeZones();
      final zone = await _timezoneReader();
      await _applyTimezone(zone);

      final platformType = FlutterLocalNotificationsPlatform
          .instance
          .runtimeType
          .toString();
      final isMockPlatform = !platformType.contains('MethodChannel');
      if (isMockPlatform) {
        _mockPlatform = true;
        _ready = true;
        return;
      }

      const android = AndroidInitializationSettings('@drawable/ic_stat_noor');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const linux = LinuxInitializationSettings(defaultActionName: 'فتح');
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: android,
          iOS: darwin,
          macOS: darwin,
          linux: linux,
        ),
        onDidReceiveNotificationResponse: NotificationService.handleResponse,
      );
      _ready = true;
    } on MissingPluginException {
      _unsupported = true;
    } catch (_) {
      _unsupported = true;
    }
  }

  Future<void> _applyTimezone(String zone) async {
    try {
      tz.setLocalLocation(tz.getLocation(zone));
    } catch (_) {
      // resolveDeviceTimezone يضمن قيمة صالحة عادةً؛ لا نفشل بصمت مضلل.
    }
  }

  Future<DailyNotificationSyncResult> sync({
    DateTime? now,
    bool force = false,
  }) async {
    final moment = now ?? _now();
    final time = await AppPrefs.dailyNotificationTime();
    final enabled = <String, bool>{
      for (final category in DailyNotifyCategory.values)
        category.key: await AppPrefs.dailyNotificationEnabled(category.key),
    };
    final enabledCategories = DailyNotifyCategory.values
        .where((c) => enabled[c.key] == true)
        .toList(growable: false);

    await init();
    final zone = await _timezoneReader();
    if (_ready) {
      await _applyTimezone(zone);
    }

    final signature = _signature(
      zone: zone,
      time: time,
      enabledCategories: enabledCategories,
      now: moment,
    );
    if (!force && signature == _lastSignature) {
      return DailyNotificationSyncResult(
        supported: _ready,
        scheduled: _ready && enabledCategories.isNotEmpty,
        cancelled: _ready && enabledCategories.isEmpty,
        enabledCategories: enabledCategories,
      );
    }

    if (!_ready) {
      // لا نُبلغ عن نجاح جدولة على منصة غير مدعومة.
      return DailyNotificationSyncResult(
        supported: false,
        scheduled: false,
        cancelled: false,
        enabledCategories: enabledCategories,
        message: _unsupported
            ? 'التنبيهات اليومية المحلية غير مدعومة على هذا النظام.'
            : 'تعذّر تهيئة التنبيهات اليومية.',
      );
    }

    if (enabledCategories.isEmpty) {
      await _cancelDailyOnly();
      _lastSignature = signature;
      return DailyNotificationSyncResult(
        supported: true,
        scheduled: false,
        cancelled: true,
        enabledCategories: enabledCategories,
        message: 'لا توجد فئات مفعّلة؛ تم إلغاء الإشعار اليومي.',
      );
    }

    final content = await _buildContent(enabledCategories, moment);
    final plan = planner.buildPlan(
      now: moment,
      time: time,
      enabledCategories: enabled,
      content: content,
    );
    if (plan == null) {
      await _cancelDailyOnly();
      _lastSignature = signature;
      return DailyNotificationSyncResult(
        supported: true,
        scheduled: false,
        cancelled: true,
        enabledCategories: enabledCategories,
      );
    }

    // استبدال آمن: نفس المعرّف الحتمي فقط.
    await _cancelDailyOnly();
    try {
      final scheduledDate = tz.TZDateTime.from(plan.scheduledAtLocal, tz.local);
      if (_mockPlatform) {
        await FlutterLocalNotificationsPlatform.instance.zonedSchedule(
          id: plan.id,
          title: plan.title,
          body: plan.body,
          scheduledDate: scheduledDate,
          payload: plan.payload,
        );
      } else {
        await _plugin.zonedSchedule(
          id: plan.id,
          title: plan.title,
          body: plan.body,
          scheduledDate: scheduledDate,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: plan.payload,
        );
      }
    } on PlatformException catch (e) {
      // لا نُبلغ عن نجاح جدولة كاذب.
      return DailyNotificationSyncResult(
        supported: true,
        scheduled: false,
        cancelled: false,
        enabledCategories: enabledCategories,
        scheduledAtLocal: plan.scheduledAtLocal,
        message: 'تعذّرت جدولة الإشعار اليومي: ${e.code}',
      );
    } catch (_) {
      return DailyNotificationSyncResult(
        supported: true,
        scheduled: false,
        cancelled: false,
        enabledCategories: enabledCategories,
        scheduledAtLocal: plan.scheduledAtLocal,
        message: 'تعذّرت جدولة الإشعار اليومي.',
      );
    }

    _lastSignature = signature;
    return DailyNotificationSyncResult(
      supported: true,
      scheduled: true,
      cancelled: false,
      enabledCategories: enabledCategories,
      scheduledAtLocal: plan.scheduledAtLocal,
    );
  }

  String _signature({
    required String zone,
    required String time,
    required List<DailyNotifyCategory> enabledCategories,
    required DateTime now,
  }) {
    final normalizedTime = AppPrefs.normalizeDailyNotificationTime(time);
    final categories = enabledCategories.map((c) => c.key).join(',');
    final scheduled = planner.nextOccurrence(now, normalizedTime);
    final dayKey =
        '${scheduled.year}-${scheduled.month.toString().padLeft(2, '0')}-${scheduled.day.toString().padLeft(2, '0')}';
    return '$zone|$normalizedTime|$categories|$dayKey';
  }

  Future<void> _cancelDailyOnly() async {
    if (_mockPlatform) {
      await FlutterLocalNotificationsPlatform.instance.cancel(
        id: DailyNotificationPlan.notificationId,
      );
    } else {
      await _plugin.cancel(id: DailyNotificationPlan.notificationId);
    }
  }

  Future<DailyNotificationContent> _buildContent(
    List<DailyNotifyCategory> enabled,
    DateTime now,
  ) async {
    String? religious;
    String? astronomical;
    String? historical;
    String? scientific;

    final day = now.difference(DateTime(now.year, 1, 1)).inDays;

    if (enabled.contains(DailyNotifyCategory.religious)) {
      religious = await _religiousSummary(day);
    }
    if (enabled.contains(DailyNotifyCategory.astronomical)) {
      astronomical = await _astronomicalSummary(now);
    }
    if (enabled.contains(DailyNotifyCategory.historical)) {
      historical = _historicalSummary(day);
    }
    if (enabled.contains(DailyNotifyCategory.scientific)) {
      scientific = _scientificSummary(day);
    }

    return DailyNotificationContent(
      religious: religious,
      astronomical: astronomical,
      historical: historical,
      scientific: scientific,
    );
  }

  Future<String> _religiousSummary(int day) async {
    try {
      final surahs = await _db.surahs();
      final athkar = await _athkarRepository.load();
      final parts = <String>[];
      if (surahs.isNotEmpty) {
        final surah = surahs[day % surahs.length];
        parts.add('آية اليوم من سورة ${surah.name}');
      } else {
        parts.add('آية اليوم جاهزة للمراجعة');
      }
      if (athkar.isNotEmpty) {
        final wird = athkar[day % athkar.length];
        parts.add('ورد ${wird.titleAr}');
      }
      return parts.join(' • ');
    } catch (_) {
      return 'آية اليوم وورد الأذكار جاهزان للمراجعة.';
    }
  }

  Future<String> _astronomicalSummary(DateTime now) async {
    final repo = _astronomyRepository;
    if (repo == null) {
      return 'افتح قسم الفلك للاطلاع على أحداث السماء اليوم.';
    }
    try {
      final events = await repo.upcomingEvents(now: now, days: 1);
      if (events.isNotEmpty) {
        return 'حدث فلكي: ${events.first.nameAr}';
      }
    } catch (_) {
      // نكمل بملخص آمن.
    }
    return 'لا حدث فلكي بارز اليوم؛ يمكنك مراجعة السماء من قسم الفلك.';
  }

  String _historicalSummary(int day) {
    final topics = EducationContent.topics();
    final historical = topics
        .expand((topic) => topic.claims)
        .where(
          (claim) => claim.kind == EducationClaimKind.historicalInterpretation,
        )
        .toList(growable: false);
    if (historical.isEmpty) {
      return 'معلومة تاريخية موثقة متاحة في قسم الاكتشاف.';
    }
    return historical[day % historical.length].titleAr;
  }

  String _scientificSummary(int day) {
    final topics = EducationContent.topics();
    final scientific = topics
        .expand((topic) => topic.claims)
        .where((claim) => claim.kind == EducationClaimKind.verifiedScience)
        .toList(growable: false);
    if (scientific.isEmpty) {
      return 'معلومة علمية موثقة متاحة في قسم الاكتشاف.';
    }
    return scientific[day % scientific.length].titleAr;
  }
}

class DailyNotificationCoordinator {
  DailyNotificationCoordinator({
    required DailyNotificationService service,
    Future<String> Function()? timezoneReader,
    DateTime Function()? now,
  }) : _service = service,
       _timezoneReader = timezoneReader ?? (() => resolveDeviceTimezone()),
       _now = now ?? DateTime.now;

  final DailyNotificationService _service;
  final Future<String> Function() _timezoneReader;
  final DateTime Function() _now;

  String? _lastTimezone;
  String? _lastDayKey;
  Timer? _timer;

  Future<DailyNotificationSyncResult> sync({bool force = false}) async {
    final zone = await _timezoneReader();
    _lastTimezone = zone;
    _lastDayKey = _dayKey(_now());
    return _service.sync(now: _now(), force: force);
  }

  Future<void> syncIfNeeded() async {
    final zone = await _timezoneReader();
    final dayKey = _dayKey(_now());
    if (zone == _lastTimezone && dayKey == _lastDayKey) return;
    await sync(force: true);
  }

  void startMonitoring() {
    _timer ??= Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(syncIfNeeded()),
    );
  }

  void stopMonitoring() {
    _timer?.cancel();
    _timer = null;
  }

  static String _dayKey(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
