---
name: Noor Release Build
description: "أوامر الفحص والبناء والتوقيع لإصدارات نور على Windows (noor.exe) وAndroid (app-release.apk) باستخدام JDK 25 وapksigner. استخدمها عند التحقق قبل الرفع أو إنتاج نسخة إصدار."
---

# فحص وبناء إصدارات نور

بيئة التطوير المرجعية على Windows:
- Flutter: `C:\src\flutter350\bin\flutter.bat` (وDart: `C:\src\flutter350\bin\dart.bat`)
- JDK 25: `%JAVA_HOME%` = `C:\Program Files\Android\Android Studio\jbr` (`openjdk 25.0.3`)
- Android SDK: `C:\Users\nader\AppData\Local\Android\sdk`، وbuild-tools المتاحة `34.0.0` / `35.0.0` / `36.0.0`.

استخدم PowerShell، وتجنّب ربط الأوامر بـ `&&` (استخدم `;` أو أسطرًا منفصلة).

## 1) بوابة ما قبل الرفع (إلزامية)

```powershell
C:\src\flutter350\bin\dart.bat format lib test
C:\src\flutter350\bin\flutter.bat analyze
C:\src\flutter350\bin\flutter.bat test
git status --short
```

- `flutter analyze` يجب أن ينتهي بـ `No issues found!`.
- `flutter test` يجب أن تنجح كل الاختبارات بلا فشل.
- `git status --short` يجب أن يكون نظيفًا بعد الالتزام (لا ملفات بناء أو JSON خام مستبعد أو أسرار).
- لا تدفع إذا بقي أي فشل أو تعديل غير ملتزم به.

## 2) بناء Windows Desktop (`noor.exe`)

```powershell
Get-Process noor -ErrorAction SilentlyContinue | Stop-Process -Force
C:\src\flutter350\bin\flutter.bat build windows --release
Get-Item build\windows\x64\runner\Release\noor.exe |
  Select-Object FullName, Length, LastWriteTime
```

- أوقف أي نسخة تعمل من `noor.exe` قبل البناء وإلا فشل نسخ الملف.
- الناتج: `build\windows\x64\runner\Release\noor.exe` مع `data\app.so` و`data\flutter_assets\` محدّثين.
- توقيع Windows غير مُفعّل افتراضيًا في هذا المشروع؛ لا تدّع وجود توقيع Authenticode إلا إذا نُفّذ فعليًا.
- بعد البناء شغّل التطبيق وتأكد بصريًا من التعديلات على نافذة عريضة (≈1366x768).

## 3) بناء Android (`app-release.apk`) وتوقيعه

### قراءة إعداد التوقيع

- التوقيع يُقرأ من `android/key.properties` (مستبعد من Git — لا تطبع محتواه ولا تلتزم به).
- عند وجود الملف يستخدم Gradle `signingConfigs.release` (متجر مفاتيح `storeFile`، الاسم المستعار `keyAlias`)؛ إن غاب يسقط البناء إلى توقيع debug مؤقتًا.
- لا تعرض كلمات المرور أو المفاتيح في السجلات أو الردود.

### البناء

```powershell
C:\src\flutter350\bin\flutter.bat build apk --release --dart-define=NOOR_AI_ENDPOINT=https://noor-ai-proxy.nader-adel7777.workers.dev/ask
Get-Item build\app\outputs\flutter-apk\app-release.apk |
  Select-Object FullName, Length, LastWriteTime
```

- تأكد أن `JAVA_HOME` يشير إلى JDK 25 (أو JDK المتوافق مع Gradle) قبل البناء؛ `java -version` يجب أن يعمل.
- لا تضع أي مفاتيح API داخل التطبيق؛ مرّر فقط عنوان Worker العام عبر `--dart-define` عند الحاجة.
- الناتج: `build\app\outputs\flutter-apk\app-release.apk`.

### التحقق من التوقيع باستخدام `apksigner`

```powershell
$bt = "$env:LOCALAPPDATA\Android\sdk\build-tools\36.0.0"
if (-not (Test-Path "$bt\apksigner.bat")) {
  $bt = (Get-ChildItem "$env:LOCALAPPDATA\Android\sdk\build-tools" |
    Sort-Object Name -Descending | Select-Object -First 1).FullName
}
& "$bt\apksigner.bat" verify --verbose --print-certs `
  build\app\outputs\flutter-apk\app-release.apk
```

- يجب أن تظهر `Verifies` و`Verified using v2/v3 scheme` (حسب الإعداد) دون أخطاء.
- تحقق من أن الشهادة المطبوعة تطابق بصمة متجر المفاتيح المتوقع دون كشف كلمات المرور.
- إن كان الملف موقّعًا بمفتاح debug فقط فاعلم أن ذلك ليس توقيع نشر صالحًا للمتاجر.

## 4) iOS

- لا يمكن بناء/اختبار iOS على Windows. لا تدّع نجاح بناء iOS دون macOS + Xcode + جهاز/محاكي فعلي؛ وثّق ذلك كقيد متبقٍ.

## 5) بعد البناء والالتزام

- أضف فقط الملفات المصدرية والاختبارات المطلوبة إلى Git، ثم التزم برسالة واضحة وادفع إلى `origin/main`.
- لا تضف `build/` أو ملفات `.env` أو `android/key.properties` أو ملفات JSON الخام المستبعدة في `.gitignore`.
- قدّم ملخصًا: الملفات المعدلة، الأوامر المنفذة، نتيجة `analyze`/`test`، مسار `noor.exe` و`app-release.apk`، وأي قيود لم تُختبر فعليًا.
