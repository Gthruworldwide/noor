# معيار البنية التحتية والتقنية وخريطة البنية الحالية — مشروع «نور» (Noor App)

> **معيار إلزامي ثابت.** يُطبَّق على كل ميزة أو ملف يتم إنشاؤه أو تعديله في المشروع من الآن فصاعدًا، ولا يُستثنى منه أي مسار.
>
> الأقسام 1–4 هي المعيار. الأقسام 5–7 خريطة للبنية **الفعلية** كما في شجرة العمل في `E:\000000000\Noor_App` (تم فحص الملفات مباشرة قبل رسم المخططات، وليست مستنبطة من الوثائق القديمة).

## 1. البنية المعيارية النظيفة (Feature-First Clean Architecture)

- كل ميزة تُبنى في مجلد مستقل تمامًا داخل `lib/<feature>/` ومقسمة إلى:
  - `domain/`: الكيانات (`entities`)، عقود المستودعات (`repositories interfaces`)، وحالات الاستخدام (`usecases`).
  - `data/`: مصادر البيانات (محلية/بعيدة)، المحوّلات (`DTOs`)، وتنفيذ المستودعات.
  - `presentation/`: الشاشات، المكوّنات المتجاوبة (`Adaptive Widgets`)، ومديرو الحالة المعزولون عن منطق الأعمال.
- **ممنوع (بشكل بات):** وضع أي منطق حسابي أو استعلام قاعدة بيانات أو طلب شبكة داخل ملفات الـ `Widgets`.

## 2. أحدث تقنيات Dart 3 و Flutter الحديث

- استخدام ميزات Dart 3 القياسية:
  - `sealed classes` لحالات الواجهة والأخطاء، و`final` classes للكيانات، مع `pattern matching` و`records`.
- التزم بمكوّنات حديثة: **Material 3**، `NavigationBar`، وخطوط متجاوبة تتكيف مع حجم الحاوية وتمنع أي Overflow.

## 3. الأداء الفائق وتجنّب الوميض (Zero-Jank)

- استخدام `RepaintBoundary` حول اللوحات الرسومية المتحركة (مثل القبة السماوية) لمنع إعادة رسم الشاشة بالكامل.
- يُبنى فهرس البحث المحلي مرة واحدة في الذاكرة، ويُحدَّث عند تغيّر بصمة-content الأصل، مع تحديد عدد النتائج.
- البحث الحالي مطبَّع محليًا في الذاكرة مع استعلامات `LIKE` على SQLite للنصوص المخزَّنة؛ **لا يُستخدم FTS5 ولا `Isolate.run` حاليًا**.
- التنزيل المتسلسل يعمل داخل عملية التطبيق عبر Dio مع ملف مؤقت `.tmp` ثم ترقية ذرّية إلى `.mp3` بعد التحقق (حجم/رأس MP3). `WakelockPlus` يُستخدم أثناء الطابور فقط لتقليل الإيقاف أثناء فتح التطبيق. لا يوجد ضمان للاستمرار بعد إغلاق التطبيق قسريًا (force-stop) أو بعد قيود النظام؛ Android/iOS قد يوقفان العملية في الخلفية، وWindows/macOS/Linux يعتمد على بقاء عملية التطبيق.

## 4. الاعتمادية والاختبارات الآلية (Enterprise Testing)

- كل وحدة جديدة تُسلَّم مرفقة باختبارات وحدة (`Unit Tests`) واختبارات واجهة (`Widget Tests`) في مجلد `test/<feature>/` الموازي لها.
- يجب أن يجتاز المشروع `flutter analyze` **دون أي تحذير واحد**.

---

## 5. خريطة البنية الفعلية (Mermaid)

> دلالة الألوان في كل المخططات:
> **أخضر** = نشط ويعمل الآن، **رمادي متقطع** = مجمّد/معطّل أو مسار متقاعد، **أصفر متقطع** = تجريبي أو مستقبلي أو غير موجود في شجرة العمل الحالية.

