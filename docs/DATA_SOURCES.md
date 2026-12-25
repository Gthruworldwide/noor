# Data sources and reliability notes

## Qur'an text

Endpoint used by the starter:

`https://api.alquran.cloud/v1/quran/quran-uthmani`

The application must verify the response status and the presence of 114 surahs before storing the data. Keep the raw payload and display the Arabic text exactly as provided. Before publishing, verify the edition, orthography, and reuse/license conditions of the selected source. The source is a data transport; it is not a replacement for editorial review of the chosen Mushaf edition.

## Qur'an translation and tafsir — QuranEnc.com

Source site: `https://quranenc.com` (API base `https://quranenc.com/api/v1`). QuranEnc publishes reviewed translations of the meanings of the Qur'an with versioned metadata:

- Developer/API page and full-translation downloads in XML, CSV and Excel: https://quranenc.com/en/home#devs_api
- Translation list: `https://quranenc.com/api/v1/translations/list` — each item contains `key`, `title`, `direction`, `version`, `last_update`, `description`, `language_iso_code` and `audio_path`.
- One surah: `https://quranenc.com/api/v1/translation/sura/{key}/{sura}` — `result[]` contains `id`, `sura`, `aya`, `arabic_text`, `translation` and `footnotes`.
- One ayah: `https://quranenc.com/api/v1/translation/aya/{key}/{sura}/{aya}`.
- Version updates: `https://quranenc.com/api/v1/translations/updates?key={key}` (and compare `version` against the stored value before replacing any local copy).
- Verse audio: `https://d.quranenc.com/data/audio/{key}/{sss}{aaa}.mp3` when the translation metadata provides `audio_path` (the bundled `english_saheeh` v1.1.2 has `audio_path: null`, so no audio URL is constructed).
- No Arabic (`ar`) translation key is currently returned by the list endpoint; the bundled English translation is `english_saheeh`.

Build-time asset: `assets/data/quran/quranenc_english_saheeh.json` is generated locally by `scripts/fetch_quranenc.py` and is ignored by Git. It must not be committed to the public repository. Release workflows fetch the latest version into the temporary build workspace and bundle it into the application package for offline use. The script validates the translation key, title, version, source URL, 114 surahs, sequential 6236 ayahs and non-empty translation strings before atomically writing the file. Preserve metadata and source text verbatim.

The QuranEnc team's written permission received 2026-12-25 permits offline bundling under its conditions: full unchanged text, clear source attribution, content free to users, latest version before each release, and reporting discovered errors to the source team. See `docs/CONTENT_SOURCES_AND_PERMISSIONS.md` for the binding project checklist.

Storage and display rules:

- SQLite schema version 3 adds `quran_translations` (translation_key PRIMARY KEY, title, version, description, translator_name, language_code, direction, last_update, audio_path, fetched_at, ayah_count, source_name, source_url) and `quran_translation_ayahs` (translation_key, surah_number, number_in_surah, text, search_text, footnotes, arabic_text). `text` stores the source translation verbatim; `search_text` is a separate normalized copy used only for search. `AppDatabase.saveQuranEncTranslation` replaces the rows for a key atomically and records `quranenc_version_{key}` in `kv`; when a newer `version` arrives from the source, loading the updated asset persists the new version and replaces the old rows. Existing databases upgrade from v2 via `CREATE TABLE IF NOT EXISTS`.
- Required display beside the translation (QuranEnc.com usage policy, `THIRD_PARTY_NOTICES.md`): `QuranEnc.com`, the translation `title`, `version` (e.g. `1.1.2`), and `translator_name`/publisher. The tafsir sheet shows the existing «التفسير الميسر» attribution unchanged and adds a separate `QuranEncTranslationCard` with source, title, translator/publisher, version, translation key, verbatim translation and footnotes.
- Do not attribute the existing alquran.cloud English asset (`assets/quran/quran-en-sahih.json`, `en.sahih`) to QuranEnc; they are separate sources with separate attributions.

## Reciter audio catalogue

Endpoint:

