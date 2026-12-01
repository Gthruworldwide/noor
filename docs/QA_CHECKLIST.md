# QA checklist before any release

## Build and static analysis
- [ ] `flutter pub get` succeeds on a clean machine.
- [ ] `dart format .` makes no further changes.
- [ ] `flutter analyze` has no errors; warnings are reviewed and justified.
- [ ] `flutter test` passes.
- [ ] `flutter build apk --release` succeeds.
- [ ] iOS build is tested on macOS/Xcode; do not claim iOS verified without it.

## RTL, accessibility and UI
- [ ] All application screens are RTL, including text fields, dialogs and list rows.
- [ ] Touch targets are at least 48dp; controls have labels/tooltips.
- [ ] App supports Android font scaling and dynamic text without overflow.
- [ ] Loading, empty, offline, permission-denied and retry states are implemented in Arabic.
- [ ] Dark mode has readable contrast.

## Prayer and Qibla
- [ ] Compare Egyptian calculation with at least one official local timetable for 7 consecutive days.
- [ ] Verify coordinates and timezone are local and correct.
- [ ] Verify after Isha, next prayer resolves to the next day's Fajr.
- [ ] Verify Asr setting (Shafi/Hanafi), manual offsets and daylight-saving changes.
- [ ] Test permission denied, permanently denied, location services disabled, and manual fallback.
- [ ] Test compass sensor absent and noisy sensor; show computed bearing without fake live heading.

## Qur'an and search
- [ ] Validate exactly 114 surahs and expected ayah counts before accepting a source response.
- [ ] Check selected sample verses against a trusted Mushaf edition.
- [ ] Download once, kill app, turn on airplane mode, relaunch and read/search.
- [ ] Search test cases: الصلاة / الصلاه / الصَّلَاةِ / إياك / اياك / الهدى / الهدي.
- [ ] Search index changes never alter the visible source text.
- [ ] Last-read position survives restart.

## Audio and downloads
- [ ] Verify reciter identity and moshaf name against API response.
- [ ] Verify 001.mp3 and 114.mp3 exist in `surah_list` before showing them.
- [ ] Stream, pause, seek, skip, background playback, screen lock and headset controls work.
- [ ] Download one file on Wi-Fi; test local playback in airplane mode.
- [ ] Test unknown Content-Length, server without Range support, 404, slow connection, network loss, retry and pause/resume.
- [ ] Test storage almost full and user denies Wi-Fi-only behavior change.
- [ ] Test app restart while tasks are queued and while a task is running.
- [ ] iOS: confirm the app stays open during download; test return from suspension, force-quit, and `.part` resume on real hardware.
- [ ] Android: confirm the app stays open with `WakelockPlus`; test notification permission, battery restrictions, and resume from local DB/files. Do not expect WorkManager or UIDT background execution.

## Hadith and AI
- [ ] Inspect the exact edition JSON and metadata for each supported book.
- [ ] A missing chain, grade, narrator or source is displayed as missing, never fabricated.
- [ ] Check numbering and text against the named edition.
- [ ] AI backend rejects empty and overlong questions, invalid origins and non-POST requests.
- [ ] No provider key is present in the APK, IPA, git history, app logs or crash reports.
- [ ] AI response shows the general-information disclaimer.
- [ ] AI cannot generate canonical Qur'an/Hadith text; verified local source is used for quotations.
- [ ] Provider fallback works on 429/timeout/invalid JSON; all providers failing shows exactly `ميزة الذكاء الاصطناعي غير متاحة الآن، حاول لاحقًا`.
- [ ] Settings and About show exactly `أسئلتك في ميزة الذكاء الاصطناعي تُرسل إلى مزوّد خارجي (Google أو Cloudflare) لمعالجتها`; no location is sent.
- [ ] A `NOOR_AI_PROVIDER=firebase` build initializes Firebase lazily, obtains an App Check token, and returns the same fixed refusal for source-claim output; the Worker build still works as the rollback.
- [ ] Firebase identifiers appear only in build-time `--dart-define` values; no `google-services.json`, `GoogleService-Info.plist`, API key or project ID is committed.
- [ ] Astronomy asks still reach the Worker even when the text provider is Firebase.
- [ ] A generic `503` with no known `code` is shown as a server-availability failure, never as “set the Worker URL”; only an empty saved/build endpoint triggers `MissingEndpointFailure`.
- [ ] A non-HTTPS or malformed endpoint is rejected before any request is sent.
- [ ] Settings → “Test server connection” calls `GET /health`: `200 ready` succeeds, `503 AI_NOT_CONFIGURED` reports a missing Worker provider, and an older Worker returning `405` is reported as an outdated/unsupported route.
- [ ] A failing Cloudflare Rate Limiting binding or abuse-counter store shows the rate-limit-service failure, not the all-providers failure.
- [ ] Worker cache (24 h), per-device/global daily caps, per-IP rate limiting and budget alerts are active before any public release.

## Astronomy (education-only guardrails)
- [ ] Five bottom tabs remain unchanged; astronomy is opened from Settings.
- [ ] Dashboard times are displayed in the device's local zone with source and calculation timestamp.
- [ ] When no saved location exists, the Cairo fallback is explicitly labeled; no location permission is requested by this feature.
- [ ] A date-only or night-only NASA event is never shown with an invented hour.
- [ ] Birth-sky result contains positions, moon phase, sourced events and disclaimer only; no personality/health/luck/future interpretation appears.
- [ ] Education cards keep verified science, historical interpretation and unverified claims visibly separated.
- [ ] Egyptian heritage catalog loads offline, shows HTTPS sources and the exact three labels; Gregorian↔Coptic values come from the engine, not typed text; no yearly Sirius prediction is claimed.
- [ ] Notification categories default to off; preview shows event name, local time/precision, visibility conditions, geographic visibility and source.
- [ ] Astronomy notification scheduling does not cancel prayer adhan alerts.
- [ ] On-device test: notification delivery, timezone/DST change, compass-free sky map interaction and cached-event refresh. Not yet performed.
