# فهرس بنية مشروع «نور» (Noor App — PROJECT_INDEX)

> وثيقة مرجعية: خريطة وحدات `lib/`، بيانات `assets/`، اختبارات `test/`، ومسارات التنقل (Routes / Navigation Targets).  
> كل وحدة معزولة في مجلدها؛ لا تداخل بين الميزات. الأصول (assets) هي **المصدر الوحيد** للنصوص الدينية (القرآن/الحديث).

## 1. خريطة وحدات `lib/`

| الوحدة | المجلد | الدور |
|---|---|---|
| **النواة** | `lib/core/` | الإعدادات، DB، API، الفشل، الفهرسة، الأصول، الفهرس (index)، السمات، إعدادات الإعدادات (prefs) |
| **الترجمة** | `lib/l10n/` | `app_ar.arb` / `app_en.arb` + فئات `AppLocalizations*` المولّدة (نصوص الواجهة فقط) |
| **القرآن** | `lib/features/quran/` | شاشة المصحف، بحث قرآني، حفظ آخر موضع |
| **الصوتيات** | `lib/features/audio/` (أو `lib/services/audio_handler.dart`) | تشغيل الصوت، MediaSession، شاشة القفل، Bluetooth |
| **الحديث** | `lib/hadith/` | books/chapters/entries، repository، presentation |
| **التنزيلات** | `lib/services/download_service.dart`, `lib/storage/` | Dart HTTP متسلسل، تخزين موحّد `recitations/<reciter>/<NNN>.mp3`، `RecitationStorageManager`، `StorageManagementScreen` |
| **القبلة/المواقيت** | `lib/services/prayer_service.dart`, `lib/features/prayer/` | adhan_dart، Qibla، موقع |
| **السيرة/الأحداث** | `lib/discovery/` | discovery events، sectioned UI |
| **الفلك** | `lib/astronomy/` | planetarium (وميض عبر `CustomPainter(repaint:)` وتخزين مواقع النجوم/مسارات الكوكبات)، sky dome، events، heritage |
| **الذكاء (اختياري)** | `lib/services/ai_service.dart` | AI provider client (proxy through Cloudflare Worker) |
| **الهوية/الإشعارات** | `lib/identity/` | identity store، notification planner |
| **المزامنة** | `lib/sync/` | `LocalBackupService` نسخة احتياطية محلية حقيقية (no cloud)، `UserBackupPayload` schemaVersion، `AccountSyncTile` |
| **ال shell/الواجهة** | `lib/features/shell.dart`, `lib/app.dart` | تبويبات رئيسية، Material 3، RTL |
| **الإعدادات** | `lib/features/settings/` | settings screen |

### 1.1 النواة (`lib/core/`)
- `lib/core/index/` — **Fهرسة موحّدة (Master Index)**:
  - `models/index_entry.dart` — نموذج موحد (`IndexEntry`: id, category, titleAr, subtitleAr, keywordsNormalized, routeTarget, metadata).
  - `domain/index_models.dart` — نماذج النطاق (`IndexKind`, `IndexRecord`, `SearchHit`, `IndexBuildSummary`, `IndexBuildState`).
  - `domain/master_index_repository.dart` — عقد المستودع (abstract interface).
  - `domain/search_normalizer.dart` — تطبيع البحث (SearchNormalizer).
  - `master_index_repository.dart` — تنفيذ المستودع (singleton، ensureBuilt/rebuild/search/summary/close)، تحميل AssetBundle/`AssetTextReader`، `IndexFailed`، بصمة FNV-1a لمحتوى الأصل، بحث مطبَّع في الذاكرة.
  - `domain/noor_route_handler.dart` — موجّه تنقل `noor://` فعلي.
  - `presentation/global_index_screen.dart` — شاشة «الفهرس الشامل» (إحصائيات/سجلات فعلية، بحث، تنقل `noor://`).
- `lib/core/assets/asset_text_reader.dart` — قارئ نصوص assets.
- `lib/core/db.dart` — SQLite (sqflite).
- `lib/core/api.dart` — ApiClient.
- `lib/core/arabic.dart` — تطبيع ArabicText.
- `lib/core/failures.dart` — AppFailure / MessageFailure.
- `lib/core/constants.dart`, `lib/core/prefs.dart`, `lib/core/models.dart`, `lib/core/locale/`.
- `lib/core/theme/` — NoorTheme، NoorColors، NoorText.
- `lib/l10n/` — نصوص الواجهة في `app_ar.arb` و`app_en.arb` والفئات المولّدة؛ نصوص القرآن/الحديث/الأذكار تبقى في `assets/` ولا تُترجم هنا.

### 1.2 الأصول (`lib/core/assets/`)
- `AssetTextReader` (RootBundleAssetTextReader للإنتاج / DirectoryAssetTextReader للاختبارات عند حقنه صراحةً) — يقرأ assets دون شبكة.

## 2. خريطة بيانات `assets/`

