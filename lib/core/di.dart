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
import '../discovery/services/daily_discovery_engine.dart';
import '../discovery/services/daily_discovery_service.dart';
import '../discovery/services/discovery_event_source.dart';
import '../discovery/services/discovery_section_service.dart';
import '../discovery/services/prayer_summary.dart';
import '../identity/repositories/identity_repository.dart';
import '../identity/services/birth_sky_service.dart';
import '../identity/services/discovery_notification_scheduler.dart';
import '../services/ai_service.dart';
import '../services/audio_handler.dart';
import '../services/device_timezone.dart';
import '../services/download_service.dart';
import '../services/hadith_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_notification_coordinator.dart';
import '../services/prayer_service.dart';
import '../services/quran_service.dart';
import '../services/search_service.dart';
import 'api.dart';
import 'db.dart';
import 'navigation.dart';

final ApiClient api = ApiClient();
final AppDatabase database = AppDatabase.instance;

final QuranService quranService = QuranService(api: api, db: database);
final HadithService hadithService = HadithService(api: api, db: database);
final AiService aiService = AiService(api: api);
final SearchService searchService = SearchService(
  db: database,
  ai: aiService,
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

/// ميزة الفلك مستقلة عن التبويبات الخمسة؛ تُفتح من الإعدادات.
final AstronomyRepository astronomyRepository = AstronomyRepository(
  calculator: const SkyCalculator(),
  store: DbAstroStore(db: database),
  horizons: HorizonsClient(),
);
final AstronomyNotificationScheduler astronomyNotificationScheduler =
    AstronomyNotificationScheduler();

/// الهوية والاكتشاف اليومي: مستقلان عن التبويبات الخمسة، وكل بياناتهما محلية.
final IdentityRepository identityRepository = IdentityRepository();
final PrayerSummaryProvider prayerSummaryProvider = PrayerSummaryProvider(
  prayerService: prayerService,
);
final DailyDiscoveryService dailyDiscoveryService = DailyDiscoveryService(
  repository: astronomyRepository,
  identityRepository: identityRepository,
  eventSource: DiscoveryEventSource(),
  engine: const DailyDiscoveryEngine(),
  prayerProvider: prayerSummaryProvider,
);
final DiscoveryNotificationScheduler identityNotificationScheduler =
    DiscoveryNotificationScheduler(timezoneReader: defaultDeviceTimezoneReader);

/// إعادة جدولة الإشعار اليومي المجمع (مكشوف للتشغيل/الاختبار).
Future<void> rescheduleDiscoveryNotifications() =>
    identityNotificationScheduler.sync(
      identityRepository: identityRepository,
      discoveryService: dailyDiscoveryService,
    );
final BirthSkyService birthSkyService = BirthSkyService(astronomyRepository);
final DiscoverySectionService discoverySectionService = DiscoverySectionService(
  db: database,
);

/// يُزاد عند تغيير إعدادات المواقيت كي تعيد شاشة الصلاة التحميل فورًا.
final ValueNotifier<int> prayerSettingsRevision = ValueNotifier<int>(0);
bool _prayerScheduleListenerAttached = false;

final DownloadService downloadService = DownloadService(api: api, db: database);

NoorAudioHandler audioHandler = SilentAudioHandler();

/// يُستدعى بعد رسم الإطار الأول، في الخلفية. كل خطوة اختيارية ومحمية
/// حتى لا يؤخر أو يوقف عرض الواجهة.
Future<void> _reschedulePrayerAndDigest() async {
  await prayerNotificationCoordinator.sync();
  await rescheduleDiscoveryNotifications();
}

Future<void> initServices() async {
  // توجيه ضغطة الإشعار اليومي إلى شاشة الاكتشاف اليومي.
  NotificationService.onPayload = (payload) => unawaited(
    handleNotificationPayload(
      payload,
      discoveryService: dailyDiscoveryService,
      identityRepository: identityRepository,
      scheduler: identityNotificationScheduler,
    ),
  );

  // audio_service يعتمد على Activity/خدمة أصلية؛ أي فشل هنا لا يجب أن يوقف
  // بقية الإقلاع. البديل الصامت جاهز بالفعل قبل محاولة التهيئة.
  try {
    audioHandler = await initAudioHandler().timeout(const Duration(seconds: 5));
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
          _reschedulePrayerAndDigest,
        ),
      );
    });
    _prayerScheduleListenerAttached = true;
  }
  await _safeInit('prayer notifications', _reschedulePrayerAndDigest);
  prayerNotificationCoordinator.startMonitoring();
  await _safeInit('astronomy numerals', SkyNumerals.load);
  // لا تُطبَّق إعدادات الهوية عند التشغيل: شاشا الصلاة والفلك هما مصدر
  // إعدادات الإشعارات القائمة، ولا يجوز إعادة كتابتها بصمت.
  await _safeInit('downloads', downloadService.init);
  // P1: اربط الجدولة التلقائية للإشعار اليومي المجمع بحفظ الإعدادات.
  identityRepository.attachScheduler(
    scheduler: identityNotificationScheduler,
    discoveryService: dailyDiscoveryService,
  );
  // P1: جدولة الإشعار اليومي المجمع الساعة 07:00 تلقائيًا عند تشغيل التطبيق.
  await _safeInit('daily digest', rescheduleDiscoveryNotifications);
}

Future<void> _safeInit(String name, Future<void> Function() task) async {
  try {
    await task().timeout(const Duration(seconds: 5));
  } catch (_) {
    // Startup diagnostics are intentionally silent; failing features report
    // their own errors when opened. Never let one plugin block the app.
  }
}
