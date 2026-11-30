# OPENCODE_TASK.md — المهمة الرئيسية لمشروع «نور»

> هذا الملف هو المرجع الوحيد لأي وكيل (OpenCode) يعمل على المشروع. اقرأه كاملًا، مع `AGENTS.md` و`README.md` وكل ملفات `docs/`، قبل تعديل أي ملف.

## 1) المطالبة الرئيسية (Master Prompt)

```text
أنت تعمل على تطبيق Flutter عربي اسمه «نور» في المجلد D:\NOR.
الهدف: صيانة/إكمال تطبيق إسلامي يعمل على Android و iOS من codebase واحد، ويوفّر:
(1) مواقيت الصلاة والقبلة، (2) مصحفًا كاملًا للقراءة، (3) استماعًا لأعلى 5 قرّاء مصريين مع تنزيل كامل للمصحف لكل قارئ للعمل بدون إنترنت،
(4) أحاديث من مصادرها كما وردت، (5) بحثًا شاملًا، (6) إجابات Gemini للمعلومات العامة فقط عبر Cloudflare Worker.

قواعد غير قابلة للكسر:
- لا تكتب ولا تختلق ولا تُترجم أي آية أو حديث أو إسناد أو درجة. كل نص ديني يأتي من المصدر المذكور في هذا الملف ويُحفظ حرفيًا.
- الذكاء الاصطناعي يُستخدم فقط: أ) شرح معلومات عامة، ب) إرجاع مراجع يتحقق التطبيق من وجودها محليًا قبل عرضها.
- كل إجابة «اسأل» تعرض دائمًا: «هذه معلومات عامة وليست فتوى، وللحالات الخاصة راجع دار الإفتاء المصرية أو عالمًا مؤهلًا.»
- لا يوجد مفتاح Gemini داخل Flutter. المفتاح وترويسة `x-goog-api-key` على Cloudflare Worker فقط. التطبيق يعرف فقط NOOR_AI_ENDPOINT (غير حساس).
- المزوّدون المُثبَّتون على الخادم بالترتيب: Gemini `gemini-3.5-flash-lite`، Workers AI `@cf/zai-org/glm-4.7-flash`، ثم Anthropic اختياري `claude-haiku-5-5` في `server/cloudflare-worker/src/env.ts`. لا تُرسل أي ترويسة مفتاح من Flutter.
- المشروع يستهدف Flutter 3.50+ / Dart 3.14+، وكل استيرادات Material تستخدم package:material_ui/material_ui.dart.
- المواقيت عبر adhan_dart 2.0.2 بطريقة CalculationMethodParameters.egyptian()، مع إعداد مذهب العصر وتعديلات الدقائق.
- الواجهة عربية RTL، Material 3، أهداف لمس ≥ 48dp، ألوان هادئة، وضع ليلي، شريط بحث ثابت أعلى التطبيق، وتبويبات سفلية: المواقيت، المصحف، الاستماع، الأحاديث، اسأل.
- بعد أي تعديل شغّل: flutter pub get، dart format .، flutter analyze، flutter test. لا تُسلّم كودًا فيه warnings أو errors.
```

## 2) حقائق المشروع

| العنصر | القيمة |
|---|---|
| جذر المشروع | `D:\NOR` |
| اسم الحزمة | `noor` |
| Android applicationId | `com.noorapp.noor` |
| الحد الأدنى Android | SDK 24 |
| Flutter / Dart | `>=3.50.0` / `^3.14.0` |
| Material | `package:material_ui/material_ui.dart` (Flutter 3.50+) |
| المواقيت | `adhan_dart 2.0.2` — طريقة مصرية + الشافعي/الحنفي + تعديلات الدقائق |
| الإصدار | `1.0.0+1` |
| اللغة/الاتجاه | `ar`، RTL ثابت عبر `MaterialApp.builder` في `app.dart` |
| قاعدة البيانات | `noor.db` داخل `getApplicationDocumentsDirectory` عبر sqflite |
| الإعدادات | `shared_preferences` فقط (بدون أسرار) |
| الخادم الوسيط | `server/cloudflare-worker/` — يحتفظ بـ `GEMINI_API_KEY` |
| حالة التحميل/الصوت | خدمات في `lib/services/`، لا حزمة DI خارجية (`lib/core/di.dart`) |

## 3) خريطة الملفات

