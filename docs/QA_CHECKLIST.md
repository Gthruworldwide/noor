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
- [ ] iOS: test background transfer, return from suspension, and force-quit behavior on real hardware.
- [ ] Android: test WorkManager execution, notification permission, battery restrictions, and Android 14+ UIDT requirements.

## Hadith and AI
- [ ] Inspect the exact edition JSON and metadata for each supported book.
- [ ] A missing chain, grade, narrator or source is displayed as missing, never fabricated.
- [ ] Check numbering and text against the named edition.
- [ ] AI backend rejects empty and overlong questions, invalid origins and non-POST requests.
- [ ] No provider key is present in the APK, IPA, git history, app logs or crash reports.
- [ ] AI response shows the general-information disclaimer.
- [ ] AI cannot generate canonical Qur'an/Hadith text; verified local source is used for quotations.
- [ ] Worker rate limiting and budget alerts are active before any public release.