`https://mp3quran.net/api/v3/reciters?language=ar`

The API response includes a reciter list and each reciter's `moshaf` list. A moshaf row may include `id`, `name`, `server`, `surah_total`, `moshaf_type` and `surah_list`. Use the returned server and only the available surah numbers. Do not hard-code reciter IDs or assume all reciters have every surah. API schemas can evolve, so validate every field and keep a user-visible retry state.

A typical audio URL currently follows the pattern:

`{server}/{surahNumber padded to 3 digits}.mp3`

Do not construct it for a surah not listed in `surah_list`. Test HTTPS, redirects, byte-range support and Content-Length per server before relying on resumable downloads or size estimates.

Quality check on 2026-11-28: sample `001.mp3` and `114.mp3` returned by this API over `https://cdn.mp3quran.net/...` are `audio/mpeg`, MPEG-1 Layer III at **128 kbps**, with `Content-Length`. That is the highest bitrate the reciter API itself exposes; the app therefore uses the returned `server` verbatim and never rewrites a URL to a guessed `192` path. A separate `cdn.islamic.network` `192` path returned 403 and is not part of this reciter catalogue, so it is not used. Downloaded files are accepted only when they exist, are non-empty, carry an MP3/ID3 header and match `Content-Length` when the server provides it. A `404` page saved with an `.mp3` name is rejected rather than played.

## Prayer calculation

The app uses the offline `adhan_dart` package and its Egyptian preset `CalculationMethodParameters.egyptian()`, described by the package as Egyptian General Authority of Survey, with Fajr 19.5° and Isha 17.5°. The user can select the Asr madhab (Shafi/Hanafi) and per-prayer minute offsets in Settings; both affect displayed times and notification schedules. The package returns UTC DateTimes, so the app converts them to the device's local zone before display. Results can differ by minutes from local mosque timetables due to local adjustments and rounding. Compare against authoritative local schedules before release.

## Hadith data

Retired source (no longer used by the app): `https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions.json`. The temporary CDN download path was removed when the local HadeethEnc archive was enabled; only the historical notes below remain for context.

The repository documents `.json` and `.min.json` versions and exposes edition metadata. This does **not** guarantee that each Arabic edition contains a complete isnad, source references, or grading for every narration. Some metadata rows list an unknown author and blank source. The app must inspect each edition's actual data and its `info.json` before showing fields. A blank grade remains blank; do not infer authenticity from a book label or an AI summary.

For a release that markets the app as a trusted hadith reference, add an independently reviewed source/edition policy, record the exact edition and numbering, and have qualified reviewers validate sample records. Do not imply that an aggregator API is itself scholarly verification.

### HadeethEnc.com (official SQLite build-time import; offline package only)

- Source site and official downloads: https://hadeethenc.com/en/home#downloads. The page offers SQLite, CSV, Excel, and PDF formats for Arabic and English.
- Official SQLite links discovered from the download page:
  - Arabic: `https://hadeethenc.com/ar/browse/download/ar/sqlite`
  - English: `https://hadeethenc.com/ar/browse/download/en/sqlite`
- The source team's written permission received 2026-12-25 explicitly allows full, unchanged HadeethEnc content in Noor, including offline use, provided the source is clearly credited, the content remains free to users, the latest data is fetched before every release, and discovered errors are reported to the source team.
- Canonical build workflow:
  1. `scripts/fetch_hadeethenc_sqlite.py` downloads both official SQLite files into ignored `build/hadeethenc/` paths.
  2. The downloader validates the SQLite signature, integrity check, required tables and columns, and logs SHA-256 plus record/category/mapping counts.
  3. `scripts/import_hadeethenc.py` imports the full databases, preserving every hadith, category mapping, and unclassified record, then creates the local JSON assets and updates the build-local manifest.
  4. A changed Arabic or English hadith count fails by default. After checking the official snapshot, a maintainer must explicitly pass `--allow-count-change` to accept the new total.
