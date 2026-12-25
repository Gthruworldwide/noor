import 'arabic.dart';

/// بيانات ترجمة QuranEnc.com الوصفية الإلزامية عند إعادة النشر.
///
/// تُنسخ القيم من استجابة المصدر كما هي (`translation_key`, `title`, `version`,
/// `description`, `translator_name`, `last_update`, `audio_path`...) ولا
/// تُستنتج ولا تُعدّل. يُستثنى من ذلك `searchText` في [QuranEncAyah] الذي
/// يُبنى في حقل مستقل للفهرسة فقط دون المساس بالنص المعروض.
final class QuranEncTranslationInfo {
  const QuranEncTranslationInfo({
    required this.translationKey,
    required this.title,
    required this.version,
    required this.description,
    required this.translatorName,
    required this.languageCode,
    required this.direction,
    required this.lastUpdate,
    required this.audioPath,
    required this.fetchedAt,
    required this.ayahCount,
    required this.sourceName,
    required this.sourceUrl,
  });

  /// القيمة المطابقة لأصل `assets/data/quran/quranenc_english_saheeh.json`.
  static const String bundledEnglishKey = 'english_saheeh';
  static const String sourceNameDefault = 'QuranEnc.com';
  static const String sourceUrlDefault = 'https://quranenc.com';

  final String translationKey;
  final String title;
  final String version;
  final String description;
  final String translatorName;
  final String languageCode;
  final String direction;
  final int? lastUpdate;
  final String? audioPath;
  final String fetchedAt;
  final int ayahCount;
  final String sourceName;
  final String sourceUrl;

  /// اسم المترجم/الجهة المُصدِرة كما ورد؛ وإلا الوصف الحرفي إن وُجد.
  String get translatorLabel =>
      translatorName.trim().isNotEmpty ? translatorName : description;

  bool get isDocumented =>
      translationKey.trim().isNotEmpty &&
      title.trim().isNotEmpty &&
      version.trim().isNotEmpty &&
      sourceName.trim().isNotEmpty &&
      sourceUrl.startsWith('https://');

  String get attributionAr {
    final parts = <String>[
      'المصدر: ${sourceName.trim()}',
      'العنوان: ${title.trim()}',
      'الإصدار: ${version.trim()}',
      if (translatorLabel.trim().isNotEmpty)
        'المترجم/الجهة المُصدِرة: ${translatorLabel.trim()}',
      'مفتاح الترجمة: ${translationKey.trim()}',
    ];
    return parts.join(' — ');
  }

  String get attributionEn {
    final parts = <String>[
      'Source: ${sourceName.trim()}',
      'Title: ${title.trim()}',
      'Version: ${version.trim()}',
      if (translatorLabel.trim().isNotEmpty)
        'Translator/publisher: ${translatorLabel.trim()}',
      'Translation key: ${translationKey.trim()}',
    ];
    return parts.join(' — ');
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'translation_key': translationKey,
    'title': title,
    'version': version,
    'description': description,
    'translator_name': translatorName,
    'language_code': languageCode,
    'direction': direction,
    'last_update': lastUpdate,
    'audio_path': audioPath,
    'fetched_at': fetchedAt,
    'ayah_count': ayahCount,
    'source_name': sourceName,
    'source_url': sourceUrl,
  };

  factory QuranEncTranslationInfo.fromMap(Map<String, Object?> map) =>
      QuranEncTranslationInfo(
        translationKey: map['translation_key'] as String? ?? '',
        title: map['title'] as String? ?? '',
        version: map['version'] as String? ?? '',
        description: map['description'] as String? ?? '',
        translatorName: map['translator_name'] as String? ?? '',
        languageCode: map['language_code'] as String? ?? '',
        direction: map['direction'] as String? ?? '',
        lastUpdate: (map['last_update'] as num?)?.toInt(),
        audioPath: map['audio_path'] as String?,
        fetchedAt: map['fetched_at'] as String? ?? '',
        ayahCount: (map['ayah_count'] as num?)?.toInt() ?? 0,
        sourceName: map['source_name'] as String? ?? '',
        sourceUrl: map['source_url'] as String? ?? '',
      );