### 5.1 نظرة عامة على الطبقات والتبويبات

```mermaid
flowchart TD
    subgraph UI["الواجهة - lib/features"]
        SHELL["shell.dart<br/>6 تبويبات: المصحف · الاستماع · الأذكار · الحديث · الصلاة · الفلك"]
        SEARCHUI["search/search_view.dart"]
        SOURCESUI["settings/sources_screen.dart"]
    end

    subgraph FEAT["الميزات - lib/features"]
        QURANF["quran/"]
        AUDIOF["audio/"]
        ATHKARF["athkar/"]
        HADITHF["hadith/"]
        PRAYERF["prayer/"]
        ASTROF["astronomy/"]
    end

    subgraph LIB["المكتبات والخدمات - lib"]
        QSERV["services/quran_service.dart"]
        HSERV["hadith/services/hadith_service.dart"]
        ASERV["astronomy/ - domain · data · presentation"]
        AUDSERV["services/audio_handler.dart"]
        PSERV["services/prayer_service.dart"]
        DL["services/download_service.dart"]
        STORE["storage/services/recitation_storage_manager.dart"]
        FBSERV["services/remote_config_service.dart · user_sync_service.dart"]
    end

    subgraph CORE["النواة - lib/core"]
        DI["di.dart - كائنات مشتركة"]
        DB["db.dart - AppDatabase v3"]
        PREFS["prefs.dart"]
        API["api.dart - ApiClient"]
        INDEX["index/ - Master Index"]
    end

    subgraph DATA["التخزين المحلي"]
        SQLITE[("SQLite: noor.db")]
        ASSETS["assets/ - JSON · خطوط · تراخيص"]
        RECIT[("recitations/reciter/NNN.mp3")]
        SP[("SharedPreferences")]
    end

    subgraph NET["المصادر الخارجية عبر HTTPS"]
        MP3Q["كتالوج القراء وروابط بث MP3Quran"]
        RADIO["بث الراديو"]
        FB["Firebase"]
        HOR["JPL Horizons - اختياري"]
    end

    SHELL --> QURANF
    SHELL --> AUDIOF
    SHELL --> ATHKARF
    SHELL --> HADITHF
    SHELL --> PRAYERF
    SHELL --> ASTROF

    QURANF --> QSERV
    HADITHF --> HSERV
    AUDIOF --> AUDSERV
    AUDIOF --> DL
    PRAYERF --> PSERV
    ASTROF --> ASERV
    SEARCHUI --> QSERV

    DL --> STORE
    STORE --> RECIT
    DL --> RECIT
    AUDSERV --> RECIT

    QSERV --> DB
    PSERV --> DB
    DB --> SQLITE
    PREFS --> SP
    HSERV --> ASSETS
    QSERV --> ASSETS

    MP3Q --> AUDIOF
    RADIO --> AUDIOF
    FB --> FBSERV
    HOR -.-> ASERV

    DI -.-> QSERV
    DI -.-> AUDSERV
    DI -.-> PSERV
    DI -.-> DL

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    classDef frozen fill:#ECEFF1,stroke:#78909C,color:#37474F,stroke-dasharray: 4 3
    classDef future fill:#FFF8E1,stroke:#F9A825,color:#5D4037,stroke-dasharray: 4 3
    class SHELL,QURANF,AUDIOF,ATHKARF,HADITHF,PRAYERF,ASTROF,QSERV,HSERV,ASERV,AUDSERV,PSERV,DL,STORE,DB,PREFS,SQLITE,RECIT,ASSETS active
    class HOR future
```

### 5.2 القرآن: النص العثماني، التفسير الميسر، وترجمة QuranEnc

المسارات الفعلية: `lib/services/quran_service.dart`، `lib/core/quranenc_models.dart`، `lib/features/quran/quran_screen.dart`، `lib/features/quran/quran_enc_card.dart`، والأصول تحت `assets/data/quran/`.

