/// خفيف جدًا: مكان واحد لإنشاء الخدمات ومشاركتها. لا نستخدم أي حزمة DI خارجية.
library;

import 'dart:async';
import 'dart:developer' show log;

import 'package:material_ui/material_ui.dart';

import '../astronomy/data/astro_store.dart';
import '../astronomy/data/astronomy_repository.dart';
import '../astronomy/data/horizons_client.dart';
import '../astronomy/domain/sky_calculator.dart';
import '../astronomy/presentation/design/sky_numbers.dart';
import '../astronomy/services/astronomy_notification_scheduler.dart';
import '../services/audio_handler.dart';
import '../services/daily_notification_service.dart';
import '../services/device_timezone.dart';
import '../services/download_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_notification_coordinator.dart';
import '../services/prayer_service.dart';
import '../services/quran_service.dart';
import '../services/radio_catalog_service.dart';
import '../services/reciter_catalog_service.dart';
import '../services/remote_config_service.dart';
import '../services/search_service.dart';
import '../services/user_sync_service.dart';
import 'api.dart';
import 'db.dart';
import 'navigation/noor_link_bus.dart';
import 'update/app_update_service.dart';
import 'update/app_updater_executor.dart';

/// عصب الربط المركزي بين التبويبات ومسارات الفهرس.
final NoorLinkBus noorLinkBus = NoorLinkBus.instance;

final ApiClient api = ApiClient();
final AppDatabase database = AppDatabase.instance;

final QuranService quranService = QuranService(database: database);
final ReciterCatalogService reciterCatalogService = ReciterCatalogService();
final RadioCatalogService radioCatalogService = RadioCatalogService();
final SearchService searchService = SearchService(db: database, api: api);
final PrayerService prayerService = PrayerService();
final NotificationService notificationService = NotificationService(
  timezoneReader: defaultDeviceTimezoneReader,
);
final PrayerNotificationCoordinator prayerNotificationCoordinator =
    PrayerNotificationCoordinator(
      notifications: notificationService,
      prayerService: prayerService,
      timezoneReader: defaultDeviceTimezoneReader,
    );

/// ميزة الفلك مستقلة عن التبويبات الستة؛ تُفتح من الإعدادات.
final AstronomyRepository astronomyRepository = AstronomyRepository(
  calculator: const SkyCalculator(),
  store: DbAstroStore(db: database),
  horizons: HorizonsClient(),
);
final AstronomyNotificationScheduler astronomyNotificationScheduler =
    AstronomyNotificationScheduler();

/// إشعار يومي موحّد عند 07:00 (أو وقت محلي يختاره المستخدم).
final DailyNotificationService dailyNotificationService =
    DailyNotificationService(
      db: database,
      astronomyRepository: astronomyRepository,
      timezoneReader: () => resolveDeviceTimezone(),
    );
final DailyNotificationCoordinator dailyNotificationCoordinator =
    DailyNotificationCoordinator(
      service: dailyNotificationService,
      timezoneReader: () => resolveDeviceTimezone(),
    );

/// يُزاد عند تغيير إعدادات المواقيت كي تعيد شاشة الصلاة التحميل فورًا.
final ValueNotifier<int> prayerSettingsRevision = ValueNotifier<int>(0);
bool _prayerScheduleListenerAttached = false;

final DownloadService downloadService = DownloadService(db: database);

/// فحص تحديثات GitHub Releases وتنفيذ التحديث حسب المنصة.
final AppUpdateService appUpdateService = AppUpdateService();
final AppUpdaterExecutor appUpdaterExecutor = AppUpdaterExecutor();

/// نسخة واحدة ثابتة من handler الصوت.
///
/// شاشة الاستماع تربط Streams بها في أول إطار، و`AudioService.init` يُستدعى
/// بعد ذلك. لذلك يجب أن يعيد المُنشئ **نفس** النسخة؛ استبدال المتغير العام
/// بنسخة جديدة كان يترك الواجهة على مشغّل منفصل عن خدمة الخلفية والإشعار.
final NoorAudioHandler _audioHandlerInstance = NoorAudioHandler();
NoorAudioHandler audioHandler = _audioHandlerInstance;

Future<void> _reschedulePrayer() async {
  await prayerNotificationCoordinator.sync();
}

Future<void> initServices() async {
  try {
    await initAudioHandler(handler: _audioHandlerInstance);
  } catch (error, stack) {
    // نُبقي النسخة نفسها حتى تظل الواجهة قادرة على تشغيل الملفات المحلية
    // دون خدمة الخلفية، بدل استبدالها بمشغّل لا تعرفه الشاشة المفتوحة.
    log(
      'AudioService.init failed; continuing with local playback only',
      name: 'NoorStartup',
      error: error,
      stackTrace: stack,
      level: 900,
    );
  }
  await _safeInit('prayer', prayerService.loadSettings);
  if (!_prayerScheduleListenerAttached) {
    prayerSettingsRevision.addListener(() {
      unawaited(
        _safeInit('prayer notifications after settings', _reschedulePrayer),
      );
    });
    _prayerScheduleListenerAttached = true;
  }
  await _safeInit('prayer notifications', _reschedulePrayer);
  prayerNotificationCoordinator.startMonitoring();
  await _safeInit('daily notifications', dailyNotificationCoordinator.sync);
  dailyNotificationCoordinator.startMonitoring();
  await _safeInit('astronomy numerals', SkyNumerals.load);
  await _safeInit('downloads', downloadService.init);
  await _safeInit('remote config', RemoteConfigService.instance.start);
  await _safeInit('user sync', UserSyncService.instance.start);
  // لا ننتظر فحص التحديثات حتى لا يتأخر الإقلاع عند ضعف الشبكة.
  unawaited(
    _safeInit(
      'app updates',
      appUpdateService.checkOnStartup,
      timeout: const Duration(seconds: 10),
    ),
  );
}

Future<void> _safeInit(
  String name,
  Future<void> Function() task, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  try {
    await task().timeout(timeout);
  } catch (error) {
    // لا نُسقط التطبيق بسبب خدمة واحدة، لكن نسجّل سبب الفشل ليظهر في
    // logcat بدل أن تظهر الشاشة فارغة بلا تفسير.
    log(
      'startup task "$name" failed',
      name: 'NoorStartup',
      error: error,
      level: 900,
    );
  }
}
