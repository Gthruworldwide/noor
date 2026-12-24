# Noor — Islamic Companion App

Offline-first Flutter app for prayer times, Quran, hadith, athkar, and astronomy.

## Core Features

- **Prayer Times & Adhan**: Local calculation via `adhan_dart`, Egyptian method, school selection (Shafi/Hanafi), adhan notifications with 3 modes, muezzin selection, Cairo fallback when GPS fails
- **Quran Reading**: Offline `uthmani` text from `api.alquran.cloud`, 114 surahs stored in SQLite, search, adjustable font size, last position, favorites
- **Audio Player**: Compact reciter/riwayah selector, queue, seek bar, `x1.00` speed, repeat controls, background playback, lock screen controls
- **Interactive Athkar**: 7 categories (Morning/Evening/After Prayer/Sleep/Waking/Duas/Ruqyah) with tap-to-decrement counters, `HapticFeedback`, reset button, daily reset from bundled offline JSON (`Hisn al-Muslim`), `SOURCE.md`
- **Hadith**: official local HadeethEnc.com archive under `assets/data/hadith/{ar,en}/hadeethenc.json` (3,582 Arabic / 2,328 English hadiths) with verbatim text, attribution and grade only when present. The archive is enabled (`kLocalHadithArchiveEnabled = true`) after a random sample was matched against the official source; the temporary `fawazahmed0/hadith-api` download path was retired and the Bukhari stub (0 chapters) is hidden. See `docs/DATA_SOURCES.md`.
- **Astronomy**: Sky view, birth chart, events calendar, notification-aware, no AI required

## التحميل والتثبيت / Installation

### حالة المنصات / Platform Availability

| المنصة | الحالة | ملاحظات |
|---|---|---|
| **Windows Desktop (x64)** | ✅ **متاح الآن (Available Now)** | التثبيت الرسمي عبر `Noor-Windows-x64.zip` من صفحة [Releases](https://github.com/Gthruworldwide/noor/releases) |
| **Android (APK)** | ⏳ **قريبًا (Coming Soon)** | سيتم رفع حزمة APK وطريقة التثبيت قريبًا |
| **iOS** | ⏳ **قريبًا (Coming Soon)** | قيد التجهيز للإطلاق |
| **macOS (Apple Silicon & Intel)** | ⏳ **قريبًا (Coming Soon)** | قيد التجهيز للإطلاق |

### Windows (64-bit) — التثبيت الرسمي المتاح حاليًا

#### للمستخدمين (التشغيل المباشر)

1. توجه إلى صفحة [Releases](https://github.com/Gthruworldwide/noor/releases) وحمّل ملف `Noor-Windows-x64.zip`.
2. فُكّ ضغط الملف في أي مجلد (مثل `C:\Noor`).
3. شغّل ملف `noor.exe` مباشرة من داخل المجلد.

> **ملاحظة حماية Windows:** عند التشغيل لأول مرة قد تظهر رسالة من Windows Defender SmartScreen؛ اضغط **More info** ثم **Run anyway** للمتابعة.

#### للمطورين (البناء من المصدر)

```powershell
git clone https://github.com/Gthruworldwide/noor.git
cd noor
flutter pub get
flutter build windows --release
```

- الناتج: `build\windows\x64\runner\Release\noor.exe` مع مجلد `data\` المجاور له، ويُشغَّل من نفس المجلد.
- **ملفات البيانات الشرعية الخارجية مستبعدة من المستودع** التزامًا بشروط الترخيص و`docs/CONTENT_RULES.md`، وهي: `assets/data/hadith/ar/hadeethenc.json` و`assets/data/hadith/en/hadeethenc.json` و`assets/data/quran/quranenc_english_saheeh.json`. يجب توفيرها محليًا قبل البناء (عبر سكربتات `scripts/fetch_quranenc.py` و`scripts/import_hadeethenc.py` الموضحة في `docs/DATA_SOURCES.md`) لتُضمَّن تلقائيًا في `data\flutter_assets` وقت البناء.

### English Summary

- Official GitHub downloads currently target **Windows 64-bit only**.
- Download `Noor-Windows-x64.zip` from [Releases](https://github.com/Gthruworldwide/noor/releases), extract it to any folder, and run `noor.exe`. If Windows Defender SmartScreen appears on first launch, click **More info** → **Run anyway**.
- Developers can build from source with `flutter pub get` and `flutter build windows --release`. The external Islamic dataset JSON files are excluded from the repository for licensing reasons and must be provided locally before building (see `docs/DATA_SOURCES.md`).
- Android (APK), iOS, and macOS (Apple Silicon & Intel) builds are **coming soon**.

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

## Importing HadeethEnc data

`scripts/import_hadeethenc.py` validates the Arabic and English `HadeethEnc` SQLite files and generates `assets/data/hadith/{ar,en}/hadeethenc.json` plus the `hadeethenc` entries in `assets/data/hadith/collections.json`. It is **dry-run by default** (no files are written):

```bash
py -3 scripts/import_hadeethenc.py --ar-db "C:\Users\nader\Downloads\ar.sqlite\ar.sqlite" --en-db "C:\Users\nader\Downloads\en.sqlite\en.sqlite"
# after reviewing the report:
py -3 scripts/import_hadeethenc.py --ar-db "..." --en-db "..." --write --replace-existing
py -3 -m unittest discover -s scripts -p "test_import_hadeethenc.py"
```

`grade`, `attribution` and `explanation` are copied verbatim and never inferred; missing fields stay `null`. Existing `sunnah.com`-sourced books are untouched. See `docs/DATA_SOURCES.md` for the source notes, counts and the four preserved mixed-script English fields.

## License

See `LICENSE` for details.