```mermaid
flowchart LR
    subgraph ASSETS["assets/data/quran"]
        A1["quran_uthmani.json<br/>النص العثماني"]
        A2["tafsir_muyassar.json<br/>التفسير الميسر"]
        A3["quranenc_english_saheeh.json<br/>english_saheeh v1.1.2"]
        A4["surah_info_ar.json"]
        A5["assets/quran/quran-en-sahih.json<br/>ترجمة en.sahih السابقة"]
    end

    subgraph MODELS["النماذج - lib/core"]
        M1["models.dart<br/>Surah · Ayah"]
        M2["quranenc_models.dart<br/>QuranEncTranslationInfo · QuranEncAyah · QuranEncBundle · QuranEncPassage"]
    end

    SVC["services/quran_service.dart<br/>تحميل من rootBundle + تخزين مؤقت في الذاكرة"]
    DB[("SQLite v3<br/>quran_translations<br/>quran_translation_ayahs")]
    SCREEN["features/quran/quran_screen.dart<br/>SurahReaderPage · _showTafsirSheet"]
    CARD["features/quran/quran_enc_card.dart<br/>QuranEncTranslationCard"]

    A1 --> SVC
    A2 --> SVC
    A4 --> SVC
    A5 --> SVC
    A3 --> M2
    M1 --> SVC
    M2 --> SVC
    SVC --> DB
    SVC --> SCREEN
    SCREEN --> CARD

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    class A1,A2,A3,A4,A5,M1,M2,SVC,DB,SCREEN,CARD active
```

- الترجمة المضمّنة: `english_saheeh` — العنوان `English Translation - Noor International Center`، الإصدار `1.1.2`، الجهة المُصدِرة `Issued by Noor International Center.` (114 سورة، 6236 آية).
- `quran_translations` يحفظ بيانات النسخة (`version` و`translation_key` والمترجم...) و`quran_translation_ayahs` يحفظ النص حرفيًا مع `search_text` منفصل للفهرسة فقط.
- بطاقة `QuranEncTranslationCard` تعرض المصدر والإصدار والمترجم ومفتاح الترجمة والحواشي، بجوار التفسير الميسر الذي يبقى مصدره منفصلًا (`Quran.com API`).

### 5.3 الحديث: HadeethEnc من المستورد إلى الشاشة

المسارات الفعلية: `lib/hadith/`، `assets/data/hadith/`، `scripts/import_hadeethenc.py`.

```mermaid
flowchart TD
    subgraph SOURCE["المصدر الرسمي"]
        HAPI["HadeethEnc.com<br/>ar.sqlite · en.sqlite"]
    end

    IMP["scripts/import_hadeethenc.py<br/>dry-run افتراضيًا · --write · --replace-existing"]
    SHA["تحقق SHA-256<br/>sourceSha256 المسجّل داخل الأرشيف"]

    subgraph ASSETS["assets/data/hadith"]
        MAN["collections.json<br/>المصادر والمجموعات"]
        AR["ar/hadeethenc.json<br/>3582 حديثًا · 8 أبواب"]
        EN["en/hadeethenc.json<br/>2328 حديثًا · 7 أبواب"]
        OLD["ar/bukhari.json · en/bukhari.json<br/>عينة قديمة P0"]
    end

    DEC["hadith/data/hadeethenc_archive_decoder.dart<br/>HadeethEncArchiveDecoder"]
    REPO["hadith/data/hadith_repository_impl.dart<br/>kLocalHadithArchiveEnabled = true"]
    HSVC["hadith/services/hadith_service.dart<br/>loadCollection · search · availableCollections"]
    FSCR["features/hadith/hadith_screen.dart"]
    BOOK["hadith/presentation/book_screen.dart"]
    CARD2["hadith/presentation/hadith_card.dart"]
    SEARCH["services/search_service.dart"]

    HAPI --> IMP
    IMP --> SHA
    SHA --> AR
    SHA --> EN
    IMP --> MAN
    MAN --> REPO
    AR --> DEC
    EN --> DEC
    DEC --> REPO
    REPO --> HSVC
    HSVC --> FSCR
    HSVC --> BOOK
    HSVC --> SEARCH
    BOOK --> CARD2
    OLD -.->|"chapterCount = 0 فلا تظهر ولا تُحمَّل"| REPO

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    classDef frozen fill:#ECEFF1,stroke:#78909C,color:#37474F,stroke-dasharray: 4 3
    class HAPI,IMP,SHA,MAN,AR,EN,DEC,REPO,HSVC,FSCR,BOOK,CARD2,SEARCH active
    class OLD frozen
```

