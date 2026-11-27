/// لقطة أحداث مراجعة من صفحات ناسا الرسمية، مُجمّعة في 2026-11-27.
/// لا تُضاف أي أحداث من عندنا: كل حدث هنا له تاريخ/فترة وتوقيت محلي أو
/// تاريخ مصدر صريح، ورابط HTTPS موثّق. التحديث يتم بمراجعة المصدر يدويًا.
library;

import '../models/sky_models.dart';

class NasaEventCatalog {
  NasaEventCatalog._();

  static const String meteorShowersUrl =
      'https://science.nasa.gov/solar-system/meteors-meteorites/meteor-showers/';
  static const String eclipsesUrl =
      'https://science.nasa.gov/eclipses/future-eclipses/';
  static const String eclipseSafetyUrl =
      'https://science.nasa.gov/eclipses/safety/';
  static const String reviewedOn = '2026-11-27';
  static const String snapshotVersion = 'nasa-sky-events-2026-11-27';

  static const String _meteorSource =
      'NASA Science – Meteor Showers (بيانات التقويم: American Meteor Society)';
  static const String _eclipseSource = 'NASA Science – Future Eclipses';
  static const String _genericMeteorConditions =
      'تُفضل سماء مظلمة وصافية بعيدًا عن إضاءة المدن؛ لا يشترط المصدر وقتًا محددًا للذروة.';
  static const String _meteorGeography =
      'لم يحدّد المصدر منطقة جغرافية حصرية لهذه الزخة؛ تتبعوا تعليمات الرصد المحلية.';

