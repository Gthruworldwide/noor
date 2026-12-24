import 'dart:convert';

import 'surah_names_latin.dart';

/// نماذج بيانات خفيفة بلا أي مكتبة خارجية. كل نموذج يعرف كيف يقرأ JSON
/// من المصدر الفعلي ( alquran.cloud / mp3quran.net / HadeethEnc.com ).

class Surah {
  final int number;
  final String name;
  final String englishName;
  final int ayahCount;
  final String revelationType;

  const Surah({
    required this.number,
    required this.name,
    required this.englishName,
    required this.ayahCount,
    required this.revelationType,
  });

  factory Surah.fromJson(Map<String, dynamic> j) {
    final number = (j['number'] as num).toInt();
    return Surah(
      number: number,
      name: j['name'] as String? ?? '',
      // الاسم اللاتيني اسم علم من الكتالوج المولّد فقط؛ لا نقرأ englishName
      // الخام ولا englishNameTranslation (معنى الاسم) مطلقًا.
      englishName: surahNameEn(number),
      // بعض ردود المصدر تُرسل الآيات داخل `ayahs` دون حقل numberOfAyahs.
      // نشتق العدد من نفس الرد الخام دون تخمين أو تعديل للنص.
      ayahCount:
          (j['numberOfAyahs'] as num?)?.toInt() ??
          (j['ayahs'] as List<dynamic>?)?.length ??
          0,
      revelationType: j['revelationType'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
    'number': number,
    'name': name,
    'english_name': englishName,
    'ayah_count': ayahCount,
    'revelation_type': revelationType,
  };

  factory Surah.fromMap(Map<String, Object?> m) {
    final number = (m['number'] as num).toInt();
    return Surah(
      number: number,
      name: m['name'] as String? ?? '',
      // القيمة المخزّنة قديمة/خام؛ يعاد بناء الاسم العلم من الكتالوج المولّد.
      englishName: surahNameEn(number),
      ayahCount: (m['ayah_count'] as num?)?.toInt() ?? 0,
      revelationType: m['revelation_type'] as String? ?? '',
    );
  }
}

class Ayah {
  final int surahNumber;
  final int numberInSurah;
  final String text;
  final int page;
  final int juz;
  final int hizbQuarter;
  final String searchText;

  const Ayah({
    required this.surahNumber,
    required this.numberInSurah,
    required this.text,
    required this.page,
    required this.juz,
    this.hizbQuarter = 0,
    required this.searchText,
  });

  String get reference => '$surahNumber:$numberInSurah';

  factory Ayah.fromJson(
    Map<String, dynamic> j, {
    required String normalized,
    int? surahNumber,
  }) => Ayah(
    surahNumber:
        surahNumber ??
        (j['surah']?['number'] as num?)?.toInt() ??
        (j['surahNumber'] as num?)?.toInt() ??
        0,
    numberInSurah: (j['numberInSurah'] as num).toInt(),
    text: j['text'] as String? ?? '',
    page: (j['page'] as num?)?.toInt() ?? 0,
    juz: (j['juz'] as num?)?.toInt() ?? 0,
    hizbQuarter: (j['hizbQuarter'] as num?)?.toInt() ?? 0,
    searchText: normalized,
  );

  Map<String, dynamic> toMap() => {
    'surah_number': surahNumber,
    'number_in_surah': numberInSurah,
    'text': text,
    'page': page,
    'juz': juz,
    'hizb_quarter': hizbQuarter,
    'search_text': searchText,
  };

  factory Ayah.fromMap(Map<String, Object?> m) => Ayah(
    surahNumber: (m['surah_number'] as num).toInt(),
    numberInSurah: (m['number_in_surah'] as num).toInt(),
    text: m['text'] as String? ?? '',
    page: (m['page'] as num?)?.toInt() ?? 0,
    juz: (m['juz'] as num?)?.toInt() ?? 0,
    hizbQuarter: (m['hizb_quarter'] as num?)?.toInt() ?? 0,
    searchText: m['search_text'] as String? ?? '',
  );
}

class Moshaf {
  final int id;
  final String name;
  final int rewayaId;
  final String server;
  final int surahTotal;
  final List<int> surahList;

  const Moshaf({
    required this.id,
    required this.name,
    required this.rewayaId,
    required this.server,
    required this.surahTotal,
    required this.surahList,
  });

  bool get isHafs => rewayaId == 1 || name.contains('حفص');

  bool get isMurattal => name.contains('مرتل');

  Uri? get _audioBase {
    final uri = Uri.tryParse(server.trim());
    if (uri == null ||
        !uri.isAbsolute ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        !uri.path.endsWith('/')) {
      return null;
    }
    return uri;
  }

  /// لا نعرض رواية إلا إذا كان مصدرها HTTPS صالحًا ولها سور فعلية.
  bool get isPlayable => _audioBase != null && surahList.isNotEmpty;

  /// يبني الرابط من `server` الذي أعاده المصدر فقط، ومن رقم مدرج في
  /// `surah_list`. لا نبدّل الجودة ولا نخترع مسارًا مثل 192kbps.
  String surahUrl(int surahNumber) {
    if (!surahList.contains(surahNumber)) {
      throw ArgumentError.value(
        surahNumber,
        'surahNumber',
        'السورة غير مدرجة في surah_list لهذه الرواية',
      );
    }
    final base = _audioBase;
    if (base == null) {
      throw ArgumentError.value(
        server,
        'server',
        'مصدر التلاوة يجب أن يكون مجلد HTTPS صالحًا',
      );
    }
    return base
        .resolve('${surahNumber.toString().padLeft(3, '0')}.mp3')
        .toString();
  }

  factory Moshaf.fromJson(Map<String, dynamic> j) => Moshaf(
    id: (j['id'] as num).toInt(),
    name: j['name'] as String? ?? '',
    rewayaId: (j['rewaya_id'] as num?)?.toInt() ?? 0,
    server: j['server'] as String? ?? '',
    surahTotal: (j['surah_total'] as num?)?.toInt() ?? 0,
    surahList: (j['surah_list'] as String? ?? '')
        .split(',')
        .where((s) => s.trim().isNotEmpty)
        .map((s) => int.tryParse(s.trim()) ?? 0)
        .where((n) => n > 0)
        .toList(growable: false),
  );
}

class Reciter {
  final int apiId;
  final String name;
  final List<Moshaf> moshafs;

  /// صورة اختيارية للقارئ إن وفرها المصدر عبر HTTPS.
  final String? imageUrl;

  const Reciter({
    required this.apiId,
    required this.name,
    required this.moshafs,
    this.imageUrl,
  });

  factory Reciter.fromJson(Map<String, dynamic> j) {
    final rawImage = (j['imageUrl'] ?? j['image_url']) as String?;
    final image = rawImage?.trim() ?? '';
    return Reciter(
      apiId: (j['id'] as num).toInt(),
      name: j['name'] as String? ?? '',
      imageUrl: image.startsWith('https://') && image.length > 'https://'.length
          ? image
          : null,
      moshafs: (j['moshaf'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(Moshaf.fromJson)
          .toList(growable: false),
    );
  }
}

class Hadith {
  final String bookKey;
  final int sectionId;
  final String sectionName;
  final int hadithNumber;
  final int arabicNumber;
  final String text;
  final List<String> grades;
  final int referenceBook;
  final int referenceHadith;
  final String searchText;

  const Hadith({
    required this.bookKey,
    required this.sectionId,
    required this.sectionName,
    required this.hadithNumber,
    required this.arabicNumber,
    required this.text,
    required this.grades,
    required this.referenceBook,
    required this.referenceHadith,
    required this.searchText,
  });

  String get reference => '$sectionName:$hadithNumber';

  Hadith copyWith({String? sectionName}) => Hadith(
    bookKey: bookKey,
    sectionId: sectionId,
    sectionName: sectionName ?? this.sectionName,
    hadithNumber: hadithNumber,
    arabicNumber: arabicNumber,
    text: text,
    grades: grades,
    referenceBook: referenceBook,
    referenceHadith: referenceHadith,
    searchText: searchText,
  );

  Map<String, dynamic> toMap() => {
    'book_key': bookKey,
    'section_id': sectionId,
    'section_name': sectionName,
    'hadith_number': hadithNumber,
    'arabic_number': arabicNumber,
    'text': text,
    'grades': jsonEncode(grades),
    'reference_book': referenceBook,
    'reference_hadith': referenceHadith,
    'search_text': searchText,
  };

  factory Hadith.fromMap(Map<String, Object?> m) {
    final raw = m['grades'] as String? ?? '[]';
    List<String> grades;
    try {
      grades = (jsonDecode(raw) as List<dynamic>)
          .map((e) => e.toString())
          .toList();
    } catch (_) {
      grades = const [];
    }
    return Hadith(
      bookKey: m['book_key'] as String? ?? '',
      sectionId: (m['section_id'] as num?)?.toInt() ?? 0,
      sectionName: m['section_name'] as String? ?? '',
      hadithNumber: (m['hadith_number'] as num).toInt(),
      arabicNumber: (m['arabic_number'] as num?)?.toInt() ?? 0,
      text: m['text'] as String? ?? '',
      grades: grades,
      referenceBook: (m['reference_book'] as num?)?.toInt() ?? 0,
      referenceHadith: (m['reference_hadith'] as num?)?.toInt() ?? 0,
      searchText: m['search_text'] as String? ?? '',
    );
  }
}

enum DownloadStatus { queued, downloading, done, failed, paused }

class DownloadItem {
  final String id;
  final String reciterKey;
  final int moshafId;
  final String reciterName;
  final int surahNumber;
  final String url;
  String localPath;
  int bytes;
  double progress;
  DownloadStatus status;
  String? error;

  DownloadItem({
    required this.id,
    required this.reciterKey,
    required this.moshafId,
    required this.reciterName,
    required this.surahNumber,
    required this.url,
    this.localPath = '',
    this.bytes = 0,
    this.progress = 0,
    this.status = DownloadStatus.queued,
    this.error,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'reciter_key': reciterKey,
    'moshaf_id': moshafId,
    'reciter_name': reciterName,
    'surah_number': surahNumber,
    'url': url,
    'local_path': localPath,
    'bytes': bytes,
    'progress': progress,
    'status': status.name,
    'error': error,
  };

  factory DownloadItem.fromMap(Map<String, Object?> m) => DownloadItem(
    id: m['id'] as String,
    reciterKey: m['reciter_key'] as String? ?? '',
    moshafId: (m['moshaf_id'] as num?)?.toInt() ?? 0,
    reciterName: m['reciter_name'] as String? ?? '',
    surahNumber: (m['surah_number'] as num).toInt(),
    url: m['url'] as String? ?? '',
    localPath: m['local_path'] as String? ?? '',
    bytes: (m['bytes'] as num?)?.toInt() ?? 0,
    progress: (m['progress'] as num?)?.toDouble() ?? 0,
    status: DownloadStatus.values.firstWhere(
      (s) => s.name == m['status'],
      orElse: () => DownloadStatus.queued,
    ),
    error: m['error'] as String?,
  );
}

enum SearchKind { ayah, hadith, surah, athkar, reciter, astronomy }

class SearchHit {
  final SearchKind kind;
  final String title;
  final String snippet;
  final String reference;
  final int surahNumber;
  final int ayahNumber;
  final String bookKey;
  final int hadithNumber;

  const SearchHit({
    required this.kind,
    required this.title,
    required this.snippet,
    required this.reference,
    this.surahNumber = 0,
    this.ayahNumber = 0,
    this.bookKey = '',
    this.hadithNumber = 0,
    this.subTab = 0,
  });

  /// تبويب فرعي مقترح عند الانتقال (مثل تبويب الفلك).
  final int subTab;
}