- النص والدرجة والتخريج تُعرض حرفيًا كما وردت، والدرجة لا تُعرض إلا إذا كانت موثّقة في السجل.
- Archives carry `verified: true`, `source: "HadeethEnc.com"` and `sourceUrl: "https://hadeethenc.com"`.

### 5.4 الصوت والتنزيلات (just_audio · audio_service · MP3Quran · الراديو)

المسارات الفعلية: `lib/services/audio_handler.dart`، `lib/services/download_service.dart`، `lib/storage/services/recitation_storage_manager.dart`، `lib/services/reciter_catalog_service.dart`، `lib/services/radio_catalog_service.dart`، `lib/features/audio/audio_screen.dart`.

```mermaid
flowchart LR
    subgraph NET["الشبكة عبر HTTPS"]
        MP3Q["MP3Quran API v3<br/>mp3QuranReciters في constants"]
        CAT["manifest.json · reciters_catalog.json<br/>على Firebase Hosting"]
        RADIOCAT["radio_stations.json<br/>محلي أو بعيد"]
        STREAM["روابط بث MP3 للقراء والراديو"]
    end

    subgraph APP["داخل التطبيق"]
        RCS["services/reciter_catalog_service.dart"]
        RAD["services/radio_catalog_service.dart"]
        DL2["services/download_service.dart<br/>Dio · متسلسل · .tmp ثم تسمية .mp3"]
        HND["services/audio_handler.dart<br/>NoorAudioHandler extends BaseAudioHandler"]
        AUDIOUI["features/audio/audio_screen.dart"]
        STORE2["storage/services/recitation_storage_manager.dart"]
        STORAGEUI["storage/presentation/storage_management_screen.dart"]
    end

    subgraph DEPS["الحزم"]
        JA["just_audio 0.10.6"]
        ASVC["audio_service 0.18.19"]
        ASES["audio_session 0.2.4"]
    end

    DISK[("recitations/reciter/NNN.mp3")]

    MP3Q -.->|"لا يُستدعى وقت التشغيل"| RCS
    CAT --> RCS
    RADIOCAT --> RAD
    STREAM --> AUDIOUI
    RCS --> AUDIOUI
    RAD --> AUDIOUI
    AUDIOUI --> HND
    HND --> JA
    ASVC --> HND
    ASES --> JA
    AUDIOUI --> DL2
    DL2 --> DISK
    STORE2 --> DISK
    STORAGEUI --> STORE2
    HND -->|"الملف المحلي أولًا ثم HTTPS"| DISK

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    classDef frozen fill:#ECEFF1,stroke:#78909C,color:#37474F,stroke-dasharray: 4 3
    class CAT,RADIOCAT,STREAM,RCS,RAD,DL2,HND,AUDIOUI,STORE2,STORAGEUI,JA,ASVC,ASES,DISK active
    class MP3Q frozen
```

