/// خفيف جدًا: مكان واحد لإنشاء الخدمات ومشاركتها. لا نستخدم أي حزمة DI خارجية.
library;

import 'package:material_ui/material_ui.dart';

import '../astronomy/data/astro_store.dart';
import '../astronomy/data/astronomy_repository.dart';
import '../astronomy/data/horizons_client.dart';
import '../astronomy/domain/sky_calculator.dart';
import '../astronomy/services/astronomy_notification_scheduler.dart';
import '../services/ai_service.dart';
import '../services/audio_handler.dart';
import '../services/download_service.dart';
import '../services/hadith_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_service.dart';
import '../services/quran_service.dart';
import '../services/search_service.dart';
import 'api.dart';
import 'db.dart';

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
final NotificationService notificationService = NotificationService();

/// ميزة الفلك مستقلة عن التبويبات الخمسة؛ تُفتح من الإعدادات.
final AstronomyRepository astronomyRepository = AstronomyRepository(
  calculator: const SkyCalculator(),
  store: DbAstroStore(db: database),
  horizons: HorizonsClient(),
);
final AstronomyNotificationScheduler astronomyNotificationScheduler =
    AstronomyNotificationScheduler();

/// يُزاد عند تغيير إعدادات المواقيت كي تعيد شاشة الصلاة التحميل فورًا.
final ValueNotifier<int> prayerSettingsRevision = ValueNotifier<int>(0);
final DownloadService downloadService = DownloadService(api: api, db: database);

late final NoorAudioHandler audioHandler;

/// يُستدعى مرة واحدة قبل runApp.
Future<void> initServices() async {
  audioHandler = await initAudioHandler();
  await prayerService.loadSettings();
  await downloadService.init();
}