- Complete generated files `assets/data/hadith/ar/hadeethenc.json` and `assets/data/hadith/en/hadeethenc.json` are ignored local build inputs. They must not be committed or force-added to the public repository. Release workflows fetch them and package them inside the app.
- API base: `https://hadeethenc.com/api/v1`. The category-based API remains useful for lookups and diagnostics, but it is not the canonical full-archive import path because listing by root categories does not guarantee inclusion of records with no category mapping.
- Preserve source text, grade, attribution, explanation, reference and category IDs as returned. Missing fields remain missing; do not infer a grade, narrator, chain or reference. Search normalization is separate from displayed text.
- The current app decoder displays only a subset of the imported source fields. Extra retained fields are not user-visible until the data model and UI explicitly support them.
- The manifest identifies the collection with `id: hadeethenc` and `source: HadeethEnc.com`; individual hadith records retain `sourceId` where applicable. Source hashes and snapshot date are provenance metadata, not a replacement for visible attribution.
- No complete HadeethEnc data files are stored in the public repository. See `docs/CONTENT_SOURCES_AND_PERMISSIONS.md` for the complete conditions and release checklist.

### IslamHouse.com

- `https://islamhouse.com` — «الموقع الإسلامي بلغات العالم» (All Languages), a multi-language publishing portal for books, articles, audio and video. It is listed in the in-app **المصادر والتراخيص** screen as a reference/publishing source. No text from IslamHouse is fetched or imported automatically in this release; any future import must inspect the specific item's edition and reuse terms first and follow the same verbatim, no-inference rules above.
- Developer portal for APIs and downloadable data: https://dev.islamiccontent.org
- Official GitHub repository (docs, examples, OpenAPI; MIT for code/technical docs, Islamic content under the usage policy): https://github.com/IslamHouse-API/multilingual-quran-hadith-islamic-content-database-api-hub
- API v3 (documented for future use only; not called by this app): `https://api3.islamhouse.com/v3/paV29H2gm56kvLPy/main/books/{lang}/{lang}/{page}/{perPage}/json`, `/main/sitecontent/{lang}/{lang}/json`, `/main/get-object-category-tree/{lang}/json`, and `/main/get-category-items/{id}/showall/{lang}/{lang}/{page}/{perPage}/json`. Some responses return HTTP 200 with `{"error":"Error: There is no Data"}`; treat that as empty/error, not as content.
- إلزام النسبة عند أي إعادة نشر: المؤلف/المترجم ثم **IslamHouse.com**، مع حفظ بيانات النسخة وعدم تعديل النص.

### سياسة الاستخدام المشتركة للمصادر الثلاثة

النص الكامل للشروط ملخّصًا في `THIRD_PARTY_NOTICES.md` ومصدره `islamhouse-hub` (`README_AR.md`, `README.md`, `docs/ATTRIBUTION.md`): يُسمح بالتنزيل والنشر والطباعة والتخزين المحلي والاستخدام التجاري وغير التجاري والبحث والفهرسة وRAG مع تغيير التنسيق فقط؛ لا يُعدّل النص المنسوب ولا يُضاف إليه ولا يُحذف منه؛ تُذكر المنصة والمؤلف/المترجم/الناشر؛ تُحفظ بيانات النسخة خاصة `version` في QuranEnc وتُحدَّث عند صدور جديد؛ تُرسل الملاحظات العلمية/اللغوية إلى `admin@islamhouse.com (general IslamHouse contact; QuranEnc/HadeethEnc content errors go to the address in the original permission email)`؛ لا تُعرض إعلانات أو مواد غير لائقة بجوار القرآن أو الحديث؛ الشارة تعني مصدر النص فقط وليست اعتمادًا للتطبيق؛ الملخصات/نواتج الذكاء الاصطناعي أعمال مستقلة ولا تُنسب كأنها النص الأصلي. قواعد إضافية خاصة بـ QuranEnc: ذكر `QuranEnc.com` ورقم الإصدار وبيانات النسخة، وعدم تعديل نص الترجمة أو الحواشي. راجع `scripts/fetch_quranenc.py` و`docs/DATA_SOURCES.md` أعلاه عند تحديث النسخة.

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