- التنزيل متسلسل عبر Dio (ليس `background_downloader`/WorkManager). يُكتب إلى `.tmp` ثم يُرقّى ذريًا إلى المسار القياسي بعد التحقق؛ عند الفشل/الإلغاء/انقطاع الشبكة يُحذف `.tmp` وتُسجَّل حالة واضحة قابلة لإعادة المحاولة (بدون ملف جزئي/مكرر).
- عند الإقلاع تُطابَق سجلات SQLite مع الملفات الفعلية على القرص: الملف الصالح => done، والسجل `done` بلا ملف صالح => يُمسح/يُعاد كفشل واضح، و`.tmp` اليتيم يُحذف.

### 5.5 مواقيت الصلاة والقبلة

المسارات الفعلية: `lib/services/prayer_service.dart`، `lib/features/prayer/prayer_screen.dart`، `lib/services/notification_service.dart`، `lib/services/prayer_notification_coordinator.dart`.

```mermaid
flowchart LR
    GEO["geolocator<br/>الموقع الحالي"]
    PREFS2["AppPrefs<br/>المذهب · تعديل الدقائق"]
    PSVC["services/prayer_service.dart<br/>adhan_dart · CalculationMethodParameters.egyptian"]
    QIBLA["Qibla.qibla<br/>flutter_compass"]
    PSCR["features/prayer/prayer_screen.dart"]
    NOTIF["notification_service · prayer_notification_coordinator<br/>flutter_local_notifications + timezone"]
    TZ["services/device_timezone.dart"]

    GEO --> PSVC
    PREFS2 --> PSVC
    PSVC --> PSCR
    PSVC --> QIBLA
    QIBLA --> PSCR
    PSVC --> NOTIF
    TZ --> NOTIF
    NOTIF --> PSCR

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    class GEO,PREFS2,PSVC,QIBLA,PSCR,NOTIF,TZ active
```

- الحساب محلي بالكامل؛ لا شبكة لمواقيت الصلاة.
- عند غياب الحساس تعرض الواجهة الدرجة المحسوبة نصيًا بدل بوصلة مزيّفة.

### 5.6 الفلك (محرك Astronomia + maadelat + kiahk)

المسارات الفعلية: `lib/features/astronomy/engine/`، `lib/astronomy/{domain,data,services,presentation}/`، `packages/maadelat`، `assets/astronomy/`.

```mermaid
flowchart LR
    subgraph ENGINE["محرك الحساب - lib/features/astronomy/engine"]
        ASTRO["astronomia 1.1.1<br/>Meeus"]
        MAAD["maadelat<br/>packages/maadelat"]
        KIAHK["kiahk<br/>التقويم القبطي"]
    end

    subgraph DATA2["البيانات - lib/astronomy/data"]
        CATALOG["NASA event catalog<br/>لقطة مراجعة"]
        STORE3["astro_store<br/>SQLite"]
        HORIZONS["horizons_client"]
        HERITAGE["egyptian_heritage_catalog"]
    end

    subgraph DOMAIN["النطاق - lib/astronomy/domain"]
        SKYCALC["sky_calculator.dart"]
        ASTIME["astro_time.dart"]
        VIS["visibility.dart"]
    end

    subgraph PRES["العرض - lib/astronomy/presentation و lib/features/astronomy"]
        HUB["astronomy_hub_screen"]
        PLANET["planetarium/"]
        YEAR["astronomy_year_screen"]
        BIRTH["birth_sky_screen"]
        EDU["education_screen"]
    end

    NOTS["astronomy/services<br/>planner · scheduler"]
    ASSETS2["assets/astronomy<br/>IAU · NOTICE"]

    ASTRO --> SKYCALC
    MAAD --> SKYCALC
    KIAHK --> SKYCALC
    CATALOG --> SKYCALC
    HORIZONS -.->|"اختياري"| SKYCALC
    SKYCALC --> ASTIME
    SKYCALC --> VIS
    ASTIME --> HUB
    VIS --> HUB
    HUB --> PLANET
    HUB --> YEAR
    HUB --> BIRTH
    HUB --> EDU
    SKYCALC --> STORE3
    HERITAGE --> EDU
    HUB --> NOTS
    ASSETS2 --> PLANET

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    classDef future fill:#FFF8E1,stroke:#F9A825,color:#5D4037,stroke-dasharray: 4 3
    class ASTRO,MAAD,KIAHK,CATALOG,STORE3,SKYCALC,ASTIME,VIS,HUB,PLANET,YEAR,BIRTH,EDU,NOTS,ASSETS2 active
    class HORIZONS future
```