### `lib/core/` — الأساسيات
| الملف | المسؤولية |
|---|---|
| `constants.dart` | كل الروابط، تعريفات كتب الأحاديث، بذور أسماء القرّاء، مفاتيح الصلوات، `aiEndpoint`، `askDisclaimer`. |
| `models.dart` | `Surah`, `Ayah`, `Moshaf`, `Reciter`, `Hadith`, `DownloadItem`, `SearchHit` + enums. |
| `api.dart` | عميل HTTP واحد: `getJson`, `streamBytes`, `contentLength` (HEAD), `aiRequest`, `hasInternet`. يترجم الأخطاء إلى `AppFailure` عربية. |
| `db.dart` | مخطط sqflite + كل الاستعلامات (بحث، تحميلات، مفضلة، kv). |
| `prefs.dart` | إعدادات غير حسّاسة: الوضع الليلي، الواي فاي، حجم الخط، آخر موضع/قارئ/مصحف/إحداثيات، التنبيهات، `ai_endpoint`، مذهب العصر، تعديلات الدقائق. |
| `arabic.dart` | تطبيع عربي للبحث مع خريطة فهارس للتظليل. **لا يعدّل النص الأصلي أبدًا.** |
| `theme.dart` | ثيم Material 3 هادئ + `quranTextStyle` بخط AmiriQuran. |
| `failures.dart` | رسائل الخطأ العربية، منها `MissingEndpointFailure`. |
| `di.dart` | إنشاء الخدمات، `prayerSettingsRevision`، و`initServices()` الذي يحمل إعدادات المواقيت ويبدأ التنزيلات والصوت. |

### `lib/services/` — المنطق
| الملف | المسؤولية |
|---|---|
| `prayer_service.dart` | `adhan_dart` بطريقة مصرية، تحويل UTC→محلي، مذهب/تعديلات قابلة للضبط، تحديد الموقع + تخزينه، زاوية القبلة، الصلاة القادمة عبر اليوم والغد (مع حقن الوقت للاختبار). |
| `notification_service.dart` | إشعارات الأذان المحلية (`zonedSchedule`)، بدون خادم. |
| `quran_service.dart` | جلب `quran-uthmani` والتحقق من 114 سورة قبل التخزين. |
| `hadith_service.dart` | التحقق من `editions.json`، تنزيل إصدار عربي، حفظ الحديث كما هو مع `grades`. |
| `search_service.dart` | بحث محلي + بحث بالمعنى عبر مراجع الخادم الوسيط المُتحقَّق منها محليًا. |
| `ai_service.dart` | `ask` و`meaningRefs` عبر `NOOR_AI_ENDPOINT`. لا مفاتيح ولا نصوص دينية في الطلبات. |
| `download_service.dart` | طابور Dart HTTP متسلسل مع `WakelockPlus`: HEAD، Wi‑Fi فقط، استئناف `Range` من `.part`/إلغاء/إعادة محاولة، واستعادة الحالة عند الإقلاع. لا يعمل في الخلفية بعد تعليق التطبيق. |
| `audio_handler.dart` | `audio_service` + `just_audio` للتشغيل في الخلفية وشاشة القفل، يُفضّل الملف المحلي. |

### `lib/features/` — الواجهة
| الملف | المسؤولية |
|---|---|
| `shell.dart` | AppBar + شريط بحث ثابت + `IndexedStack` + `NavigationBar` بخمسة تبويبات. |
| `prayer/prayer_screen.dart` | عدّاد الصلاة القادمة عبر `ValueNotifier` (لا يعيد بناء الشاشة كل ثانية)، قائمة المواقيت، بوصلة القبلة، مفاتيح التنبيه. |
| `quran/quran_screen.dart` | قائمة السور + قارئ السورة مع تكبير الخط، حفظ الموضع، والانتقال إلى آية. |
| `audio/audio_screen.dart` | اختيار القارئ/الرواية، تحميل المصحف، شاشة التحميلات، مشغّل بالتحكّم الكامل. |
| `hadith/hadith_screen.dart` | قائمة الكتب، تنزيل الكتاب، تصفح الأحاديث، نسخ/مشاركة/مفضلة. |
| `search/search_view.dart` | نتائج مصنّفة، تظليل، ترقيم صفحات، زر البحث بالمعنى. |
| `ask/ask_screen.dart` | سؤال عبر Worker + بطاقة التنبيه الثابتة، ورسالة إعداد إن لم يُضبط العنوان. |
| `settings/settings_screen.dart` | عنوان الخدمة، مذهب العصر، تعديلات الدقائق، الوضع الليلي، الواي فاي، حالة التخزين. |
| `../widgets/common.dart` | `LoadingView`, `ErrorView`, `EmptyView`, `SectionTitle`. |

