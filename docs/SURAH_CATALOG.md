# كتالوج أسماء السور

- الملف `assets/quran/surah_catalog.json` يحتوي أسماء السور الـ114 وعدد آياتها
  ونوع النزول، مع حقول `source` و`edition` و`generatedAtUtc` و`sourceFileDateUtc`.
- المصدر هو نفسه مصدر نص المصحف: `https://api.alquran.cloud/v1/quran/quran-uthmani`.
  الاسم وعدد الآيات يُؤخذان من الرد الخام كما هما؛ عدد الآيات يُشتق من طول
  مصفوفة `ayahs` عندما لا يرسل المصدر حقل `numberOfAyahs`.
- السكربت `scripts/generate_surah_catalog.ps1` يولّد الملف ونسخة Dart
  `lib/core/surah_names.dart` في نفس الوقت، ويرفض أي رد ليس 114 سورة أو لا يحتوي
  6236 آية. للتحديث من الشبكة: `powershell -ExecutionPolicy Bypass -File .\scripts\generate_surah_catalog.ps1 -RefreshSource`.
- لا تُكتب أسماء السور يدويًا، ولا يُعرض أبدًا «سورة رقم N» كبديل. إذا خرج رقم
  عن النطاق 1..114 تُعرض عبارة عامة «اسم السورة غير متاح».
- الكتالوج بيانات وصفية فقط؛ النص القرآني في `assets/quran/quran-uthmani.json`
  يُخزَّن ويُعرض حرفيًا كما وصل، ولا يلمسه السكربت عند التوليد العادي.
- قائمة السور تظهر من الكتالوج حتى لو فشلت مزامنة النص أو لم تكن الشبكة متاحة،
  مع شريط بسيط لإعادة المحاولة.