- `astro_time.dart` و`sky_calculator.dart` يحسبان محليًا؛ غياب وقت شروق/غروب يعني «لا يحدث في هذا التاريخ» لا صفرًا ولا تقديرًا.
- لقطة NASA مثبتة بمراجعة بشرية، ولا يُخترع وقت ليوم مجهول الدقة.

### 5.7 الذكاء الاصطناعي والمسارات التجريبية/المستقبلية

> المهم: **لا يوجد مكوّن ذكاء اصطناعي في `lib/` حاليًا.** أُزيلت ميزة الأسئلة في مرحلة سابقة (انظر README: «AI removal & 6-tab navigation — ✅ Completed»). ما يلي يوضّح ما هو موجود وما هو موثّق فقط.

```mermaid
flowchart TD
    subgraph NOW["الوضع الفعلي في الكود"]
        NOAI["لا يوجد AiService<br/>lib/services/ai_service.dart · lib/services/ai/ غير موجودين"]
    end

    subgraph DOCSONLY["موثّق فقط - لا كود في شجرة العمل"]
        WORKER["Cloudflare Worker<br/>server/cloudflare-worker"]
        MODES["أوضاع ask · refs · astronomy"]
        FBLOGIC["Firebase AI Logic<br/>مسار بديل اختياري موثّق"]
        ENVVAR["NOOR_AI_ENDPOINT<br/>.env.example و PROJECT_INDEX"]
    end

    subgraph EXPERIMENT["تجريبي محلي - مستبعد من Git"]
        GENKIT["server/genkit<br/>index.mjs · provision-ailogic.cjs<br/>.git/info/exclude"]
    end

    subgraph SEPARATE["مكوّن مستقل مرفوع"]
        RAGW["server/rag-worker<br/>Vectorize + Workers AI"]
    end

    NOAI -.->|"إن أُعيدت الميزة مستقبلًا"| WORKER
    WORKER --> MODES
    FBLOGIC -.-> MODES
    ENVVAR -.-> WORKER
    GENKIT -.->|"تجربة محلية فقط"| WORKER

    classDef frozen fill:#ECEFF1,stroke:#78909C,color:#37474F,stroke-dasharray: 4 3
    classDef future fill:#FFF8E1,stroke:#F9A825,color:#5D4037,stroke-dasharray: 4 3
    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    class NOAI frozen
    class WORKER,MODES,FBLOGIC,ENVVAR,GENKIT future
    class RAGW active
```

- `server/cloudflare-worker` المذكور في الوثائق **غير موجود** في شجرة العمل هذه؛ الموجود فقط `server/genkit` (مستبعد محليًا) و`server/rag-worker` (مرفوع ومستقل).
- Firebase المستخدم فعليًا في التطبيق: Crashlytics وRemote Config وAuth/Firestore (`lib/services/remote_config_service.dart` و`user_sync_service.dart`)، وليس Firebase AI Logic.
- لا يُخزَّن أي سر مزوّد داخل التطبيق؛ `.env.example` توثيق فقط.

### 5.8 المصادر والإسناد (شاشة التراخيص والوثائق)

المسارات الفعلية: `lib/features/settings/sources_screen.dart` (`AppSourcesScreen`)، `lib/astronomy/presentation/astronomy_sources_screen.dart`، `THIRD_PARTY_NOTICES.md`، `docs/DATA_SOURCES.md`، `assets/fonts/FONTS_LICENSE.md`.