### `lib/astronomy/` — ميزة الفلك المستقلة
| المسار | المسؤولية |
|---|---|
| `models/sky_models.dart`, `models/education_models.dart` | نماذج الأجرام والأحداث واللقطة ووسوم التصانيف؛ منع الحقول التفسيرية والادعاءات غير الموثّقة دون وسم. |
| `domain/astro_time.dart`, `domain/sky_calculator.dart`, `domain/visibility.dart` | تحويل UTC/JD/ΔT، حسابات Meeus المحلية، وتقييم رصد محافظ. |
| `data/nasa_event_catalog.dart`, `data/horizons_client.dart`, `data/astro_store.dart`, `data/astronomy_repository.dart`, `data/education_content.dart` | لقطة أحداث ناسا المراجعة، تحقق Horizons الاختياري، تخزين SQLite/ذاكرة، واجهة موحّدة، ومادة تعليمية مراجعة. |
| `services/astronomy_location.dart`, `astronomy_notification_*.dart` | الموقع المحفوظ أو تقريب القاهرة المُعلَن، تخطيط وجدولة إشعارات محلية بقنوات ومعرّفات منفصلة عن الأذان. |
| `presentation/` | بوابة الفلك، لوحة اليوم، سماء الميلاد، التعليم، الإشعارات، بطاقة الحدث، وخريطة السماء التفاعلية (RTL/48dp). |

المدخل من `settings/settings_screen.dart`؛ التبويبات الخمسة في `shell.dart` لم تتغير. التفاصيل: [`docs/ASTRONOMY.md`](docs/ASTRONOMY.md).

### أخرى
`lib/main.dart`، `lib/app.dart` (MaterialApp + RTL + جسر توافق Material)، `assets/fonts/AmiriQuran-Regular.ttf`،
`server/cloudflare-worker/`، `docs/`، `scripts/verify.ps1`، `android/`, `ios/`.

## 4) عقود البيانات (مُتحقَّق منها في 2026-11-27)

### القرّاء — `https://www.mp3quran.net/api/v3/reciters?language=ar`
- رابط السورة = `server` + رقم السورة بثلاث خانات + `.mp3`، فقط إذا كان الرقم داخل `surah_list`.
- لا تعتمد على الـ ID: طابق بالاسم عبر `kReciterSeeds`.
- حفص = `rewaya_id == 1` أو الاسم يحتوي «حفص»؛ المرتل = الاسم يحتوي «مرتل».

### المصحف — `https://api.alquran.cloud/v1/quran/quran-uthmani`
- تحقق من `code/status` و114 سورة قبل التخزين. النص يُحفظ كما هو؛ النسخة المطّبعة تُخزَّن في `search_text` للبحث فقط.

### الأحاديث — `https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1`
- `editions.json` أولًا؛ الإصدارات العربية `ara-*`.
- ملف الإصدار: `/editions/ara-<book>.min.json`.
- `grades` داخل كل حديث؛ `section_id` من `reference.book` واسمه من `metadata.sections`.
- المعلومات المفقودة تُعرض «غير متوفر في بيانات المصدر»، ولا تُستنتج.

### Cloudflare Worker — عقد التطبيق
`POST $NOOR_AI_ENDPOINT` (HTTPS فقط)، JSON:

```json
{"question":"نص السؤال"}
{"question":"وصف المعنى","mode":"refs"}
```

الرد:

```json
{"answer":"...","disclaimer":"هذه معلومات عامة وليست فتوى، ..."}
{"refs":[{"type":"ayah","value":"2:62"},{"type":"hadith","book":"bukhari","number":1}]}
```

- الخادم يضيف `x-goog-api-key` عند مناشدة Gemini بالطراز `gemini-3.5-flash-lite`، ويستخدم ربط `AI` لـ Workers AI، و`x-api-key` لـ Anthropic الاختياري؛ المفاتيح Secrets ولا تظهر في التطبيق أو المستودع.
- الخادم يمنع non-POST، وOrigin غير المسموح، والجسم الأكبر من 12 KB (حتى دون `Content-Length`)، والسؤال الأقل من 5 أو الأطول من 1500 حرفًا بعد طيّ المسافات، ورموز التحكم، و`mode` غير المعروف. يطبّق حدًا لكل IP عبر ربط `RATE_LIMITER` (30 طلبًا/60 ثانية) عند تهيئته، ومهلة 20 ثانية لـ`ask`/`refs` و25 ثانية للفلك، ويعيد `Cache-Control: no-store`، ولا يسجّل نص السؤال ولا يمرّر جسم المزوّد.
- التطبيق يرفض أي مرجع غير موجود فعليًا في SQLite قبل عرضه، ويعرض التنبيه الثابت مع كل إجابة.