  factory QuranEncTranslationInfo.fromMetadataJson(
    Map<String, dynamic> json,
  ) {
    final schemaVersion = (json['schema_version'] as num?)?.toInt();
    if (schemaVersion != 1) {
      throw const FormatException('QuranEnc metadata schema_version must be 1');
    }
    final ayahCount = (json['ayah_count'] as num?)?.toInt() ?? 0;
    if (ayahCount != 6236) {
      throw FormatException('QuranEnc metadata ayah_count must be 6236');
    }
    final info = QuranEncTranslationInfo.fromArchiveJson(
      json,
      ayahCount: ayahCount,
    );
    if (!info.isDocumented) {
      throw const FormatException('QuranEnc metadata is incomplete');
    }
    return info;
  }

  factory QuranEncTranslationInfo.fromArchiveJson(
    Map<String, dynamic> json, {
    required int ayahCount,
  }) => QuranEncTranslationInfo(
    translationKey: (json['translation_key'] as String? ?? '').trim(),
    title: (json['title'] as String? ?? '').trim(),
    version: (json['version'] as String? ?? '').trim(),
    description: (json['description'] as String? ?? '').trim(),
    translatorName: (json['translator_name'] as String? ?? '').trim(),
    languageCode: (json['language_code'] as String? ?? '').trim(),
    direction: (json['direction'] as String? ?? '').trim(),
    lastUpdate: (json['last_update'] as num?)?.toInt(),
    audioPath: json['audio_path'] is String
        ? json['audio_path'] as String
        : null,
    fetchedAt: (json['fetched_at'] as String? ?? '').trim(),
    ayahCount: ayahCount,
    sourceName: (json['source'] as String? ?? '').trim(),
    sourceUrl: (json['source_url'] as String? ?? '').trim(),
  );
}

/// آية ترجمة واحدة من QuranEnc.com.
///
/// `text` و`footnotes` و`arabicText` منقولة حرفيًا كما وصلت. `searchText`
/// نسخة مطبَّعة للبحث فقط، ولا تُعرض أبدًا بدل النص الأصلي.
final class QuranEncAyah {
  const QuranEncAyah({
    required this.translationKey,
    required this.surahNumber,
    required this.numberInSurah,
    required this.text,
    required this.searchText,
    this.footnotes,
    this.arabicText,
  });

  final String translationKey;
  final int surahNumber;
  final int numberInSurah;
  final String text;
  final String searchText;
  final String? footnotes;
  final String? arabicText;

  String get reference => '$surahNumber:$numberInSurah';

  Map<String, Object?> toRow() => <String, Object?>{
    'translation_key': translationKey,
    'surah_number': surahNumber,
    'number_in_surah': numberInSurah,
    'text': text,
    'search_text': searchText,
    'footnotes': footnotes,
    'arabic_text': arabicText,
  };

  factory QuranEncAyah.fromRow(Map<String, Object?> row) => QuranEncAyah(
    translationKey: row['translation_key'] as String? ?? '',
    surahNumber: (row['surah_number'] as num?)?.toInt() ?? 0,
    numberInSurah: (row['number_in_surah'] as num?)?.toInt() ?? 0,
    text: row['text'] as String? ?? '',
    searchText: row['search_text'] as String? ?? '',
    footnotes: row['footnotes'] as String?,
    arabicText: row['arabic_text'] as String?,
  );
}

final class QuranEncBundle {
  const QuranEncBundle({required this.info, required this.ayahs});

  final QuranEncTranslationInfo info;
  final List<QuranEncAyah> ayahs;

