# Noor — Islamic Companion App

Offline-first Flutter app for prayer times, Quran, hadith, athkar, and astronomy.

## Core Features
- **Prayer Times & Adhan**: Local calculation via `adhan_dart`, Egyptian method, school selection (Shafi/Hanafi), adhan notifications with 3 modes, muezzin selection
- **Quran Reading**: Offline `uthmani` text from `api.alquran.cloud`, 114 surahs stored in SQLite, search, adjustable font size, last position, favorites
- **Audio Player**: Expandable mini-player, reciter + moshaf selector, queue, seek, speed control, repeat, background playback
- **Interactive Athkar**: 6 categories (Morning/Evening/After Prayer/Sleep/Ruqyah/Duas) with tap-to-decrement counters, haptic feedback, share
- **Prophetic Sunnahs**: Daily checklist categories (Prayer/Rawatib, Wudu, Eating/Sleeping, Friday) with evidence
- **Astronomy**: Sky view, birth chart, events calendar, notification-aware, no AI required

## Build & Run
```bash
flutter pub get
flutter analyze    # 4 info warnings only
flutter test
flutter build apk --debug
```

## License
See `LICENSE` for details.