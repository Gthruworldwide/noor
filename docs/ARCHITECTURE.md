# Architecture Notes

## Product scope

Noor is a native Flutter application for Android and iOS. The app is Arabic-first, RTL, accessible, and designed to keep the core Qur'an reading and downloaded recitations available offline after successful first-time downloads.

## Feature boundaries

| Feature | Core implementation | Offline behavior |
|---|---|---|
| Prayer | `adhan_dart`, geolocator | Calculated locally after coordinates are known |
| Qibla | `adhan_dart` Qibla + `flutter_compass` | Bearing works offline; live compass needs device sensor |
| Mushaf | AlQuran Cloud + SQLite cache | Text is local after first successful download |
| Reciters | MP3Quran API v3 | Reciter catalogue needs network; downloaded files play offline |
| Background audio | just_audio + audio_service | Local files can play offline; stream URLs need internet |
| Mushaf download | Dart HTTP + `WakelockPlus` | Runs only while the app is open; resumes from local DB and `.part` files after restart |
| Hadith | fawazahmed0/hadith-api editions | Only user-downloaded verified editions can be searched offline |
| AI ask | `lib/services/ai` provider abstraction: Cloudflare Worker proxy (default) or opt-in Firebase AI Logic → Gemini Developer API | Requires internet; the Worker is the rollback path, astronomy always uses the Worker tool loop, and strict validation is reapplied to every provider. Worker `GET /health`, error codes and client failure mapping are documented in `AI_ERROR_CONTRACT.md`. |
| Global search | Local indexed data | Searches only data actually stored on device |
| Astronomy | `astronomia 1.1.1` (Meeus), reviewed NASA event catalog, optional JPL Horizons | Local calculations and cached NASA events work offline; Horizons verification needs network |

## Architecture flowchart

```mermaid
flowchart TB
    User([المستخدم - Windows / Android / iOS]) --> Shell[الغلاف المتجاوب 5 تبويبات<br/>NavigationRail / NavigationBar]
    Shell <--> LinkBus{{NoorLinkBus<br/>عصب الربط المركزي}}
    Shell --- MiniPlayer[PersistentMiniPlayer<br/>المشغّل المصغّر العائم]

    subgraph Core [النواة والتخزين المحلي Offline-First]
        DB[(SQLite - db.dart)]
        Prefs[(AppPrefs - prefs.dart)]
        Backup[LocalBackupService]
        Search[SearchService & parseCompoundRecitationQuery]
    end

    LinkBus --> Home[1. الرئيسية - اليوم<br/>HomeDashboardScreen]
    LinkBus --> Quran[2. القرآن الكريم<br/>QuranScreen + التفسير والترجمة]
    LinkBus --> HadithHub[3. الحديث والأذكار<br/>HadithAthkarHubScreen]
    LinkBus --> Audio[4. الصوتيات والمشغّل<br/>AudioScreen + AudioArtworkCard]
    LinkBus --> PrayerHub[5. المواقيت والكون<br/>PrayerAstronomyHubScreen]

    Home --> Core
    Quran --> DB
    Quran --> Search
    HadithHub --> Search
    Audio <--> AudioHandler[NoorAudioHandler + DownloadService]
    PrayerHub --> AstroEngine[SkyEngine & Astronomy Engine]
    PrayerHub --> Notif[NotificationService]
```

Key file locations referenced above:

- `lib/features/shell.dart` — responsive shell and five tabs (`NavigationRail` / `NavigationBar`).
- `lib/core/navigation/noor_link_bus.dart` — central navigation/link bus.
- `lib/widgets/persistent_mini_player.dart` — floating mini player.
- `lib/core/db.dart` (`AppDatabase`) and `lib/core/prefs.dart` (`AppPrefs`) — local SQLite and preferences.
- `lib/sync/services/local_backup_service.dart` — local backup service.
- `lib/services/search_service.dart` and `lib/services/compound_recitation_parser.dart` — search and compound recitation query parsing.
- `lib/features/home/home_dashboard_screen.dart`, `lib/features/quran/quran_screen.dart`, `lib/features/hadith/hadith_athkar_hub_screen.dart`, `lib/features/audio/audio_screen.dart`, `lib/widgets/audio_artwork_card.dart`, `lib/features/prayer/prayer_astronomy_hub_screen.dart` — the five main tabs and artwork card.
- `lib/services/audio_handler.dart` (`NoorAudioHandler`) and `lib/services/download_service.dart` (`DownloadService`) — audio playback and downloads.
- `lib/features/astronomy/engine/sky_engine.dart` (`SkyEngine`) and `lib/services/notification_service.dart` (`NotificationService`) — astronomy engine and notifications.

