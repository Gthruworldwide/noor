/// محتوى تعليمي مُراجع: حقائق فلكية حديثة، وتفسيرات تاريخية، وادعاءات غير
/// موثّقة. لا يُضاف أي ادعاء تنجيمي بوصفه حقيقة، ولا تُضاف معلومات طبية شخصية.
library;

import '../models/education_models.dart';

class EducationContent {
  EducationContent._();

  static const String decansUrl = 'https://en.wikipedia.org/wiki/Decan';
  static const String decanAstrologyUrl =
      'https://en.wikipedia.org/wiki/Decan_(astrology)';
  static const String egyptianCalendarUrl =
      'https://en.wikipedia.org/wiki/Egyptian_calendar';
  static const String shemuUrl = 'https://en.wikipedia.org/wiki/Shemu';
  static const String siriusUrl = 'https://en.wikipedia.org/wiki/Sirius';
  static const String sopdetUrl = 'https://en.wikipedia.org/wiki/Sopdet';
  static const String egyptianAstronomyUrl =
      'https://en.wikipedia.org/wiki/Egyptian_astronomy';
  static const String denderaUrl =
      'https://en.wikipedia.org/wiki/Dendera_zodiac';
  static const String zodiacUrl = 'https://en.wikipedia.org/wiki/Zodiac';
  static const String sundialUrl = 'https://en.wikipedia.org/wiki/Sundial';
  static const String seasonUrl = 'https://en.wikipedia.org/wiki/Season';
  static const String circadianUrl =
      'https://www.nigms.nih.gov/education/fact-sheets/Pages/circadian-rhythms.aspx';
  static const String uvUrl =
      'https://www.who.int/news-room/questions-and-answers/item/radiation-ultraviolet-(uv)';
  static const String tidesUrl =
      'https://oceanservice.noaa.gov/facts/tides.html';
  static const String eclipseScienceUrl = 'https://science.nasa.gov/eclipses/';
  static const String meteorScienceUrl =
      'https://science.nasa.gov/solar-system/meteors-meteorites/meteor-showers/';

  static const int decanCount = 36;
  static const String decanNoteAr =
      'أسماء الديكان وترتيبها تختلف بين المصادر القديمة والحديثة؛ لذلك نعرض الأرقام فقط دون اختراع أسماء.';

  /// أرقام الديكان الستة والثلاثين كما يُقسَّم التقليد الدائرةَ إلى 36 قسمًا.
  static List<int> get decanNumbers =>
      List<int>.generate(decanCount, (i) => i + 1, growable: false);

