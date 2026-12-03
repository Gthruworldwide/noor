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
import '../services/device_timezone.dart';
import '../services/download_service.dart';
import '../services/hadith_service.dart';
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

final ApiClient api = ApiClient();
final AppDatabase database = AppDatabase.instance;

final QuranService quranService = QuranService();
final ReciterCatalogService reciterCatalogService = ReciterCatalogService();
final RadioCatalogService radioCatalogService = RadioCatalogService();
final HadithService hadithService = HadithService(api: api, db: database);
final SearchService searchService = SearchService(
  db: database,
  api: api,
);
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

/// يُزاد عند تغيير إعدادات المواقيت كي تعيد شاشة الصلاة التحميل فورًا.
final ValueNotifier<int> prayerSettingsRevision = ValueNotifier<int>(0);
bool _prayerScheduleListenerAttached = false;

final DownloadService downloadService = DownloadService(db: database);

/// handler الصوتي النشط (يعمل حتى إذا تعذّرت خدمة الخلفية).
/// يسقط إلى SilentAudioHandler فقط لو تعذّرت التهيئة في البداية، ولا يُستبدل أبدا خلال تشغيل التطبيق.
NoorAudioHandler audioHandler = NoorAudioHandler();

Future<void> _reschedulePrayer() async {
  await prayerNotificationCoordinator.sync();
}

Future<void> initServices() async {
  try {
    audioHandler = await initAudioHandler();
  } catch (error, stack) {
    log(
      'AudioService.init failed; continuing with SilentAudioHandler',
      name: 'NoorStartup',
      error: error,
      stackTrace: stack,
      level: 800,
    );
    audioHandler = SilentAudioHandler();
  }
  await _safeInit('prayer', prayerService.loadSettings);
  if (!_prayerScheduleListenerAttached) {
    prayerSettingsRevision.addListener(() {
      unawaited(
        _safeInit(
          'prayer notifications after settings',
          _reschedulePrayer,
        ),
      );
    });
    _prayerScheduleListenerAttached = true;
  }
  await _safeInit('prayer notifications', _reschedulePrayer);
  prayerNotificationCoordinator.startMonitoring();
  await _safeInit('astronomy numerals', SkyNumerals.load);
  await _safeInit('downloads', downloadService.init);
  await _safeInit('remote config', RemoteConfigService.instance.start);
  await _safeInit('user sync', UserSyncService.instance.start);
}

Future<void> _safeInit(String name, Future<void> Function() task) async {
  try {
    await task().timeout(const Duration(seconds: 5));
  } catch (_) {
    // Startup diagnostics are intentionally silent; failing features report
    // their own errors when opened. Never let one plugin block the app.
  }
}