| المسار | المحتوى |
|---|---|
| `assets/quran/quran-uthmani.json` | نص المصحف (Uthmani) — من `api.alquran.cloud` |
| `assets/quran/quran-en-sahih.json` | ترجمة Saheeh (EN) |
| `assets/quran/surah_catalog.json` | كتالوج 114 سورة (number, name, ayahCount, revelationType) |
| `assets/config/surah_names.json` | أسماء السور (مصدر موثّق) |
| `assets/data/hadith/collections.json` | بيان مصادر/كتب الحديث + grade glossary |
| `assets/data/hadith/ar/bukhari.json` | (عينة تجريبية معطّلة P0 — لا تُحمَّل/تُعرض؛ `kLocalHadithArchiveEnabled=false`) |
| `assets/data/hadith/en/bukhari.json` | (عينة تجريبية معطّلة P0 — لا تُحمَّل/تُعرض) |
| `assets/data/master_index.json` | **الفهرس الموحد** (Quran 114 + Astronomy + Events + Screens + حديث بلا أعداد مخترعة) |
| `assets/data/adhkar/` | (فارغة — placeholders only; no fabricated content) |
| `assets/astronomy/egyptian_heritage.json` | مادة تعليمية (Sirius/Nile/etc.) |
| `assets/astronomy/iau_constellation_*.json` | حدود/أسماء الكوكبات |
| `assets/brand/...` | أيقونات ولوجو (brand) |
| `assets/fonts/` | خطوط Amiri/Tajawal |
| `assets/data/hadith/ar/bukhari.json` | حديث (ar) |

## 3. خريطة التخزين المحلي (SQLite + مجلدات الصوت)

- SQLite (`sqflite`): نص المصحف، الأحاديث، الفهرس الموحد، علامة القراءة، التفضيلات. البحث محلي مطبَّع في الذاكرة مع `LIKE` على البيانات المخزَّنة (ليس FTS5 حاليًا).
- الصوتيات: مجلد خاص بالتطبيق `recitations/<reciter>/<NNN>.mp3` — `DownloadService` (Dart HTTP متسلسل) + `RecitationStorageManager`. لا بقاء بعد إلغاء التثبيت.
- الإعدادات: SharedPreferences (`lib/core/prefs.dart`).
- قاعدة البيانات: `lib/core/db.dart` (AppDatabase).

## 4. خريطة اختبارات `test/`

| الوحدة | الاختبارات |
|---|---|
| core | `test/core/master_index_test.dart`, `test/core/noor_route_handler_test.dart` |
| l10n / UI i18n | `test/core/locale_test.dart`, `test/l10n/ui_localization_test.dart` |
| hadith | `test/hadith/collection_loader_test.dart`, `test/hadith/entry_model_test.dart`, `test/hadith/grade_model_test.dart` |
| astronomy | `test/astronomy/*.dart` (≥ 25 test files) |
| discovery | `test/discovery/*.dart` (4 files) |
| identity | `test/identity/*.dart` (3 files) |
| storage | `test/storage/space_manager_test.dart`, `test/storage/recitation_storage_manager_test.dart` |
| sync | `test/sync/backup_payload_test.dart`, `test/sync/local_backup_test.dart` |
| services | `test/services/ai_provider_client_test.dart`, `test/services_test.dart` |
| UI/branding | `test/ui_test.dart`, `test/branding_test.dart` |

## 5. جدول المسارات (Routes / Navigation Targets)

| المسار | الهدف | الشاشة |
|---|---|---|
| `noor://quran:<surah>` | surah view | Quran screen |
| `noor://quran:<surah>:<ayah>` | ayah view | Quran screen |
| `noor://hadith:<collection>` | collection | Hadith bookshelf |
| `noor://hadith:<collection>:<chapter>:<hadith>` | hadith | Hadith book screen |
| `noor://settings` | settings | Settings screen |
| `noor://astronomy` | astronomy | Astronomy hub |
| `noor://index` | global index | GlobalIndexScreen |

> كل مسار مستقر (stable) — لا يتغير بتغير لغة الواجهة.

## 6. قواعد البناء (Build)

- Flutter: `C:\src\flutter350\bin\flutter.bat`
- Build APK: `flutter build apk --release --dart-define=NOOR_AI_ENDPOINT=https://noor-ai-proxy.nader-adel7777.workers.dev/ask`
- التوليد: `& 'C:\src\flutter350\bin\flutter.bat' gen-l10n` (بناءً على `l10n.yaml`).
- التحليل: `& 'C:\src\flutter350\bin\flutter.bat' analyze` → `No issues found!`.
- الاختبارات: `& 'C:\src\flutter350\bin\flutter.bat' test` → 290/290 ناجحة، تشمل اختبارات الترجمة والاتجاه وعدم الفيض.
- التنسيق: `& 'C:\src\flutter350\bin\dart.bat' format .`.

## 7. حالة المرحلة 2 (الترجمة وأداء القبة السماوية)

- اكتملت ترجمة نصوص الواجهة الثابتة في شاشات الإعدادات والمواقيت واللوحة الفلكية وأحداث السنة والأسئلة والاكتشاف والفهرس الشامل والقبة السماوية وبطاقات الأحداث وعناصر التصميم المشتركة إلى `app_ar.arb` / `app_en.arb`.
- نصوص القرآن والحديث والأذكار وأسماء الأحداث/القراء من المصادر تبقى كما وردت من بياناتها، ولا تُستخدم كنصوص واجهة مترجمة.
- القبة السماوية تخزّن 140 موقع نجم ومسارات الكوكبات المُسقطة مسبقًا، وتعيد الحساب فقط عند تغيّر الوقت/الموقع/التحويل؛ الوميض يعمل عبر `repaint` خاص بـ `CustomPainter` دون إعادة بناء الشاشة.
- البوصلة تتجاهل التحديثات الدقيقة الصغيرة وتعرض حالة «الحساس غير متاح» بوضوح بدل بوصلة مزيّفة.
- أُضيفت اختبارات عربية/إنجليزية للاتجاه (RTL/LTR)، وغياب التسميات العربية المثبّتة في وضع الإنجليزية، وعدم الفيض عند 320dp مع تكبير النص 1.5×.
- لم تُنفَّذ اختبارات على جهاز iOS أو جهاز فعلي؛ التحقق هنا تحليل/اختبارات Flutter محلية فقط.