  /// يفكّ ترميز أصل QuranEnc ويتحقق من 114 سورة و6236 آية قبل القبول.
  factory QuranEncBundle.fromArchiveJson(Map<String, dynamic> root) {
    final schemaVersion = (root['schema_version'] as num?)?.toInt();
    if (schemaVersion != 1) {
      throw const FormatException('QuranEnc schema_version must be 1');
    }
    final rawSurahs = root['surahs'];
    if (rawSurahs is! List) {
      throw const FormatException('QuranEnc surahs must be a list');
    }
    if (rawSurahs.length != 114) {
      throw FormatException(
        'QuranEnc archive has ${rawSurahs.length} surahs, expected 114',
      );
    }

    final rootKey = (root['translation_key'] as String? ?? '').trim();
    final sourceName = (root['source'] as String? ?? '').trim();
    final sourceUrl = (root['source_url'] as String? ?? '').trim();
    final title = (root['title'] as String? ?? '').trim();
    final version = (root['version'] as String? ?? '').trim();
    if (rootKey.isEmpty ||
        title.isEmpty ||
        version.isEmpty ||
        sourceName.isEmpty ||
        !sourceUrl.startsWith('https://')) {
      throw const FormatException(
        'QuranEnc archive is missing required source/version metadata',
      );
    }

    final ayahs = <QuranEncAyah>[];
    final surahNumbers = <int>{};
    for (final rawSurah in rawSurahs) {
      if (rawSurah is! Map) {
        throw const FormatException('QuranEnc surah must be an object');
      }
      final surahJson = Map<String, dynamic>.from(rawSurah);
      final surahNumber = (surahJson['number'] as num?)?.toInt() ?? 0;
      if (surahNumber < 1 || surahNumber > 114) {
        throw FormatException('QuranEnc invalid surah number $surahNumber');
      }
      if (!surahNumbers.add(surahNumber)) {
        throw FormatException('QuranEnc duplicate surah $surahNumber');
      }
      final rawAyahs = surahJson['ayahs'];
      if (rawAyahs is! List || rawAyahs.isEmpty) {
        throw FormatException('QuranEnc surah $surahNumber has no ayahs');
      }
      final seenAyahs = <int>{};
      for (final rawAyah in rawAyahs) {
        if (rawAyah is! Map) {
          throw FormatException(
            'QuranEnc ayah in surah $surahNumber must be an object',
          );
        }
        final ayahJson = Map<String, dynamic>.from(rawAyah);
        final numberInSurah = (ayahJson['numberInSurah'] as num?)?.toInt() ?? 0;
        if (numberInSurah <= 0 || !seenAyahs.add(numberInSurah)) {
          throw FormatException(
            'QuranEnc invalid or duplicate ayah $numberInSurah in surah '
            '$surahNumber',
          );
        }
        final text = ayahJson['text'];
        if (text is! String || text.trim().isEmpty) {
          throw FormatException(
            'QuranEnc empty translation at $surahNumber:$numberInSurah',
          );
        }
        final footnotesRaw = ayahJson['footnotes'];
        final arabicRaw = ayahJson['arabic_text'];
        ayahs.add(
          QuranEncAyah(
            translationKey: rootKey,
            surahNumber: surahNumber,
            numberInSurah: numberInSurah,
            text: text,
            searchText: ArabicText.normalize(text),
            footnotes: footnotesRaw is String && footnotesRaw.trim().isNotEmpty
                ? footnotesRaw
                : null,
            arabicText: arabicRaw is String && arabicRaw.trim().isNotEmpty
                ? arabicRaw
                : null,
          ),
        );
      }
    }

    if (surahNumbers.length != 114 || ayahs.length != 6236) {
      throw FormatException(
        'QuranEnc archive has ${ayahs.length} ayahs, expected 6236',
      );
    }
    final declaredCount = (root['ayah_count'] as num?)?.toInt();
    if (declaredCount != null && declaredCount != ayahs.length) {
      throw FormatException(
        'QuranEnc ayah_count $declaredCount does not match ${ayahs.length}',
      );
    }

    final info = QuranEncTranslationInfo.fromArchiveJson(
      root,
      ayahCount: ayahs.length,
    );
    if (!info.isDocumented) {
      throw const FormatException(
        'QuranEnc archive is missing required source/version metadata',
      );
    }
    return QuranEncBundle(info: info, ayahs: ayahs);
  }
}

final class QuranEncPassage {
  const QuranEncPassage({required this.info, required this.ayah});

  final QuranEncTranslationInfo info;
  final QuranEncAyah ayah;
}