  static List<EducationTopic> topics() => <EducationTopic>[
    const EducationTopic(
      id: 'decans',
      titleAr: 'الديكان والساعات النجمية',
      summaryAr:
          'كيف قسّم المصريون القدماء السماء والليل إلى وحدات قابلة للرصد؟',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'تقسيم هندسي للسماء',
          bodyAr: 'الدائرة السماوية 360 درجة، وقد قُسِّمت في التقليد القديم إلى 36 قسمًا قدر كل منها 10 درجات. هذا تقسيم هندسي للبروج، لا دليل على تأثير شخصي.',
          sourceName: 'Wikipedia – Decan',
          sourceUrl: decansUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.historicalInterpretation,
          titleAr: 'الاستخدام المصري القديم',
          bodyAr: 'كانت مجموعات الديكان تُستخدم في مصر القديمة لتقسيم ساعات الليل؛ وكان شروق كل مجموعة علامةً لبدء ساعة نجمية، وفق التفسير التاريخي المنقول.',
          sourceName: 'Wikipedia – Decan',
          sourceUrl: decansUrl,
          noteAr: decanNoteAr,
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'ربط الديكان بالشخصية',
          bodyAr: 'ادعاء غير موثّق: أن لكل ديكان تأثيرًا على شخصية المولود أو حظه أو صحته. هذا تفسير تنجيمي قديم، وليس نتيجة علمية مؤكدة.',
        ),
      ],
    ),
    const EducationTopic(
      id: 'sirius',
      titleAr: 'الشعرى اليمانية وسبْدت',
      summaryAr: 'نجمٌ لامع في سماء الليل، واسمٌ قديم في التراث المصري.',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'ما هو نجم الشعرى؟',
          bodyAr: 'الشعرى اليمانية (Sirius) ألمع نجوم سماء الليل، يقع في كوكبة الكلب الأكبر، وهو نظام نجمي مزدوج يبعد نحو 8.6 سنوات ضوئية.',
          sourceName: 'Wikipedia – Sirius',
          sourceUrl: siriusUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.historicalInterpretation,
          titleAr: 'سبْدت عند المصريين',
          bodyAr: 'سبْدت (Sopdet) هو الاسم المصري القديم للنجم، وقد صُوِّر كإلهة. ربط المصريون رصد النجوم بمظاهر السنة والنيل في تراثهم التاريخي.',
          sourceName: 'Wikipedia – Sopdet / Egyptian astronomy',
          sourceUrl: sopdetUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'السببية والغيب',
          bodyAr: 'ادعاء غير موثّق: أن شروق الشعرى يسبب فيضان النيل أو يحدد حظ الأفراد. الرصد التاريخي للاقتران لا يثبت علاقة سببية.',
        ),
      ],
    ),
    const EducationTopic(
      id: 'calendar',
      titleAr: 'التقويم المدني وفصول السنة',
      summaryAr: '365 يومًا، ثلاثة فصول، وأيام درء مُضافة.',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.historicalInterpretation,
          titleAr: 'بنية التقويم المصري',
          bodyAr: 'التقويم المدني المصري القديم شمسي من 365 يومًا: ثلاثة فصول مدة كل منها 120 يومًا، وأيام درء خمسة خارج السنة، وكل شهر 30 يومًا وكل عشرة أيام تُسمى ديكان.',
          sourceName: 'Wikipedia – Egyptian calendar',
          sourceUrl: egyptianCalendarUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.historicalInterpretation,
          titleAr: 'آخِت، بِرِت، شِمُو',
          bodyAr: 'الفصول الثلاثة تُعرف بآخِت (الفيضان)، وبِرِت (الظهور/النمو)، وشِمُو (الحصاد/انخفاض الماء). هذه أسماء تاريخية لوصف دورة السنة الزراعية.',
          sourceName: 'Wikipedia – Egyptian calendar / Shemu',
          sourceUrl: shemuUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'الفصل ومصير الإنسان',
          bodyAr: 'ادعاء غير موثّق: أن فصل ميلاد الإنسان يحدد طبعه أو مستقبله. التقويم أداة لتنظيم الوقت لا للتنبؤ.',
        ),
      ],
    ),
    const EducationTopic(
      id: 'dendera',
      titleAr: 'برج دندرة',
      summaryAr: 'نقشٌ تاريخي على سقف معبد، وتفسير فلكي حديث.',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.historicalInterpretation,
          titleAr: 'ما هو نقش دندرة؟',
          bodyAr: 'برج دندرة نقش بارز على سقف رواق كنيسة أوزيريس في معبد حاثور بدندرة. بُدئت الكنيسة في العصر البطلمي المتأخر وأُضيف رواقها في عهد تيبريوس؛ اختلف الباحثون في تأريخ النقش.',
          sourceName: 'Wikipedia – Dendera zodiac',
          sourceUrl: denderaUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'البرج في الفلك الحديث',
          bodyAr: 'منطقة البروج هي نطاق حول مسار الشمس الظاهري يمتد نحو 8 درجات شمالًا وجنوبًا، وتُقسم إلى 12 قسمًا قدر كل منها 30 درجة؛ القمر والكواكب تظهر ضمن هذا النطاق.',
          sourceName: 'Wikipedia – Zodiac',
          sourceUrl: zodiacUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'البرج والصفات الشخصية',
          bodyAr: 'ادعاء غير موثّق: أن برج الميلاد يحدد صفات الشخص أو مستقبله. الفلك يصف مواقع الأجرام ولا يثبت مثل هذا التأثير.',
        ),
      ],
    ),
    const EducationTopic(
      id: 'sundials',
      titleAr: 'الساعات الشمسية وضبط الوقت',
      summaryAr: 'من ظلّ العصا إلى قياس الزمن بالشمس.',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'مبدأ العمل',
          bodyAr: 'الساعة الشمسية تحدد الوقت من ظلّ عقرب (gnomon)؛ ويجب أن يكون حافة العقرب موازية لمحور دوران الأرض، وزاويتها عن الأفق مساوية لخط العرض للمكان.',
          sourceName: 'Wikipedia – Sundial',
          sourceUrl: sundialUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.historicalInterpretation,
          titleAr: 'ساعات الظل عند المصريين',
          bodyAr: 'ارتبط رصد الشمس والظلّ عند المصريين القدماء بضبط أوقات العمل والعبادة والسنة، ضمن تقليد واسع من الأدوات الفلكية البسيطة.',
          sourceName: 'Wikipedia – Sundial / Egyptian astronomy',
          sourceUrl: sundialUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'الساعة والطالع',
          bodyAr: 'ادعاء غير موثّق: أن ساعة الميلاد وحدها تكشف شخصية الإنسان أو مصيره. الساعة أداة قياس زمن فقط.',
        ),
      ],
    ),
    const EducationTopic(
      id: 'daily-life',
      titleAr: 'الفلك وحياة الإنسان',
      summaryAr: 'ضوء النهار، النوم، الأشعة فوق البنفسجية، والمدّ والجزر.',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'الإيقاع اليومي',
          bodyAr: 'الإيقاع اليومي (circadian) تغيّرات جسدية وسلوكية في دورة تقارب 24 ساعة، وللضوء والظلام أكبر أثر فيها؛ يؤثر في أنماط النوم وغيرها من الوظائف.',
          sourceName: 'NIGMS – Circadian Rhythms',
          sourceUrl: circadianUrl,
          noteAr: 'معلومة عامة؛ ليست تشخيصًا أو نصيحة طبية شخصية.',
        ),
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'ضوء النهار ووقت النوم',
          bodyAr: 'تُصنَّف الفصول من ضمن ما يحدث من تغيّر في عدد ساعات النهار، وتُضبط إيقاعات الجسم بدورة اليوم والليل وتعاقب الضوء والظلام.',
          sourceName: 'Wikipedia – Season / NIGMS – Circadian Rhythms',
          sourceUrl: seasonUrl,
          noteAr: 'معلومة عامة؛ ليست وصفة طبية.',
        ),
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'الأشعة فوق البنفسجية',
          bodyAr: 'الشمس أقوى مصدر للأشعة فوق البنفسجية في البيئة، وقد تؤثر هذه الأشعة في الجلد والعينين. تنشر منظمة الصحة العالمية «مؤشر الأشعة فوق البنفسجية» لوصف مستوى التعرض في مكان معين.',
          sourceName: 'WHO – Ultraviolet radiation',
          sourceUrl: uvUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'المدّ والجزر',
          bodyAr: 'الجذب الثقالي للقمر والشمس هو سبب المدّ والجزر وفق NOAA؛ ومعرفة مواقع القمر والشمس تساعد على فهم ظاهرة فيزيائية قابلة للقياس.',
          sourceName: 'NOAA – What are tides?',
          sourceUrl: tidesUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'ادعاءات التأثير الشخصي',
          bodyAr: 'ادعاء غير موثّق: أن مواقع الكواكب عند الولادة تسبب أمراضًا أو اضطراب مزاج أو حوادث. لا تستخدم هذه الميزة لإصدار تحذيرات طبية أو تنبؤات شخصية.',
        ),
      ],
    ),
    const EducationTopic(
      id: 'eclipses',
      titleAr: 'الكسوف والخسوف',
      summaryAr: 'محاذاة فلكية قابلة للقياس، مع قواعد سلامة صريحة.',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'لماذا يحدث الكسوف؟',
          bodyAr: 'يحدث الكسوف الشمسي عندما يمر القمر بين الشمس والأرض؛ أما الخسوف القمري فيحدث عندما تدخل الأرض في ظل القمر. هذه محاذاة هندسية يمكن حسابها، وليست دلالة شخصية.',
          sourceName: 'NASA Science – Eclipses',
          sourceUrl: eclipseScienceUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'السلامة أولًا',
          bodyAr: 'تنشر ناسا تعليمات سلامة خاصة لمشاهدة الكسوف الشمسي؛ لا تُستخدم المشاهدة غير الآمنة للعين، ويُعرض وصف المصدر بدل أي تقدير شخصي.',
          sourceName: 'NASA Science – Eclipse Safety',
          sourceUrl: 'https://science.nasa.gov/eclipses/safety/',
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'الكسوف والغيب',
          bodyAr: 'ادعاء غير موثّق: أن الكسوف ينذر بحادث أو يحمل معنى شخصيًا. الكسوف ظاهرة هندسية قابلة للحساب.',
        ),
      ],
    ),
    const EducationTopic(
      id: 'meteors',
      titleAr: 'زخات الشهب',
      summaryAr: 'مدارات جسيمات صغيرة ومساراتها السنوية، بلا مواعيد مُخترعة.',
      claims: [
        EducationClaim(
          kind: EducationClaimKind.verifiedScience,
          titleAr: 'ما الزخّة؟',
          bodyAr: 'تظهر زخة الشهب عندما يعبر الأرض عبر مسار جسيمات صغيرة تركها جرم سماوي؛ تُذكر تواريخ الذروة في التقويمات الفلكية دون ادّعاء ساعة إذا لم يذكرها المصدر.',
          sourceName: 'NASA Science – Meteor Showers',
          sourceUrl: meteorScienceUrl,
        ),
        EducationClaim(
          kind: EducationClaimKind.unverifiedClaim,
          titleAr: 'الشهب والحظ',
          bodyAr: 'ادعاء غير موثّق: أن رؤية شهاب تغير حظ الإنسان أو تحدد مستقبله. الرصد الفلكي يصف الظاهرة ولا يثبت مثل هذا الادعاء.',
        ),
      ],
    ),
  ];

  static EducationTopic? topicById(String id) {
    for (final topic in topics()) {
      if (topic.id == id) return topic;
    }
    return null;
  }
}