## Live sky observations (`حقائق السماء الحية`)

Every upstream request goes through `server/cloudflare-worker/`; the app never holds an API key. The Worker validates the destination against a fixed HTTPS host/path allowlist, caps the response body, sets an application-specific `User-Agent`, applies a timeout, and returns only a sanitised envelope:

```json
{
  "source": "NOAA SWPC",
  "source_url": "https://services.swpc.noaa.gov/json/planetary_k_index_1m.json",
  "fetched_at": "2026-11-28T13:28:22.185Z",
  "data_as_of": "last time_tag in payload",
  "license_or_credit": "NOAA/NWS public domain",
  "payload": {}
}
```

`data_as_of` describes the upstream value's own time; `fetched_at` describes our request. Cache TTLs are APOD **daily**, space weather **hourly**, ISS **minute**, close approaches and telescope-image searches **daily**, and star catalogue rows **weekly**. The app keeps the last good snapshot per source in SQLite and shows age in Arabic (for example `منذ 3 ساعات`) when offline; it never invents a fresh value. A failed refresh keeps the previous snapshot and marks it stale.

Raw responses from the verification pass are in `server/cloudflare-worker/test/fixtures/live_sky/` with SHA-256, byte count, HTTP status, relevant response headers and the exact request URL in `manifest.json`. No `api_key` value is stored in a fixture, a test, Dart code or Git. Fixture capture used `noor-live-sky-fixture-capture/1.0 (+https://github.com/Gthruworldwide/maadelat)` as its `User-Agent`.

