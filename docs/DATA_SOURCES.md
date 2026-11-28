# Data sources and reliability notes

## Qur'an text

Endpoint used by the starter:

`https://api.alquran.cloud/v1/quran/quran-uthmani`

The application must verify the response status and the presence of 114 surahs before storing the data. Keep the raw payload and display the Arabic text exactly as provided. Before publishing, verify the edition, orthography, and reuse/license conditions of the selected source. The source is a data transport; it is not a replacement for editorial review of the chosen Mushaf edition.

## Reciter audio catalogue

Endpoint:

`https://mp3quran.net/api/v3/reciters?language=ar`

The API response includes a reciter list and each reciter's `moshaf` list. A moshaf row may include `id`, `name`, `server`, `surah_total`, `moshaf_type` and `surah_list`. Use the returned server and only the available surah numbers. Do not hard-code reciter IDs or assume all reciters have every surah. API schemas can evolve, so validate every field and keep a user-visible retry state.

A typical audio URL currently follows the pattern:

`{server}/{surahNumber padded to 3 digits}.mp3`

Do not construct it for a surah not listed in `surah_list`. Test HTTPS, redirects, byte-range support and Content-Length per server before relying on resumable downloads or size estimates.

## Prayer calculation

The app uses the offline `adhan_dart` package and its Egyptian preset `CalculationMethodParameters.egyptian()`, described by the package as Egyptian General Authority of Survey, with Fajr 19.5° and Isha 17.5°. The user can select the Asr madhab (Shafi/Hanafi) and per-prayer minute offsets in Settings; both affect displayed times and notification schedules. The package returns UTC DateTimes, so the app converts them to the device's local zone before display. Results can differ by minutes from local mosque timetables due to local adjustments and rounding. Compare against authoritative local schedules before release.

## Hadith data

Index endpoint:

`https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions.json`

The repository documents `.json` and `.min.json` versions and exposes edition metadata. This does **not** guarantee that each Arabic edition contains a complete isnad, source references, or grading for every narration. Some metadata rows list an unknown author and blank source. The app must inspect each edition's actual data and its `info.json` before showing fields. A blank grade remains blank; do not infer authenticity from a book label or an AI summary.

For a release that markets the app as a trusted hadith reference, add an independently reviewed source/edition policy, record the exact edition and numbering, and have qualified reviewers validate sample records. Do not imply that an aggregator API is itself scholarly verification.

## Astronomy data

- Calculations: the pinned `astronomia 1.1.1` package implements Meeus algorithms locally. No astronomical event is invented; missing rise/set times mean "does not occur on this date", not zero or an estimate. Longitude is passed west-positive as required by the package and azimuth is converted to compass bearing.
- Events: a reviewed snapshot of NASA SkyCal pages is bundled as an HTTPS-sourced catalog. Each event records its source kind, source name, URL and time precision (`exactLocal`, `sourceNight`, `sourceDateOnly`). A date-only or night-only event never receives an invented hour.
- Year browser: Moon phases, seasons, naked-eye planetary phenomena and Sun/Moon rise/set come from the local `astronomia 1.1.1` facade in `lib/features/astronomy/engine/`; eclipses and meteor showers come only from the fixed NASA/IMO catalog snapshot reviewed on 2026-11-27. Each month is cached under a key containing latitude and longitude, and years outside 1900–2100 are rejected rather than guessed.
- Reminders: «ذكّرني» schedules a local notification with an id in 2060–2099; bulk astronomy sync uses 2000–2059. Neither path calls `cancelAll`, so Adhan (1..n) and discovery (3000–3099) ids are untouched.
- Optional verification: NASA/JPL Horizons is queried over HTTPS only when configured; a failed or malformed response returns `null` instead of a made-up position.
- Education: sources are attached per claim (Wikipedia for Egyptian astronomy topics, NIGMS for circadian rhythms, WHO for UV, NOAA for tides). Verified science, historical interpretation and unverified claims are separate enum values; unverified claims are prefixed with «ادعاء غير موثّق:».

## Astronomy Engine (Worker-only calculation library)

- Package: `astronomy-engine@2.1.19`, pinned in `server/cloudflare-worker/package.json`; npm registry entry checked 2026-11-28, license **MIT** (`https://registry.npmjs.org/astronomy-engine/latest`). Author: Donald Cross; source: `https://github.com/cosinekitty/astronomy#readme`.
- MIT notice is copied verbatim to `assets/astronomy/ASTRONOMY_ENGINE_LICENSE.md` (fetched from `https://raw.githubusercontent.com/cosinekitty/astronomy/master/LICENSE` on 2026-11-28) and shown in the Settings-only «مصادر الفلك وتراخيصه» screen beside the IAU BSD-3-Clause notice from `assets/astronomy/NOTICE.md`. The package is never bundled into Flutter; the mobile app still uses the local Dart engine for offline screens.
- It supplies the reference tool results in the Worker (positions, angular separation, elongation, pair longitude and aspect searches, phases, seasons, rise/set/transit, eclipses, greatest elongation, illumination/magnitude and IAU constellation lookup). Raw results, not model memory, are returned to the app.
- A dev-only generator `server/cloudflare-worker/scripts/generate-fixtures.ts` produced the checked-in `test/fixtures/astronomy_engine_1900_2100.json` snapshot on 2026-11-28. It records the library version, MIT license, generator path, generation time and explicit tolerances (1 arcminute for ecliptic positions, 120 s for event instants). Dart tests read the snapshot from disk; neither the npm package nor the network is used at test runtime. Fixture generation found and fixed a Worker double-ecliptic-rotation bug and an engine year-boundary Moon-phase bug; tolerances were not relaxed.
- The app validates the Worker response before display: only 15 whitelisted tools, unique call IDs, at most 8 rows and HTTPS source links are accepted. Numbers and ISO dates in the Arabic explanation must match numeric leaves or dates in `raw`; otherwise the sentence is removed with a visible warning. The fixed disclaimer `معلومات فلكية تعليمية، وليست تنبؤًا` is rendered by Flutter, never read from the Worker.

## AI question endpoint

The mobile app calls a Cloudflare Worker under our control. The Worker sends a bounded prompt to the chosen model using a server-side secret. The AI response is informational only. It must not create hadith/ayah text or references; all quoted religious texts must be fetched from the source data by the application after verifying exact references. The Worker must not log question text.
