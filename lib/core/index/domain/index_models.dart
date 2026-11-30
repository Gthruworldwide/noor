/// نماذج نطاق «الفهرس الشامل»: Dart خالص بلا Flutter ولا I/O ولا شبكة.
///
/// نماذج Dart خالصة بلا Flutter ولا I/O ولا شبكة؛ لا تُبنى داخل Isolate حاليًا.
/// طبقة البيانات وحدها تعرف SQLite والبحث المطبَّع في الذاكرة وملفات assets،
/// وطبقة العرض وحدها تعرف Widgets. لا نص ديني يُعاد كتابته هنا: النصوص تُحمل
/// كما وردت في المصدر الموثّق، ويُبنى نص بحث مطبَّع موازٍ لها في طبقة البيانات.
library;

/// أنواع المحتوى التي يفهرسها التطبيق، مع رمز ثابت يُخزَّن في SQLite.
enum IndexKind {
  quran('quran', 'القرآن الكريم'),
  hadith('hadith', 'الحديث الشريف'),
  adhkar('adhkar', 'الأذكار'),
  astronomy('astronomy', 'الفلك'),
  screen('screen', 'شاشات التطبيق');

  const IndexKind(this.code, this.arabicLabel);

  /// رمز مستقر لا يتغير بتغير لغة الواجهة أو ترتيب العناصر.
  final String code;

  /// التسمية العربية المعروضة في شاشة البحث.
  final String arabicLabel;

  /// يعيد النوع المطابق للرمز المخزَّن، أو null لرمز غير معروف.
  static IndexKind? fromCode(String code) {
    for (final kind in values) {
      if (kind.code == code) return kind;
    }
    return null;
  }
}

/// مصدر معرفي واحد مفهرس، مع إحالة توثيق صريحة تُعرض للمستخدم.
final class IndexSourceDefinition {
  const IndexSourceDefinition({
    required this.id,
    required this.kind,
    required this.title,
    required this.provenance,
    this.sourceUrl,
    this.version = '',
    this.language = 'ar',
    this.records = 0,
    this.note = '',
  });

  final String id;
  final IndexKind kind;

  /// الاسم المعروض، مثال: «صحيح البخاري».
  final String title;

  /// سطر التوثيق المعروض: المرجع/الناشر ورقم الطبعة إن وُجدت.
  final String provenance;

  /// رابط المصدر للتوثيق فقط؛ لا يُفتح تلقائيًا ولا يُطلب منه شيء.
  final String? sourceUrl;

  final String version;
  final String language;
  final int records;

  /// ملاحظة صريحة عن حدود المصدر (ليست استنتاجًا علميًا).
  final String note;

  bool get hasHttpsSourceUrl =>
      sourceUrl != null && sourceUrl!.startsWith('https://');

  IndexSourceDefinition copyWith({int? records}) => IndexSourceDefinition(
    id: id,
    kind: kind,
    title: title,
    provenance: provenance,
    sourceUrl: sourceUrl,
    version: version,
    language: language,
    records: records ?? this.records,
    note: note,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.code,
    'title': title,
    'provenance': provenance,
    'source_url': sourceUrl,
    'version': version,
    'language': language,
    'records': records,
    'note': note,
  };

  static IndexSourceDefinition fromJson(Map<String, Object?> json) {
    final kind = IndexKind.fromCode(json['kind']?.toString() ?? '');
    if (kind == null) {
      throw FormatException('unsupported index kind: ${json['kind']}');
    }
    return IndexSourceDefinition(
      id: json['id']?.toString() ?? '',
      kind: kind,
      title: json['title']?.toString() ?? '',
      provenance: json['provenance']?.toString() ?? '',
      sourceUrl: json['source_url']?.toString(),
      version: json['version']?.toString() ?? '',
      language: json['language']?.toString() ?? 'ar',
      records: (json['records'] as num?)?.toInt() ?? 0,
      note: json['note']?.toString() ?? '',
    );
  }
}