## 5) قائمة الاستلام (Acceptance Checklist)

- [x] `flutter pub get` ينجح على Flutter 3.50+ / Dart 3.14+.
- [x] `dart format .` لا يُحدث تغييرًا إضافيًا.
- [x] `flutter analyze` → `No issues found!` (بدون warnings).
- [x] `flutter test` يمرّ (164 اختبارًا: التطبيع، القبلة، مذهب العصر، التعديلات، الانتقال بعد العشاء، RTL وحالات الواجهة، حسابات الفلك، طبقة البيانات، المادة التعليمية، الهوية والاكتشاف، تخطيط الإشعارات وواجهات الفلك).
- [x] `flutter build apk --release` ينتج APK.
- [ ] المصحف يُحمّل ويُخزَّن؛ القراءة والبحث يعملان دون إنترنت بعد أول تنزيل ناجح.
- [ ] خمسة قرّاء يظهرون بالاسم، ورواية حفص هي المختارة عند توفرها.
- [ ] «تحميل المصحف كاملًا» يعرض الحجم أو «الحجم يتحدد أثناء التحميل»، ويُحمّل أثناء فتح التطبيق، ويُظهر التقدّم، ويُوقف/يُستأنف/يُلغى.
- [ ] التشغيل المحلي يعمل مع الإنترنت مقطوع، وشاشة القفل تعمل.
- [ ] كتب الحديث تُحمّل عند الطلب؛ الدرجة تظهر فقط من `grades`.
- [ ] «اسأل» يعمل بعد ضبط `NOOR_AI_ENDPOINT`، ويعرض التنبيه الثابت؛ بدون Endpoint تظهر رسالة إعداد ولا يتعطل باقي التطبيق.
- [ ] البحث بالمعنى لا يعرض نصًا من إنتاج النموذج، والمراجع غير المحلية تُستبعد.
- [ ] مذهب العصر/التعديلات والوضع الليلي والواي فاي تُحفظ بعد إعادة التشغيل.
- [ ] لا مفاتيح أو نصوص دينية مُختلقة في Dart/Android/iOS/Git.
- [x] يُوثَّق ما اختُبر فعليًا على جهاز وما لم يُختبر (iOS يحتاج macOS/Xcode).
- [x] ميزة الفلك لا تضيف تبويبًا سادسًا، ولا تُنتج تفسيرًا شخصيًا، ولا تخترع توقيت حدث ذكر المصدر تاريخه فقط.
- [x] فئات إشعارات الفلك مغلقة افتراضيًا، وجدولتها لا تُلغي تنبيهات الأذان.
- [ ] اختبار جدولة إشعارات الفلك وتسليمها على جهاز حقيقي (لم يُنفَّذ).

### حالة التحقق المحلي (2026-11-28)

- **SDK**: Flutter `3.50.1` / Dart `3.14.0` من نسخة نظيفة في `C:\src\flutter350`. نسخة `C:\src\flutter` القديمة تضررت (commit-graph و refs تالفة) ولم تعد صالحة للترقية؛ لا تستخدمها لهذا المشروع.
- `flutter pub get` → نجح، مع `adhan_dart 2.0.2` و`material_ui 1.11.1` وإزالة `adhan` و`flutter_secure_storage`.
- `dart fix --dry-run --code=migrate_design_widgets` → «Nothing to fix!».
- `dart format .` → 0 ملفات متغيرة في التشغيل الأخير.
- `flutter analyze` → `No issues found!`.
- `flutter test` → 164 اختبارًا ناجحًا (وحدات + واجهة)، منها انتقال العدّاد إلى فجر الغد، مذهب العصر، تعديل الدقائق، اتجاه RTL وأحجام الأزرار، حساسيات الوقت والمناطق الزمنية، مصادر الأحداث، فصل الادعاءات، الهوية والاكتشاف، وتخطيط الإشعارات.
- `flutter build apk --release` → `build\app\outputs\flutter-apk\app-release.apk` بحجم 57.0 MB (آخر بناء release في 2026-11-27، قبل نقل الخادم إلى Gemini).
- Worker: `npm test` (24/24)، `npm run typecheck` و`wrangler deploy --dry-run` نجحت. لم يُنشر Worker ولم يُختبر ضد Gemini فعليًا بعد.
- **لم يُختبر على جهاز**: الأذونات، الإشعارات، التنزيل/الاستئناف، التشغيل دون إنترنت، البوصلة، وبناء iOS (يحتاج macOS/Xcode).