| Source | Verified endpoint and observed shape | Credit / terms observed | Rate / freshness observed | Status |
|---|---|---|---|---|
| NASA APOD | `https://api.nasa.gov/planetary/apod?date=YYYY-MM-DD&api_key=<Worker Secret>`; JSON with `title`, `explanation`, `url`, `media_type`, optional `copyright`. An earlier live check on 2026-11-28 returned 200. | Credit NASA and the `copyright` holder when present; do not re-host the image or attribute AI output to NASA (`https://www.nasa.gov/nasa-brand-center/images-and-media/`). | Registered key 1,000/hour shared across `api.nasa.gov`; `DEMO_KEY` 30/hour and 50/day per IP; `X-RateLimit-Limit`/`X-RateLimit-Remaining`. On 2026-11-28 the shared demo quota returned 429 with `X-RateLimit-Limit: 10`, `X-RateLimit-Remaining: 0`, `Retry-After: 37819`. | **Fixture pending**: do not enable this tool until a real 200 response is captured with the key stripped from the recorded URL. |
| NASA NeoWs | `https://api.nasa.gov/neo/rest/v1/feed?start_date=...&end_date=...&api_key=<Worker Secret>`; earlier live check returned 200 with `element_count: 51`. | NASA/JPL NeoWs data; credit NASA. Same NASA media/rate rules apply. | Same `api.nasa.gov` limits as APOD; the 2026-11-28 demo quota check also returned 429. | **Fixture pending** for the same reason. |
| NASA DONKI | `https://api.nasa.gov/DONKI/notifications?startDate=...&endDate=...&type=all&api_key=<Worker Secret>` returned 200 in a live check; `FLR` alone returned 404 and `type=FLR` was throttled. Record the variant actually used, not a guessed one. | NASA DONKI; credit NASA. | `api.nasa.gov` key limits; during verification `type=all` succeeded while `FLR` returned 429 with limit 10/remaining 0. | **Fixture pending**; select `type=all` only after a clean 200 fixture is saved. |
| NASA/JPL CAD | `https://ssd-api.jpl.nasa.gov/cad.api?date-min=2026-11-28&date-max=2026-12-05&dist-max=0.05&body=Earth&sort=dist&fullname=true` → `object(signature,count,fields,data)`; `fields` names the columns in each `data` row. Fixture: `jpl_cad_7day.json`. | NASA/JPL SSD/CNEOS. Fair Use Policy: limit requests to what is needed, cache reuse, **one request at a time**, valid app-specific `User-Agent`, and back off on errors/rate limits (`https://ssd-api.jpl.nasa.gov/doc/`). | No numeric rate header observed; sequential Worker fetches plus daily cache enforce the policy. | Verified 200, 996 bytes, 2026-11-28. |
| NASA/JPL SBDB | `https://ssd-api.jpl.nasa.gov/sbdb.api?sstr=433&full-prec=false` → `object(orbit,object,signature)`. Fixture: `jpl_sbdb_433.json`. | NASA/JPL SSD; same Fair Use Policy above. | Same sequential/backoff rule; weekly cache. | Verified 200, 1,970 bytes, 2026-11-28. |
| NASA Image Library | `https://images-api.nasa.gov/search?q=webb%20telescope&media_type=image&page_size=5` and the Hubble equivalent → `collection.items[]` with `data[0]` (`nasa_id`, `title`, `description`, `center`, optional `secondary_creator`/`photographer`) and `links[]` (`href`, `render`, `rel`, `width`, `height`). Fixtures: `nasa_images_webb.json`, `nasa_images_hubble.json`. | The API has no dedicated rights field. NASA content is generally not copyrighted in the US and should be acknowledged as source; third-party copyright-marked images require the named holder's permission (`https://www.nasa.gov/nasa-brand-center/images-and-media/`). Show only a small source-linked preview; no re-hosting. Credit comes from `secondary_creator`/`photographer`/`center` or the `Credits:` line in `description`; skip an image when no credit can be identified. | `Cache-Control: public, max-age=300, s-maxage=600` observed. Daily search cache. | Verified 200 for both queries, 2026-11-28. |
| MAST CAOM | `https://mast.stsci.edu/api/v0/invoke?request=<JSON>` with `Mast.Caom.Filtered`, `format:json`, `pagesize`, `page`, `columns` and `obs_collection`/`t_max` filters → `object(status,msg,data,fields,paging)`. Fixtures: `mast_jwst.json`, `mast_hst.json`. | Most MAST data are public domain and CC0, with mission/STScI acknowledgement expected; JWST and HST acknowledgement wording at `https://archive.stsci.edu/publishing/mission-acknowledgements`. Terms: `https://archive.stsci.edu/publishing/data-use`. Show the observing program PI and mission label from the row. | `Cache-Control: private, max-age=0`; API docs describe ~500,000-row response limit and long polling with exact parameters including `cachebreaker`. The Worker requests at most 5 rows and caches daily. | Verified 200 for JWST and HST windows MJD 60300–60400, 2026-11-28. |
| NOAA SWPC Kp | `https://services.swpc.noaa.gov/json/planetary_k_index_1m.json` → array of `{time_tag,kp_index,estimated_kp,kp}`. Fixture: `noaa_kp.json` (358 rows). | NOAA/NWS public domain (`https://www.weather.gov/disclaimer`); credit NOAA SWPC. `estimated_kp` is explicitly an estimate, not a forecast. | `Cache-Control: max-age=60`; Worker hourly cache. | Verified 200, 27,925 bytes, 2026-11-28. |
| NOAA SWPC alerts | `https://services.swpc.noaa.gov/products/alerts.json` → array of `{product_id,issue_datetime,message}`. Fixture: `noaa_alerts.json` (60 rows). | NOAA/NWS public domain; show the message verbatim in English and optionally mark an Arabic rendering `ترجمة آلية`. | `Cache-Control: max-age=60`; Worker hourly cache. | Verified 200, 37,629 bytes, 2026-11-28. |
| CDS SIMBAD TAP | `https://simbad.idia.ac.za/simbad/sim-tap/sync?request=doQuery&lang=ADQL&format=json&query=<ADQL>` → `object(metadata,data)`; metadata names map to array columns. Bright stars queried with `flux V < 2` joined on `oidref`; `ORDER BY flux_v` (the alias is required by this TAP endpoint). Fixtures: `simbad_bright_stars.json`, `simbad_star_info_sirius.json`. | CDS/SIMBAD must be credited; terms at `https://cds.unistra.fr/legals/` cover CDS sites and mirrors. No personal/astrological interpretation. | No numeric rate limit documented on the checked developer page; weekly cache. `simbad.cds.unistra.fr` and `simbad.u-strasbg.fr` paths returned 404 during verification, so the working mirror is recorded. | Verified 200 on the mirror, 2026-11-28. |
| ISS position | `https://api.wheretheiss.at/v1/satellites/25544` → object with `latitude`, `longitude`, `altitude`, `velocity`, `visibility`, `timestamp` (Unix seconds) and `units: "kilometers"`. Fixture: `iss_position.json`. | Bill Shupp / Where The ISS At; no explicit licence was found on `https://wheretheiss.at/w/developer`, so credit the service and do not claim a licence. Position is a live catalogued prediction, not a visual sighting. | No authentication; roughly 1 request/second; `X-Rate-Limit-Limit: 350`, `X-Rate-Limit-Remaining: 349` observed. Worker caches for one minute. | Verified 200, 313 bytes, 2026-11-28. |
| IAU constellations | Local `assets/astronomy/iau_constellation_bounds.json` and names from `SkyEngine.iauCatalog()` / `SkyEngine.iauConstellation()`; no network needed. | IAU 88-convention names and d3-celestial boundary data, BSD-3-Clause notice in `assets/astronomy/NOTICE.md`. | Deterministic local lookup; no rate limit. | Verified with 88-constellation tests; never zodiacal signs. |

