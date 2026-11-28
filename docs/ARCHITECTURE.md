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
| Background download | background_downloader | Native OS scheduler; constrained by OS and source server |
| Hadith | fawazahmed0/hadith-api editions | Only user-downloaded verified editions can be searched offline |
| AI ask | Cloudflare Worker proxy → Gemini → Workers AI → optional Anthropic | Requires internet and a configured backend; strict validation is reapplied to every provider |
| Global search | Local indexed data | Searches only data actually stored on device |
| Astronomy | `astronomia 1.1.1` (Meeus), reviewed NASA event catalog, optional JPL Horizons | Local calculations and cached NASA events work offline; Horizons verification needs network |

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

Do not store the AI provider secret in SQLite or SharedPreferences. Only the public Worker endpoint and a random, non-identifying device ID may be configured/stored in the app; the ID is used solely for abuse limits. Cache and counter keys in the Worker are SHA-256 hashes, never question text.

## Large audio strategy

One file per surah, with a persistent OS-managed background transfer task. Use Wi-Fi only by default, three retries, resumable transfer only if server supports byte ranges, and an explicit size/free-space confirmation before full-Mushaf downloads. A missing Content-Length means unknown size, not zero. Use actual files on disk as the source of truth after app restarts; reconcile with downloader task state.

Do not enqueue 114 transfers without user confirmation. Prefer controlled concurrency (2-3 tasks at a time) only after the app's task restoration logic is implemented and tested. On Android, account for WorkManager scheduling limits and UIDT requirements. On iOS, account for URLSession system timeout and force-quit behavior.

## Audio playback strategy

The `audio_service` handler owns the `just_audio` player and publishes queue, media item, playback state, position and system controls. For each surah, resolve local file first; otherwise use HTTPS stream. Keep the queue sequential and respect the selected moshaf's actual `surah_list`.

## Search strategy

Keep original Arabic text unchanged. Store a second normalized string for matching. Normalization may remove tashkeel/tatweel and unify selected letter forms, but it must never modify the displayed Qur'an or Hadith text. Query on a debounce, run local SQLite FTS or indexed search, and return 20 results at a time. Only search hadith books the user has actually downloaded.