```mermaid
flowchart LR
    SETTINGS2["الإعدادات"] --> SRC["AppSourcesScreen<br/>features/settings/sources_screen.dart"]
    SRC --> FONTS["assets/fonts/FONTS_LICENSE.md<br/>Tajawal · Amiri Quran"]
    SRC --> QENC2["QuranEnc.com<br/>العنوان · الإصدار · المترجم"]
    SRC --> HENC2["HadeethEnc.com"]
    SRC --> IH["IslamHouse.com"]
    SRC --> POLICY["ملخص شروط الاستخدام والنسبة"]
    SRC --> ASTSRC["AstronomySourcesScreen<br/>مصادر الفلك"]
    POLICY -.-> NOTICES2["THIRD_PARTY_NOTICES.md"]
    NOTICES2 -.-> DS2["docs/DATA_SOURCES.md"]

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    class SETTINGS2,SRC,FONTS,QENC2,HENC2,IH,POLICY,ASTSRC,NOTICES2,DS2 active
```

### 5.9 قاعدة البيانات SQLite v3

المسار الفعلي: `lib/core/db.dart` (`AppDatabase`, `version: 3`). الترقية من الإصدار 2 تنشئ جداول QuranEnc بـ`CREATE TABLE IF NOT EXISTS` فلا تُفقد قاعدة قديمة.

```mermaid
flowchart TB
    subgraph ACTIVE_TABLES["مستخدَمة حاليًا"]
        T1["surahs"]
        T2["ayahs<br/>search_text"]
        T3["downloads"]
        T4["favorites"]
        T5["kv"]
        T6["download_diagnostics"]
        T7["quran_translations<br/>الإصدار 3 - بيانات QuranEnc"]
        T8["quran_translation_ayahs<br/>الإصدار 3 - النص و search_text"]
    end

    subgraph LEGACY_TABLES["بيانات تاريخية - لا تقرأها الواجهة الجديدة"]
        L1["hadiths"]
        L2["hadith_books"]
        L3["hadith_collections"]
        L4["hadith_sources"]
    end

    T7 -->|"translation_key"| T8

    classDef active fill:#E8F5E9,stroke:#2E7D32,color:#1B5E20
    classDef frozen fill:#ECEFF1,stroke:#78909C,color:#37474F,stroke-dasharray: 4 3
    class T1,T2,T3,T4,T5,T6,T7,T8 active
    class L1,L2,L3,L4 frozen
```

## 6. حالة المكوّنات (نشط / مجمّد / مستقبلي)

