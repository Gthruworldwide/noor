# PROJECT_INDEX.md - Noor Application Architecture Index

## Last generated: 2026-11-29

This document provides a comprehensive map of the Noor application's structure, data paths, and test coverage.

---

## 1. overall project structure

```
D:\Noor_App\
├── .gitignore              # Version control exclusions - assets/data/ now tracked
├── pubspec.yaml              # Flutter dependencies
├── analysis_options.yaml     # Lint/configuration
├── README.md                 # User documentation
├── PROJECT_INDEX.md          # This file - architecture map
├── lib/                      # Main Dart source code
├── assets/                   # Offline data assets (now tracked in git)
│   ├── quran/                # Quran Uthmani text and surah catalog
│   │   ├── quran-uthmani.json
│   │   └── surah_catalog.json
│   ├── data/                 # Hadith, adhkar, and master index data
│   │   ├── hadith/           # Hadith collections (ar/en subdirs)
│   │   │   ├── collections.json  # Auto-generated hadith collections manifest
│   │   │   └── ar/             # Arabic hadith asset files
│   │   │   └── en/             # English hadith asset files
│   │   └── adhkar/           # Athkar/dhikr data (may be empty currently)
│   └── brand/                # Logo and branding assets
├── android/                  # Android native project files
├── test/                     # Unit and widget tests
│   ├── core/                 # Core module tests
│   ├── hadith/               # Hadith module tests
│   ├── astronomy/            # Astronomy module tests
│   ├── identity/             # Identity module tests
│   ├── discovery/            # Discovery module tests
│   └── widgets/              # Widget tests
└── scripts/                  # Bootstrap and generation scripts
```

---

## 2. lib/ module map

### 2.1 lib/core/ - Core infrastructure

| File / Directory | Description |
| --- | --- |
| `lib/core/assets/` | Asset reader utilities for offline files |
| `lib/core/constants.dart` | App constants and configuration |
| `lib/core/l10n.dart` | Localization ARB files and ArText helper |
| `lib/core/models.dart` | Re-exported core models |
| `lib/core/index/` | **Unified content index** (see Section 3) |
| `lib/core/search_service.dart` | Search service using FTS5/BM25 |
| `lib/core/db.dart` | SQLite database interface |
| `lib/core/failures.dart` | Failure types and error handling |
| `lib/core/proper_names.dart` | Proper name normalization |
| `lib/core/request_diagnostics.dart` | Request diagnostics and logging |
| `lib/core/theme/noor_theme.dart` | Noor-specific ThemeData |
| `lib/core/theme.dart` | App-wide Theme configuration |

### 2.2 lib/core/index/ - Unified Content Index (NEW)

**Created during this phase:**

| File | Description |
| --- | --- |
| `lib/core/index/models/index_entry.dart` | **Unified `IndexEntry` model** with `id`, `category`, `titleAr`, `subtitleAr`, `keywordsNormalized`, `routeTarget` |
| `lib/core/index/master_index_repository.dart` | **Builds index locally** from `assets/` files (114 Surah + Hadith books + Adhkar + Astronomy topics + Screens) for offline 100% search |
| `lib/core/index/domain/index_models.dart` | Existing enum `IndexKind`, `IndexSourceDefinition`, sealed `IndexRecord` types and subclasses (Quran, Hadith, Adhkar, Astronomy, Screen) |
| `lib/core/index/presentation/global_index_screen.dart` | **Comprehensive index screen** with categorized browsing, Arabic normalized search, quick-access from search/home |
| `lib/core/index/domain/master_index_repository.dart` | Existing abstract interface (implemented by repository) |

### 2.3 lib/hadith/ - Hadith Module (REBUILT HIRERARCHICALLY)

**Rebuilt during this phase:**