  static List<SkyEvent> all() => <SkyEvent>[
    _meteor(
      id: 'quadrantids-2027',
      nameAr: 'زخة الكوادرانتيدس',
      peakStart: DateTime(2027, 1, 3),
      peakEnd: DateTime(2027, 1, 4),
      noteAr: 'الفترة التي ذكرها المصدر: 28 ديسمبر 2026 إلى 12 يناير 2027.',
    ),
    _meteor(
      id: 'lyrids-2027',
      nameAr: 'زخة الشلياق (Lyrids)',
      peakStart: DateTime(2027, 4, 22),
      peakEnd: DateTime(2027, 4, 23),
      noteAr: 'الفترة التي ذكرها المصدر: 14 إلى 30 أبريل 2027.',
    ),
    _meteor(
      id: 'eta-aquariids-2027',
      nameAr: 'زخة إيتا الدلو',
      peakStart: DateTime(2027, 5, 5),
      peakEnd: DateTime(2027, 5, 6),
      noteAr: 'الفترة التي ذكرها المصدر: 19 أبريل إلى 28 مايو 2027.',
    ),
    _meteor(
      id: 'southern-delta-aquariids-2026',
      nameAr: 'زخة دلتا الدلو الجنوبية',
      peakStart: DateTime(2026, 7, 30),
      peakEnd: DateTime(2026, 7, 31),
      noteAr: 'الفترة التي ذكرها المصدر: حتى 23 أغسطس 2026.',
    ),
    _meteor(
      id: 'perseids-2026',
      nameAr: 'زخة البرشاوس',
      peakStart: DateTime(2026, 8, 12),
      peakEnd: DateTime(2026, 8, 13),
      noteAr: 'الفترة التي ذكرها المصدر: حتى 24 أغسطس 2026.',
    ),
    _meteor(
      id: 'orionids-2026',
      nameAr: 'زخة الجبار',
      peakStart: DateTime(2026, 10, 21),
      peakEnd: DateTime(2026, 10, 22),
      noteAr: 'الفترة التي ذكرها المصدر: 2 أكتوبر إلى 7 نوفمبر 2026.',
    ),
    _meteor(
      id: 'leonids-2026',
      nameAr: 'زخة الأسود',
      peakStart: DateTime(2026, 11, 16),
      peakEnd: DateTime(2026, 11, 17),
      noteAr: 'الفترة التي ذكرها المصدر: 6 إلى 30 نوفمبر 2026.',
    ),
    _meteor(
      id: 'geminids-2026',
      nameAr: 'زخة التوأمان',
      peakStart: DateTime(2026, 12, 13),
      peakEnd: DateTime(2026, 12, 14),
      noteAr: 'الفترة التي ذكرها المصدر: 4 إلى 17 ديسمبر 2026.',
    ),
    SkyEvent(
      id: 'solar-annular-2027-02-06',
      category: SkyEventCategory.eclipse,
      nameAr: 'كسوف شمسي حلقي',
      startsAtLocal: DateTime(2027, 2, 6),
      timePrecision: SkyEventTimePrecision.sourceDateOnly,
      visibilityConditionsAr:
          'اتبعوا تعليمات السلامة في $eclipseSafetyUrl؛ لا تنظروا إلى الشمس بالعين المجردة.',
      geographicVisibilityAr: 'مرئي في أجزاء من أمريكا الجنوبية وأفريقيا منها تشيلي والأرجنتين وأوروغواي والبرازيل وساحل العاج وغانا وتوغو وبنين ونيجيريا، وكسوف جزئي في مناطق أوسع من أمريكا الجنوبية وأفريقيا والقارة القطبية الجنوبية والمحيطين.',
      sourceKind: SkyEventSourceKind.nasaCatalog,
      sourceName: _eclipseSource,
      sourceUrl: eclipsesUrl,
      noteAr:
          'التاريخ هو التاريخ المحلي لوقوع الكسوف حسب ناسا؛ لم يُذكر وقت محدد.',
    ),
    SkyEvent(
      id: 'solar-total-2027-08-02',
      category: SkyEventCategory.eclipse,
      nameAr: 'كسوف شمسي كلي',
      startsAtLocal: DateTime(2027, 8, 2),
      timePrecision: SkyEventTimePrecision.sourceDateOnly,
      visibilityConditionsAr:
          'اتبعوا تعليمات السلامة في $eclipseSafetyUrl؛ المشاهدة الآمنة فقط.',
      geographicVisibilityAr: 'مرئي في جنوب إسبانيا وشمال أفريقيا (المغرب والجزائر وتونس وليبيا ومصر) والسعودية واليمن، وكسوف جزئي في معظم أوروبا وأجزاء كبيرة من أفريقيا والشرق الأوسط وجنوب شرق آسيا وشرق كندا وشمال ولاية ماين الأمريكية والمحيطين الأطلسي والهندي.',
      sourceKind: SkyEventSourceKind.nasaCatalog,
      sourceName: _eclipseSource,
      sourceUrl: eclipsesUrl,
      noteAr:
          'التاريخ هو التاريخ المحلي لوقوع الكسوف حسب ناسا؛ لم يُذكر وقت محدد.',
    ),
    SkyEvent(
      id: 'lunar-penumbral-2027-02-20',
      category: SkyEventCategory.eclipse,
      nameAr: 'كسوف قمر شبه ظلّي',
      startsAtLocal: DateTime(2027, 2, 20),
      endsAtLocal: DateTime(2027, 2, 21),
      timePrecision: SkyEventTimePrecision.sourceNight,
      visibilityConditionsAr: 'سماء صافية والقمر فوق الأفق وقت الحدث.',
      geographicVisibilityAr: 'الأمريكتان وأوروبا وأفريقيا وآسيا وأستراليا والقارة القطبية الجنوبية.',
      sourceKind: SkyEventSourceKind.nasaCatalog,
      sourceName: _eclipseSource,
      sourceUrl: eclipsesUrl,
      noteAr: 'ذكر المصدر ليلة 20–21 فبراير 2027 دون وقت محدد.',
    ),
    SkyEvent(
      id: 'lunar-penumbral-2027-08-16',
      category: SkyEventCategory.eclipse,
      nameAr: 'كسوف قمر شبه ظلّي',
      startsAtLocal: DateTime(2027, 8, 16),
      endsAtLocal: DateTime(2027, 8, 17),
      timePrecision: SkyEventTimePrecision.sourceNight,
      visibilityConditionsAr: 'سماء صافية والقمر فوق الأفق وقت الحدث.',
      geographicVisibilityAr: 'الأمريكتان والقارة القطبية الجنوبية وغرب أفريقيا ونيوزيلندا وأجزاء من غرب أوروبا وأستراليا وشرق روسيا وجنوب شرق آسيا والمحيطان الهادئ والأطلسي.',
      sourceKind: SkyEventSourceKind.nasaCatalog,
      sourceName: _eclipseSource,
      sourceUrl: eclipsesUrl,
      noteAr: 'ذكر المصدر ليلة 16–17 أغسطس 2027 دون وقت محدد.',
    ),
  ];

  static SkyEvent _meteor({
    required String id,
    required String nameAr,
    required DateTime peakStart,
    required DateTime peakEnd,
    required String noteAr,
  }) => SkyEvent(
    id: id,
    category: SkyEventCategory.meteorShower,
    nameAr: nameAr,
    startsAtLocal: peakStart,
    endsAtLocal: peakEnd,
    timePrecision: SkyEventTimePrecision.sourceNight,
    visibilityConditionsAr: _genericMeteorConditions,
    geographicVisibilityAr: _meteorGeography,
    sourceKind: SkyEventSourceKind.nasaCatalog,
    sourceName: _meteorSource,
    sourceUrl: meteorShowersUrl,
    noteAr: noteAr,
  );

  /// أحداث الفترة [from, to]، مع استبعاد أي حدث غير موثّق.
  static List<SkyEvent> inRange({
    required DateTime from,
    required DateTime to,
  }) {
    if (to.isBefore(from)) return const [];
    return all()
        .where((e) => e.hasVerifiedSource)
        .where((e) => !(e.endsAtLocal ?? e.startsAtLocal).isBefore(from))
        .where((e) => !e.startsAtLocal.isAfter(to))
        .toList(growable: false);
  }
}