## Suggested folders

- `lib/app`: app root, theme and navigation shell.
- `lib/core`: networking, SQLite, configuration and shared utilities.
- `lib/features/<feature>/data`: source adapters and persistence repositories.
- `lib/features/<feature>/domain`: models and business rules.
- `lib/features/<feature>/presentation`: screens and widgets.
- `lib/astronomy`: independent feature (models, domain, data, services, presentation) reached from Settings; it does not add a sixth bottom tab. `domain/sky_calculator.dart` performs offline Meeus calculations, `data/astronomy_repository.dart` combines cached snapshots with the reviewed NASA catalog, and `services/` holds location, notification planning and local scheduling. See `ASTRONOMY.md`.
- `server/cloudflare-worker`: optional server-side proxy for AI questions.
- `docs`: design decisions, source caveats, deployment and QA.

## Local storage plan

SQLite is the index and structured metadata store. Downloaded audio must remain in files, not SQLite BLOBs, to avoid large database churn. Keep metadata for each audio track: reciter ID from API, moshaf ID from API, surah number, task ID, source URL, local relative path, status, file size, checksum when available, and last verification timestamp.

Proposed tables for the next implementation stage:

- `quran_cache`: raw edition payload, source version, fetched timestamp.
- `quran_surahs` / `quran_ayahs`: searchable rows with original text and normalized search text.
- `hadith_editions`, `hadith_books`, `hadiths`: source code, source metadata, edition fields and provenance.
- `audio_downloads`: unique (moshaf_id, surah_number), status, task_id, path, size and updated_at.
- `reading_state`: last surah/ayah and font settings.
- `favorites`: typed local references to ayah/hadith/recitation.
- `settings`: non-secret user preferences.

Do not store the AI provider secret in SQLite or SharedPreferences. In the Worker path only the public endpoint and a random, non-identifying device ID may be configured/stored in the app; the ID is used solely for abuse limits. Cache and counter keys in the Worker are SHA-256 hashes, never question text. The opt-in Firebase AI Logic path stores no API key at all: Firebase identifiers come from `--dart-define` at build time and requests carry an App Check token.

## Large audio strategy

One file per surah. The current engine is sequential Dart HTTP with `WakelockPlus`; it is **not** an OS-managed background transfer and uses neither `background_downloader` nor WorkManager. Wi-Fi only is the default preference, with three retries and `Range` resume from `.part` files when the server accepts byte ranges. Show an explicit size/free-space confirmation before full-Mushaf downloads; a missing `Content-Length` is reported as "size will be determined while downloading", never as zero or a guess. On restart, reconcile the download table with valid files and `.part` files on disk. Suspending or force-closing the app can stop the queue.

Do not enqueue 114 transfers without user confirmation. Keep the queue sequential and bounded; avoid claiming background execution on Android or iOS.

## Audio playback strategy

The `audio_service` handler owns the `just_audio` player and publishes queue, media item, playback state, position and system controls. For each surah, resolve local file first; otherwise use HTTPS stream. Keep the queue sequential and respect the selected moshaf's actual `surah_list`.

## Search strategy

Keep original Arabic text unchanged. Store a second normalized string for matching. Normalization may remove tashkeel/tatweel and unify selected letter forms, but it must never modify the displayed Qur'an or Hadith text. Query on a debounce, run bounded in-memory normalized search plus local SQLite `LIKE` queries, and return 20 results at a time. FTS5 is not enabled in the current build. Only search hadith books the user has actually downloaded.