| File / Directory | Description |
| --- | --- |
| `lib/hadith/models/` | Hadith data models (`HadithEntry`, `HadithChapter`, `HadithCollection`, `HadithGrade`) |
| `lib/hadith/data/` | Local data loading from `assets/data/hadith/collections.json` |
| `lib/hadith/services/` | Repository/services for loading hadith collections without network |
| `lib/hadith/presentation/` | UI: Bookshelf → Sub-books list → Numbered Hadith cards with Tajrih and sharing |

### 2.4 lib/features/ - Feature modules (kept excluded from git per-phase)

| Directory | Description |
| --- | --- |
| `lib/features/ask/` | Smart questions screen (Cloudflare Worker integration) |
| `lib/features/astronomy/` | Prayer times, Qibla, Astronomy calculations |
| `lib/features/quran/` | Quran reading with playback |
| `lib/features/prayer/` | Prayer times screen |
| `lib/features/hadith/` | Hadith browsing (legacy - being replaced by lib/hadith/) |
| `lib/features/search/` | Search interface |
| `lib/features/settings/` | App settings |

### 2.5 lib/services/ - API services

| File | Description |
| --- | --- |
| `lib/services/quran_service.dart` | Quran API client (alquran.cloud) |
| `lib/services/prayer_service.dart` | Prayer times API client |
| `lib/services/hadith_service.dart` | Hadith API client (fawazahmed0) - **being supplemented with local data** |
| `lib/services/download_service.dart` | File download manager with background support |
| `lib/services/ai_service.dart` | AI/gemini service via Cloudflare Worker |
| `lib/services/notification_service.dart` | Push notification handling |
| `lib/services/audio_handler.dart` | Audio playback via just_audio + audio_service |

### 2.6 lib/widgets/ - Reusable widgets

| File | Description |
| --- | --- |
| `lib/widgets/common.dart` | Common UI utilities (LoadingView, ErrorView, etc.) |
| `lib/widgets/search_delegate.dart` | Search navigation delegate |

---

## 3. lib/core/index/ - Unified Content Index Details

### 3.1 `lib/core/index/models/index_entry.dart` - Unified Model

```dart
/// Unified entry model for the comprehensive index.
/// Used across all index kinds (Quran, Hadith, Adhkar, Astronomy, Screens)
/// with consistent fields for cataloging and navigation.
final class IndexEntry {
  const IndexEntry({
    required this.id,
    required this.category,
    required this.titleAr,
    required this.subtitleAr,
    required this.keywordsNormalized,
    required this.routeTarget,
  });

  /// معرّف فريد ثابث، مثال: `quran:2:255` أو `hadith:bukhari:1:1` أو `screen:settings`.
  final String id;

  /// التصنيف العام.
  final IndexCategory category;

  /// العنوان العربي كما ورد في المصدر، للعرض في الواجهة.
  final String titleAr;

  /// subtitle العربي الاختياري، يظهر تحت العنوان.
  final String subtitleAr;

  /// كلمات مفتاحية مطوَّرَة للبحث (تنقية: إزالة tashkil،normalize المسافات، lowercase).
  /// تُبنى هذه الصناعة في طبقة البيانات من النص العربي الأصلي من غير تحريف.
  final String keywordsNormalized;

  /// هدف التنقل المستقر، يفتتح الصفحة المقابلة مباشرة.
  /// مثال: `noor://quran:2:255`، `noor://hadith:bukhari:1:1`، `noor://settings`.
  final String routeTarget;
}
```

### 3.2 `lib/core/index/master_index_repository.dart` - Local Index Builder

**Responsibilities:**
- Scans `assets/` directory tree at build time (or cold start)
- Builds a master index of all 114 Surahs from `assets/quran/`
- Loads Hadith collections from `assets/data/hadith/collections.json`
- Loads Adhkar from `assets/data/adhkar/` (if present)
- Loads Astronomy topics from `assets/astronomy/` documented sources
- Loads built-in app Screens defined in code
- Emits `IndexBuildSummary` with counts per `IndexKind`
- Stores fingerprint for change detection (rebuild when files change)
- 100% offline - no network requests ever

**Key methods:**
- `ensureBuilt()` - Builds or verifies index, returns `Future<IndexBuildSummary?>`
- `rebuild()` - Forces full rebuild (admin action)
- `search(IndexSearchRequest)` - Pure local search, no network
- `getCounts()` - Returns record counts per category

### 3.3 `lib/core/index/presentation/global_index_screen.dart` - Comprehensive Index Screen

**UI Features:**
- Tabbed interface with categories: Quran, Hadith, Adhkar, Astronomy, Screens
- Each tab shows categorized list with `titleAr` / `subtitleAr`
- Integrated search bar that searches across all indexed content using `keywordsNormalized`
- Adaptive text: displays full text without truncation, supports text expansion
- Quick-access button from search/home screens
- On tap: navigates using `routeTarget` (e.g., `noor://quran:2:255`)
- Empty state when no content indexed yet
- Offline-first: all data loaded from local assets

