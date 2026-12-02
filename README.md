# Noor — Islamic Companion App

Offline-first Flutter app for prayer times, Quran, hadith, athkar, and astronomy.

## Core Features

- **Prayer Times & Adhan**: Local calculation via `adhan_dart`, Egyptian method, school selection (Shafi/Hanafi), adhan notifications with 3 modes, muezzin selection, Cairo fallback when GPS fails
- **Quran Reading**: Offline `uthmani` text from `api.alquran.cloud`, 114 surahs stored in SQLite, search, adjustable font size, last position, favorites
- **Audio Player**: Compact reciter/riwayah selector, queue, seek bar, `x1.00` speed, repeat controls, background playback, lock screen controls
- **Interactive Athkar**: 7 categories (Morning/Evening/After Prayer/Sleep/Waking/Duas/Ruqyah) with tap-to-decrement counters, `HapticFeedback`, reset button, daily reset from bundled offline JSON (`Hisn al-Muslim`), `SOURCE.md`
- **Hadith**: 8 books with Arabic chapter/section titles from `sunnah.com` (`sections_ar.json`), Arabic-only chips (English titles hidden), download-before-navigate with progress
- **Astronomy**: Sky view, birth chart, events calendar, notification-aware, no AI required

## Package Status

| Package | Status |
|---------|--------|
| 1. AI removal & 6-tab navigation | ✅ Completed |
| 2. Athkar/Ruqyah/Duas data + reader | ✅ Completed |
| 3. Hadith `sections_ar.json` + Arabic chips | ✅ Completed |
| 4. Quran/Hadith/hang + download fixes | ✅ Completed |
| 5. Audio playback + compact UI | ✅ Completed |
| 6. Prayer fallback/banner + sunrise fix + locale consistency | ✅ Completed |
| 7. Verify/build/install, README, commit, push | ✅ Completed |

## Build & Run

```bash
C:\src\flutter350\bin\flutter.bat pub get
C:\src\flutter350\bin\flutter.bat analyze    # 3 info warnings only
C:\src\flutter350\bin\flutter.bat test
C:\src\flutter350\bin\flutter.bat build apk --debug
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

## License

See `LICENSE` for details.