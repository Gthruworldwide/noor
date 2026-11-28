# maadelat

`maadelat` («معادلـات») هو حزمة Dart خالصة توحّد سجل المعادلات القابل للقراءة آليًا مع أدوات فلكية وهندسة قبلية ومساعدات للتقويم المدني المصري القديم. كل معادلة مسجّلة مرتبطة بدالة Dart حتمية حقيقية، وكل نتيجة تحمل مرجعها ودقتها المتوقعة وحالتها (`verified` أو `experimental`).

## لماذا هذا الاسم؟

فُحص اسم `maadelat` على pub.dev في 2026-11-28 عبر `https://pub.dev/api/packages/maadelat` وأعاد HTTP 404، أي أن الاسم متاح. الخطة السابقة حول حزمة `sothis` أُلغيت؛ لا توجد حزمة `sothis` داخل هذا المستودع، وهذه الحزمة هي الوحدة الوحيدة لهذا الغرض.

## الحدود والاعتماديات

- اعتمادية التشغيل الوحيدة هي `astronomia: ^1.1.1` (التحقق جرى بالإصدار 1.1.1)، وتُستورد وحداتها العامة فقط (`package:astronomia/<module>.dart`)؛ لا يوجد أي استيراد لـ `astronomia/src`.
- لا تُعاد هنا حسابات مواقيت الصلاة (`adhan_dart` في التطبيق) ولا التحويل القبطي (`kiahk` في التطبيق فقط).
- لا تنشر الحزمة تنجيمًا ولا تفسيرًا شخصيًا؛ الكوكبات IAU تُعرض بأسمائها فقط، والنتائج التاريخية موسومة `تقدير نموذجي حسب المعاملات`.
- نواة `package:maadelat/numerics.dart` بلا أي اعتمادية، وتُصدَّر قبل `astronomy`/`egypt`: جذور bisection/Newton/Brent، RK4 وDormand–Prince، Leapfrog/Yoshida مع قياس انحراف الطاقة، استيفاء Lagrange/Chebyshev/spline، مربّعات صغرى وFourier، وانتشار عدم يقين حتمي.

## استخدام سريع

```dart
import 'package:maadelat/maadelat.dart';

void main() {
  final bearing = qiblaBearingDeg(30.0444, 31.2357); // ~136°
  final rows = FormulaRegistry.instance.search('قبلة');
  final calendar = EgyptianCivilCalendar.censorinus();
  final date = calendar.fromJd(censorinus139Epoch.julianDay); // 1-1-1
  print(bearing);
  print(rows.map((formula) => formula.id).toList());
  print(date.toJson());
}
```

مثال قابل للتشغيل موجود في `example/maadelat_example.dart`.

## السجل المولّد

`FORMULAS.md` و`formulas.json` ملفان مولّدان آليًا؛ لا يُحرّران يدويًا. لتوليدهما:

```sh
dart run maadelat:export
dart run maadelat:export --check
```

يعتمد العامل الموجود في `server/cloudflare-worker/` على `formulas.json` لبناء قائمة أدوات النموذج، ثم ينفّذ كل أداة بكود حتمي؛ الأرقام المعروضة تأتي دائمًا من حمولة نتيجة الحساب لا من نص النموذج. الصفوف الـ13 تشمل 10 موثَّقة و3 تجريبية؛ الأدوات والاستعلامات تُشتق من الموثَّقة فقط.

مقترحات التقريب تُقدَّم في ملفات تطوير منفصلة تحت `dev/proposals/` ولا تُقرأ وقت التشغيل:

```sh
dart run maadelat:review_proposals
dart run maadelat:review_proposals --check
```

يختبر البوابة المدى الصالح كاملًا بنقاط ملاءمة ونقاط تحقّق منفصلة مقابل مرجع عالي الدقة، ولا يرفع المقترح إلى `verified` إلا إذا كان الخطأ الأقصى أقل من الحد المعلن. النتائج محفوظة في `tool/review_report.json` و`lib/src/approved_proposals.dart`؛ المقترحات الفاشلة تبقى `experimental` ولا تصل إلى العامل أو التطبيق.

## التحقق

```sh
dart format .
dart analyze
dart test
dart run maadelat:export --check
dart run maadelat:review_proposals --check
dart pub publish --dry-run
```

تغطي الاختبارات سجل المعادلات، البحث العربي/الإنجليزي، شرط «كل معادلة `verified` لها `error_bound` واختبار يشير إلى معرّفها»، حداثة الملفين المولّدين، الأوضاع الهندسية، التقويم المصري، قوس الرؤية المتغير للشعرى، القبلة، ولقطة `astronomy-engine` للسنوات 1900–2100 بتحمل 1/60° و120 ثانية دون تخفيف. كما تختبر نواة الأرقام جذورها وحالات حدودها، وتقارن كبلر لـ`e = 0..0.99` بمرجع 20 رقمًا، وتتحقق من حفظ الطاقة والزخم الزاوي على 100 وحدة زمنية.

## حالة النشر

لم يُنفَّذ نشر حقيقي على pub.dev. حقول `repository` و`issue_tracker` ما زالت تنتظر رابطًا عامًا موثّقًا يقدّمه صاحب المشروع؛ لذلك يُتوقع تحذير واحد في `dart pub publish --dry-run`. لم يُختلق رابط بديل.

## التراخيص

اطّلع على `LICENSE` و`THIRD_PARTY_NOTICES.md` لإسناد `astronomia` وبيانات حدود IAU.