/// وثيقة واحدة في الفهرس. النوع مغلق (sealed) ليُستهلك بـ switch شامل.
sealed class IndexRecord {
  const IndexRecord({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.reference,
    required this.target,
    this.keywords = '',
  });

  /// معرّف ثابت لا يتغير بين عمليات إعادة البناء، مثال: `quran:2:255`.
  final String id;

  /// النص المعروض كما ورد في المصدر؛ لا يُطبَّع ولا يُقص.
  final String title;
  final String subtitle;
  final String body;

  /// سطر الإحالة المعروض مع النتيجة (المصدر/الكتاب/الرقم).
  final String reference;

  /// هدف تنقل داخلي مستقر، مثال: `noor://hadith/bukhari/1/1`.
  final String target;

  /// كلمات مفتاحية إضافية للبحث فقط (اسم بديل، ترجمة، رمز طبعة).
  final String keywords;

  IndexKind get kind;
}

/// آية قرآنية واحدة.
final class QuranIndexRecord extends IndexRecord {
  const QuranIndexRecord({
    required super.id,
    required super.title,
    required super.subtitle,
    required super.body,
    required super.reference,
    required super.target,
    super.keywords,
    required this.surahNumber,
    required this.ayahNumber,
    required this.juz,
    required this.page,
  });

  final int surahNumber;
  final int ayahNumber;
  final int juz;
  final int page;

  @override
  IndexKind get kind => IndexKind.quran;
}

/// حديث واحد داخل: مصدر ← كتاب فرعي ← باب ← حديث.
final class HadithIndexRecord extends IndexRecord {
  const HadithIndexRecord({
    required super.id,
    required super.title,
    required super.subtitle,
    required super.body,
    required super.reference,
    required super.target,
    super.keywords,
    required this.collectionId,
    required this.bookNumber,
    required this.chapterNumber,
    required this.hadithNumber,
    this.narrator,
    this.grade,
  });

  final String collectionId;
  final int bookNumber;

  /// رقم الباب داخل الكتاب الفرعي، أو null عندما لا يوفّر المصدر بابًا.
  final int? chapterNumber;

  final int hadithNumber;

  /// الصحابي الراوي كما ورد صراحة في المصدر، لا استنتاجًا.
  final String? narrator;

  /// درجة الصحة كما وردت صراحة من المصدر، لا استنتاجًا من اسم الكتاب.
  final String? grade;

  @override
  IndexKind get kind => IndexKind.hadith;
}

/// ذكر واحد من كتالوج الأذكار المرجعي.
final class AdhkarIndexRecord extends IndexRecord {
  const AdhkarIndexRecord({
    required super.id,
    required super.title,
    required super.subtitle,
    required super.body,
    required super.reference,
    required super.target,
    super.keywords,
    required this.categoryId,
    required this.categoryTitle,
  });

  final String categoryId;
  final String categoryTitle;

  @override
  IndexKind get kind => IndexKind.adhkar;
}

/// مدخل فلكي تعليمي من بيانات محلية موثقة.
final class AstronomyIndexRecord extends IndexRecord {
  const AstronomyIndexRecord({
    required super.id,
    required super.title,
    required super.subtitle,
    required super.body,
    required super.reference,
    required super.target,
    super.keywords,
    required this.topicId,
  });

  final String topicId;

  @override
  IndexKind get kind => IndexKind.astronomy;
}

/// شاشة داخل التطبيق تُفتح مباشرة من نتيجة البحث.
final class ScreenIndexRecord extends IndexRecord {
  const ScreenIndexRecord({
    required super.id,
    required super.title,
    required super.subtitle,
    required super.body,
    required super.reference,
    required super.target,
    super.keywords,
    required this.screenId,
  });

  final String screenId;

  @override
  IndexKind get kind => IndexKind.screen;
}

/// نتيجة بحث واحدة، مع النص الأصلي كاملًا للعرض والتظليل.
final class SearchHit {
  const SearchHit({
    required this.recordId,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.reference,
    required this.target,
    required this.score,
  });