| المكوّن | المسار الفعلي | الحالة |
|---|---|---|
| المصحف العثماني + ترجمة `en.sahih` السابقة | `assets/data/quran/quran_uthmani.json` · `assets/quran/quran-en-sahih.json` | نشط |
| التفسير الميسر | `assets/data/quran/tafsir_muyassar.json` | نشط |
| ترجمة QuranEnc `english_saheeh` v1.1.2 | `assets/data/quran/quranenc_english_saheeh.json` · `lib/core/quranenc_models.dart` | نشط |
| جداول QuranEnc في SQLite (الإصدار 3) | `lib/core/db.dart`: `quran_translations` · `quran_translation_ayahs` | نشط |
| بطاقة الترجمة | `lib/features/quran/quran_enc_card.dart` | نشط |
| أرشيف HadeethEnc المحلي | `assets/data/hadith/{ar,en}/hadeethenc.json` · `lib/hadith/` | نشط — `kLocalHadithArchiveEnabled = true` |
| مستورد HadeethEnc | `scripts/import_hadeethenc.py` | نشط يدويًا (dry-run افتراضيًا) |
| عينة البخاري القديمة | `assets/data/hadith/{ar,en}/bukhari.json` | مجمّدة ومخفية — `chapterCount = 0` |
| مسار `fawazahmed0/hadith-api` عبر CDN | كان `lib/services/hadith_service.dart` | أُوقف وحُذف |
| جداول الحديث القديمة | `lib/core/db.dart`: `hadiths` · `hadith_books` | بيانات تاريخية لا تقرأها الواجهة الجديدة |
| `AiService` / طبقة الذكاء | `lib/services/ai_service.dart` · `lib/services/ai/` | غير موجودة |
| Cloudflare Worker للأسئلة | `server/cloudflare-worker` | غير موجود في شجرة العمل (موثّق فقط) |
| تجربة Genkit | `server/genkit` | تجريبية محلية مستبعدة عبر `.git/info/exclude` |
| Firebase AI Logic | `docs/` فقط | مسار مستقبلي موثّق |
| RAG Worker | `server/rag-worker` | مكوّن مستقل مرفوع |
| Firebase في التطبيق | `remote_config_service.dart` · `user_sync_service.dart` | نشط اختياري |
| الصوت (just_audio · audio_service · audio_session) | `lib/services/audio_handler.dart` | نشط |
| التنزيلات (Dio · WakelockPlus) | `lib/services/download_service.dart` · `lib/storage/` | داخل عملية التطبيق (foreground)؛ بلا ضمان بعد force-stop/قيود OS |
| المواقيت والقبلة | `lib/services/prayer_service.dart` · `adhan_dart` · `geolocator` | نشط |
| الفلك | `lib/features/astronomy/engine/` · `lib/astronomy/` · `astronomia 1.1.1` | نشط |

## 7. تصحيحات على أوصاف قديمة

هذه النقاط تختلف عمّا قد تذكره أوصاف أو وثائق أقدم، وقد صُحّحت هنا بعد فحص الكود:

1. **`kLocalHadithArchiveEnabled` = `true` حاليًا** في `lib/hadith/data/hadith_repository_impl.dart` (وليس `false`). فُعّل بعد مطابقة عيّنة عشوائية من أحاديث HadeethEnc مع المصدر الرسمي.
2. **تبويب الحديث لا يعتمد على `HadithService` الخاص بـ CDN**؛ تلك الخدمة حُذفت مع `HadithBookDef` و`kHadithBooks`. التبويب يستخدم `lib/hadith/services/hadith_service.dart` فوق الأرشيف المحلي.
3. **لا يوجد `AiService`** ولا `lib/services/ai/`؛ ميزة الذكاء أُزيلت من التطبيق. `server/cloudflare-worker` غير موجود في شجرة العمل، و`server/genkit` تجربة محلية مستبعدة من Git، و`server/rag-worker` مكوّن RAG مستقل مرفوع.
4. **محرك الفلك** هو `astronomia 1.1.1` مع `maadelat` و`kiahk`، وليس حزمة باسم `astronomy`.
5. **`background_downloader` و`WorkManager` غير مستخدمين**؛ التنزيل عبر Dio متسلسل داخل عملية التطبيق مع `WakelockPlus`. الحدود: Android/iOS قد يقتلان العملية بالخلفية/force-stop؛ Desktop يعتمد على بقاء العملية. عند الإقلاع تُعاد مطابقة DB↔disk ويستأنف الطابور بدون تكرار.
6. `docs/ARCHITECTURE.md` وثيقة تفصيلية منفصلة، وقد تحتوي بعض الأوصاف الأقدم (مثل صف الحديث القديم)؛ خريطة هذا الملف تعكس الكود الحالي.

## 8. مراجع

- `PROJECT_INDEX.md` — فهرس الوحدات والمسارات.
- `docs/DATA_SOURCES.md` — مصادر البيانات وقيودها التقنية.
- `THIRD_PARTY_NOTICES.md` — شروط استخدام المحتوى الإسلامي والنسبة.
- `docs/ASTRONOMY.md` · `docs/AUDIO.md` · `docs/SECURITY_AND_PRIVACY.md` · `docs/CONTENT_RULES.md`.