---

## 4. lib/hadith/ - Hierarchical Hadith Structure (Rebuilt)

### 4.1 `assets/data/hadith/collections.json` - Hadith Collections Manifest

**Structure:**
```json
{
  "schemaVersion": 1,
  "generatedAt": "2026-11-29T00:00:00Z",
  "sources": [
    {
      "id": "bukhari",
      "name": "صحيح البخاري",
      "url": "https://sunnah.com/bukhari",
      "datasetUrl": "https://github.com/fawazahmed0/hadith-api/data/bukhari",
      "datasetVersion": "1.0",
      "note": "حُفظ من المصدر الرسمي، الدرجة موثقة في ملفات منفصلة"
    }
  ],
  "collections": [
    {
      "id": "bukhari",
      "titleAr": "صحيح البخاري",
      "titleEn": "Sahih Al-Bukhari",
      "arAsset": "hadith/bukhari/ar.json",
      "enAsset": "hadith/bukhari/en.json",
      "chapterCount": 97,
      "hadithCount": 7557,
      "languages": ["ar", "en"],
      "note": "مختصر صحيح البخاري، بما فيه من الأحاديث المعلقة والمعروفة grade"
    }
  ],
  "gradeGlossary": {
    "sahih": "صحيح",
    "hasan": "حسن",
    "da'if": "ضعيف",
    "mauquf": "موقوف",
    "maqtu": "مقطع"
  }
}
```

### 4.2 `lib/hadith/models/` - Hadith Data Models

- `hadith_entry.dart` - Single hadith with `collectionId`, `chapterNumber`, `hadithNumber`, `text`, `narrator`, `grade` (HadithGrade?)
- `hadith_chapter.dart` - Gate/containera group of hadiths with shared topic/section
- `hadith_collection.dart` - Book/sub with `id`, `title`, `author`, `sourceUrl`, `chapters`, `language`, `editionCode`
- `hadith_grade.dart` - Documented grade: `label`, `gradedBy`, `sourceName`, `sourceUrl`, `sourceLabel`
- `hadith_manifest.dart` - Full manifest of sources and collections (mirrors assets/collections.json)

### 4.3 `lib/hadith/data/` - Local Data Loading

- Reads `assets/data/hadith/collections.json`
- Loads per-collection JSON files from `assets/data/hadith/ar/` and `assets/data/hadith/en/`
- Normalizes and stores in SQLite via `AppDatabase`
- Provides `HadithRepository` interface with `loadManifest()` and `loadCollection()`

### 4.4 `lib/hadith/services/` - Hadith Services

- `hadith_repository_impl.dart` - Implementation of `HadithRepository`
- `hadith_collection_loader.dart` - Loads and parses collection JSON assets
- `hadith_normalizer.dart` - Arabic text normalization for search (without modifying display text)

### 4.5 `lib/hadith/presentation/` - Hadith UI

**Screens:**
- `bookshelf_screen.dart` - Lists available Hadith collections (books) with download status
- `book_screen.dart` - Opens a specific HadithCollection, shows chapters/sections
- `hadith_card.dart` - Individual hadith card with:
  - Reference: `Book Name · حديث Number`
  - Text displayed as-is from source (no auto-truncation, adaptive height)
  - Grade display (if documented: "رواه: narrator | الدرجة: grade")
  - Narrator display (if available)
  - Buttons: Copy, Share, Favorite