  final String recordId;
  final IndexKind kind;
  final String title;
  final String subtitle;
  final String body;
  final String reference;
  final String target;

  /// درجة صلة محسوبة محليًا بـ bm25 (الأصغر أفضل).
  final double score;
}

/// طلب بحث واحد. السجلات (records) هنا لتجميع المعاملات بلا فئة إضافية.
typedef IndexSearchRequest = ({String text, Set<IndexKind> kinds, int limit});

/// الحد الافتراضي/الأقصى لعدد نتائج البحث.
const int kDefaultSearchLimit = 20;
const int kMaxSearchLimit = 50;

/// ملخص بناء الفهرس؛ يُخزَّن ويعاد بناؤه دون أي شبكة.
final class IndexBuildSummary {
  const IndexBuildSummary({
    required this.schemaVersion,
    required this.fingerprint,
    required this.builtAtUtc,
    required this.durationMs,
    required this.databaseBytes,
    required this.counts,
    required this.sources,
  });

  final int schemaVersion;

  /// بصمة محتوى الملفات المصدرية؛ تتغير فتفرض إعادة البناء.
  final String fingerprint;

  final DateTime builtAtUtc;
  final int durationMs;
  final int databaseBytes;
  final Map<IndexKind, int> counts;
  final List<IndexSourceDefinition> sources;

  int get totalRecords {
    var total = 0;
    for (final count in counts.values) {
      total += count;
    }
    return total;
  }

  Map<String, Object?> toJson() => {
    'schema_version': schemaVersion,
    'fingerprint': fingerprint,
    'built_at_utc': builtAtUtc.toUtc().toIso8601String(),
    'duration_ms': durationMs,
    'database_bytes': databaseBytes,
    'counts': {for (final entry in counts.entries) entry.key.code: entry.value},
    'sources': [for (final source in sources) source.toJson()],
  };

  static IndexBuildSummary fromJson(Map<String, Object?> json) {
    final rawCounts = json['counts'];
    final counts = <IndexKind, int>{};
    if (rawCounts is Map) {
      for (final entry in rawCounts.entries) {
        final kind = IndexKind.fromCode(entry.key.toString());
        if (kind == null) continue;
        counts[kind] = (entry.value as num?)?.toInt() ?? 0;
      }
    }
    final rawSources = json['sources'];
    final sources = <IndexSourceDefinition>[];
    if (rawSources is List) {
      for (final item in rawSources.whereType<Map>()) {
        sources.add(
          IndexSourceDefinition.fromJson(Map<String, Object?>.from(item)),
        );
      }
    }
    return IndexBuildSummary(
      schemaVersion: (json['schema_version'] as num?)?.toInt() ?? 0,
      fingerprint: json['fingerprint']?.toString() ?? '',
      builtAtUtc:
          DateTime.tryParse(json['built_at_utc']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
      databaseBytes: (json['database_bytes'] as num?)?.toInt() ?? 0,
      counts: counts,
      sources: sources,
    );
  }
}

/// حالة الفهرس كما تعرضها الواجهة. مغلقة (sealed) لضمان switch شامل.
sealed class IndexBuildState {
  const IndexBuildState();
}

/// لم يُبنَ بعد أو أُغلق المتجر.
final class IndexIdle extends IndexBuildState {
  const IndexIdle();
}

/// جارٍ البناء في الذاكرة على خيط الواجهة الحالي.
final class IndexBuilding extends IndexBuildState {
  const IndexBuilding({this.progress});

  final double? progress;
}

/// جاهز للبحث، مع ملخص البناء.
final class IndexReady extends IndexBuildState {
  const IndexReady(this.summary);

  final IndexBuildSummary summary;
}

/// فشل البناء مع سبب مفهوم للمستخدم.
final class IndexFailed extends IndexBuildState {
  const IndexFailed(this.message);

  final String message;
}