## 6) لا تلمس هذه دون سبب

- `pubspec.yaml`: `connectivity_plus 7.3.1` و`wakelock_plus 1.8.0` مُثبّتان لتعارض `dbus`.
- `android/app/build.gradle.kts`: `minSdk = 24`، `compileSdk = 37`، desugaring.
- `android/settings.gradle.kts`: AGP `9.3.1` وKotlin `2.4.20` — الحد الأدنى لـ Flutter 3.50. لا تُخفضهما.
- `android/gradle/wrapper/gradle-wrapper.properties`: Gradle `9.5.0` (مطلوب مع AGP 9.3.1).
- `android/gradle.properties`: `kotlin.incremental=false` و`execution.strategy=in-process` (المشروع على `D:` وPub Cache على `C:`).
- `server/cloudflare-worker/src/env.ts`: النماذج المذكورة أعلاه مُثبَّتة؛ `GEMINI_API_KEY` و`ANTHROPIC_API_KEY` Secrets على Cloudflare فقط، و`AI` ربط Workers AI بلا قيمة سرية.
- `core/arabic.dart`: لا تعدّل النص الأصلي، فقط النسخة الموازية. لا تُعيد قصّ السند آليًا؛ المصدر لا يوفر حقلًا موثوقًا.
- `services/download_service.dart`: لا تخترع حجمًا عندما يغيب `Content-Length`، ولا تُعلن اكتمال ملف فارغ أو غير موجود.
- `services/prayer_service.dart`: لا تحذف تحويل UTC→محلي ولا منطق اليوم+الغد.

## 7) أمور معروفة / قيود

- iOS لا يضمن استمرار التحميل بعد قتل التطبيق؛ الواجهة توضّح ذلك.
- بناء iOS يتطلب macOS/Xcode أو Codemagic؛ لم يتحقق محليًا على Windows.
- release Android يوقّع بمفتاح debug؛ التوقيع الحقيقي مطلوب قبل النشر.
- Aladhan API موثّق كبديل احتياطي فقط؛ الحساب الحالي محلي بالكامل عبر `adhan_dart`.
- التحقق النهائي على جهاز حقيقي (أذونات، إشعارات، تنزيل/استئناف، تشغيل دون إنترنت، بوصلة) ما زال مطلوبًا ولا يُستبدل بـ analyze/test.

## 8) المرحلة الفلكية — الحالة والمحاذير

نُفّذت على أربع مراحل، وكل مرحلة مرّت بـ `dart format` و`flutter analyze` و`flutter test`:

1. **المرحلة 0**: تثبيت `astronomia 1.1.1`.
2. **المرحلة 1**: نماذج الزمان والمكان والأحداث، وتحويل JD/ΔT، وحسابات Meeus المحلية، وتقييم شروط الرصد.
3. **المرحلة 2**: كتالوج أحداث ناسا المراجع، عميل Horizons الاختياري، تخزين SQLite/ذاكرة، ومستودع موحّد مع اختبارات.
4. **المرحلة 3**: مادة تعليمية مراجعة تفصل «علم مؤكد» و«تفسير تاريخي» و«ادعاء غير موثّق»، مع مصادر HTTPS.
5. **المرحلة 4**: الواجهة العربية RTL (لوحة اليوم، سماء الميلاد، خريطة تفاعلية، التعليم، إشعارات)، وإعدادات/تخطيط/جدولة إشعارات محلية، واختبارات واجهة.

**قيود صريحة**: لقطة أحداث ناسا ثابتة؛ لا تحديث شبكي تلقائي للكتالوج. رؤية الكسوف المحلية ليست محسوبة آليًا. الخريطة إسقاط مبسّط. أوقات الأطوار تقريبية بعد 2010 بسبب ΔT. جدولة التنبيهات لم تُختبر على جهاز. لا توجد أي قراءة تنجيمية أو تنبؤ شخصي، ولا تُرسل بيانات الميلاد أو الإحداثيات إلى أي خادم. راجع `docs/ASTRONOMY.md`.