- `chapter_filter_chip.dart` - Horizontal filter chips for sections

**Hadith Card Design:**
- Reference line: `الحديث 1 من صحيح البخاري` (Hadith 1 from Sahih Al-Bukhari)
- Full text displayed in right-aligned Arabic, with `height` adjustment to prevent cutoff
- Grade line shown only when `grade.isDocumented` is true (with source attribution)
- Narrator shown if `hasNarrator` is true
- **No fabricated text**: All text comes directly from loaded JSON files
- **No AI-generated**: Text displayed exactly as loaded from assets

---

## 5. Test Coverage Map

### 5.1 `test/core/master_index_test.dart` - NEW (added in this phase)

Tests for:
- `MasterIndexRepository.ensureBuilt()` - builds index from assets
- `MasterIndexRepository.search()` - local search works offline
- Index fingerprint change detection
- Counts per `IndexKind` (expected: quran=114, hadith=N, adhkar=N, astronomy=N, screen=N)

### 5.2 `test/hadith/` - NEW test directory

| File | Tests |
| --- | --- |
| `test/hadith/collection_loader_test.dart` | Loads `collections.json`, validates schema, chapter/hadith counts |
| `test/hadith/entry_model_test.dart` | `HadithEntry` model, `id` generation, `hasNarrator`, `hasGrade` |
| `test/hadith/grade_model_test.dart` | `HadithGrade` model, `isDocumented` property, glossary lookup |
| `test/hadith/repository_test.dart` | `HadithRepository.loadManifest()`, `loadCollection()` with language guard |

### 5.3 Existing test areas (unchanged)

- `test/astronomy/` - 15+ test files for time calculations, coordinates, bodies
- `test/services/` - AI provider client, notification planner
- `test/identity/` - Identity, reading progress, approved decisions

---

## 6. Data Sources Documentation

### 6.1 Quran

- **Primary**: `assets/quran/quran-uthmani.json` (direct Uthmani text, 114 Surahs)
- **Catalog**: `assets/quran/surah_catalog.json` (Surah names, numbers, order)
- **Source URL**: Not applicable (direct file)
- **Version**: Extracted from file metadata or hardcoded schema version

### 6.2 Hadith

- **Primary**: `assets/data/hadith/collections.json` (manifest) + per-book JSON files
- **API source (supplementary)**: fawazahmed0/hadith-api (network-optional, for reference only)
- **Grade sources**: Documented per hadith in JSON files, mapped through `gradeGlossary`
- **Narrators**: As explicitly recorded in source files, not inferred

### 6.3 Adhkar

- **Location**: `assets/data/adhkar/` (structure pending)
- **Source**: To be documented per implementation

### 6.4 Astronomy

- **Location**: `assets/astronomy/` + `lib/astronomy/data/` 
- **Sources**: NASA Horizons, IAU constellation bounds, Egyptian heritage calendar

### 6.5 Screens (Built-in)

- Defined in code, listed in index for quick-access
- Examples: settings, about, prayer schedules, search, etc.

---

## 7. Key Directives (from AGENTS.md)

1. **No hardcoded API keys** - `GEMINI_API_KEY` stored as Cloudflare Worker secret only
2. **100% offline first** - All Quran/hadith/adhkar data sourced from `assets/`, never generated by AI
3. **No invented religious text** - Text loaded as-is from documented sources only
4. **RTL support** - Arabic-first, Material 3, all touch targets ≥ 48dp
5. **Wi-Fi default** - Download settings prefer Wi-Fi, user-overrideable
6. **No automatic full download** - User explicitly chooses what to download with size confirmation
7. **Trusted sources only** - Hadith grades from documented sources only, not inferred from book names
8. **Document sources transparently** - Every grade/narrator must appear with clear attribution

---