No astronomy item is displayed without `source`, `source_url`, `fetched_at`, `data_as_of`, `license_or_credit` and the fixed Arabic label `بيانات مرصودة من [المصدر]`. English source text is shown verbatim; an Arabic `ترجمة آلية` is optional and labelled as machine translation. The AI may explain only records present in a fetched payload and may not introduce new numbers or events; every displayed number comes from `payload`/`raw`, never from model prose.

## Brand assets and fonts

The app identity (logo, launcher icons and splash art) is bundled locally under `assets/brand/`; nothing is fetched at runtime. Launcher icons are generated with `dart run flutter_launcher_icons` and the native splash with `dart run flutter_native_splash:create`, both configured in `pubspec.yaml`. The status-bar notification icon is the locally bundled `ic_stat_noor` drawable.

UI text uses **Tajawal** and Quran text uses **AmiriQuran**, both from Google Fonts under the SIL Open Font License 1.1. The bundled notice is `assets/fonts/FONTS_LICENSE.md`; verify the upstream `OFL.txt` in `ofl/tajawal` and `ofl/amiriquran` before publishing. The in-app **المصادر والتراخيص** screen shows the fonts, their licence text and the astronomy attributions. Quran glyphs are rendered as received from the API source; the font never rewrites or normalises the text.

## AI question endpoint

The mobile app calls a Cloudflare Worker under our control. It sends only the normalized question text and a random 32-hex `X-Device-ID` header (abuse limits only, no identity or location). The Worker tries Gemini REST (`gemini-3.5-flash-lite`, free tier) first, then Workers AI (`@cf/zai-org/glm-4.7-flash`) through the `AI` binding, then optional Anthropic (`claude-haiku-5-5`) only when its secret exists. Quota/timeout/invalid-output responses move to the next provider with the same prompt and the same strict validation; if all fail the app shows exactly `ميزة الذكاء الاصطناعي غير متاحة الآن، حاول لاحقًا`. Answers are informational only. The model must not create hadith/ayah text or grades; candidate references are validated locally against the app's data before any source text is displayed. Repeated normalized questions are cached for 24 hours under SHA-256 hashes; per-device and global daily caps plus the per-IP `RATE_LIMITER` binding apply. The Worker neither logs question text nor forwards provider bodies. The app displays `أسئلتك في ميزة الذكاء الاصطناعي تُرسل إلى مزوّد خارجي (Google أو Cloudflare) لمعالجتها` in Settings and About. Astronomy numbers always come from deterministic Worker/tool code, never from model prose.