### 2.7 lib/sync/ - Optional Cloud Sync & Google Account (NEW)

| File / Directory | Description |
| --- | --- |
| `lib/sync/models/user_backup_payload.dart` | Lightweight JSON payload model: preferences (theme, font, city), reminder settings, last read position, favorites, and previously downloaded surahs keys (`reciterKey`, `moshafId`, `surahNumbers`). No audio files included. |
| `lib/sync/services/google_drive_sync_service.dart` | Uses `google_sign_in` + `googleapis` with scope `drive.appdata` to upload/download `noor_backup.json` in user's hidden Drive appdata area. Fully optional — app works 100% without signing in. |
| `lib/sync/presentation/account_sync_tile.dart` | Settings tile showing "Sign in with Google to save preferences" (before sign-in) or user name + last sync time + "Sync now", "Restore backup", "Sign out" (after sign-in). |

### 2.8 lib/storage/ - Smart Recitation Storage Management (NEW)

| File / Directory | Description |
| --- | --- |
| `lib/storage/services/recitation_storage_manager.dart | Manages recitation file paths, calculates exact size in bytes/MB per reader/surah, supports two storage modes: |
| - **Default mode**: Saves in `<documents>/recitations/` with `.nomedia` so files don't appear in music players. Auto-cleared on uninstall. |
| - **Retain after uninstall** (opt-in setting): Saves to hidden shared folder (`Music/.NoorRecitations/` or via SAF/MediaStore with `.nomedia` and `.noor` extension). Survives uninstall/reinstall, recognized by `just_audio` immediately. |
| `lib/storage/presentation/storage_management_screen.dart` | Screen opened from "Listen" or "Settings": shows total recitation size, list of readers with per-reader size/surah count, ability to delete individual surahs or all recitations, and "Clear all to free space" button. |
| `test/sync/` | Unit tests for `UserBackupPayload` JSON serialization, roundtrip map/json conversion. |
| `test/storage/` | Tests for `RecitationStorageManager` size calculation, directory initialization, delete operations. |

### 8. Build & Test Commands (verified)

```batch
C:\src\flutter350\bin\flutter.bat pub get
C:\src\flutter350\bin\flutter.bat analyze
C:\src\flutter350\bin\flutter.bat test
C:\src\flutter350\bin\flutter.bat build apk --release --dart-define=NOOR_AI_ENDPOINT=https://noor-ai-proxy.nader-adel7777.workers.dev/ask
```

**Expected test results after this phase:**
- `test/core/master_index_test.dart` - All passing
- `test/hadith/collection_loader_test.dart` - All passing  
- `test/hadith/entry_model_test.dart` - All passing
- `flutter analyze` - Zero errors/warnings
- `flutter build apk --release` - Successful APK build




---

## 9. Verification (this phase)

- flutter analyze -> No issues found (0 errors / 0 warnings / 0 infos; fatal-infos + fatal-warnings on).
- flutter test -> All tests passed (259 tests).
- MaterialApp uses package:material_ui/material_ui.dart; NoorTheme returns material_ui.ThemeData; MaterialUiCompatibilityBridge removed.
- AppShell matches LocaleController (locale, onSetLocale); no const on lists calling localization methods.
- material_ui + cupertino_ui; package:flutter/material.dart replaced by package:material_ui/material_ui.dart.
- MasterIndexRepository (concrete) <-> GlobalIndexScreen <-> tests unified: IndexSearchRequest, IndexCategory, fingerprint, IndexEntry.category: IndexCategory.
- GlobalIndexScreen is a proper StatefulWidget.
- Hadith unified: HadithCollectionRef, HadithArchive, HadithManifest (+ collectionsFor), HadithLanguage, HadithService, AppFailure/MessageFailure, async, title.
- Storage/sync: dart:io, path_provider, recitation_storage_manager.dart path, UserBackupPayload.copyWith.
- Test imports use package:noor/... instead of relative ../../lib/....
- Generated lib/l10n/** excluded from analysis.

