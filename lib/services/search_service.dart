import '../core/api.dart';
import '../core/arabic.dart';
import '../core/db.dart';
import '../core/index/master_index_repository.dart'
    show MasterIndexRepository, IndexCategory;
import '../core/models.dart';
import '../core/surah_names.dart';
import '../features/athkar/athkar_data.dart';
import '../hadith/models/hadith_entry.dart';
import '../hadith/services/hadith_service.dart';
import 'compound_recitation_parser.dart';
import 'reciter_catalog_service.dart';

class SearchResults {
  final List<SearchHit> ayahs;
  final List<SearchHit> hadiths;
  final List<SearchHit> surahs;
  final List<SearchHit> athkar;
  final List<SearchHit> reciters;
  final List<SearchHit> astronomy;

  /// استعلام مركّب «سورة … بصوت …» عند نجاح تحليله.
  final CompoundRecitationMatch? compound;

  const SearchResults({
    this.ayahs = const [],
    this.hadiths = const [],
    this.surahs = const [],
    this.athkar = const [],
    this.reciters = const [],
    this.astronomy = const [],
    this.compound,
  });

  bool get isEmpty =>
      ayahs.isEmpty &&
      hadiths.isEmpty &&
      surahs.isEmpty &&
      athkar.isEmpty &&
      reciters.isEmpty &&
      astronomy.isEmpty;
}

/// نتيجة بحث واحدة في كتالوج القراء.
class SearchReciterHit {
  const SearchReciterHit({
    required this.reciterId,
    required this.nameAr,
    required this.nameEn,
    this.riwaya,
  });

  final String reciterId;
  final String nameAr;

  /// الاسم الإنجليزي إن وفّره الكتالوج؛ كتالوج MP3Quran الحالي لا يوفّره
  /// فيبقى فارغًا.
  final String nameEn;

  /// نمط/رواية التلاوة كما وردت في الكتالوج (`styleAr`).
  final String? riwaya;
}

/// بحث في قائمة القراء المعتمدة في طبقة الصوتيات.
///
/// المطابقة تجري على نسخة مطبَّعة (تطبيع عربي) من الاستعلام والاسم والرواية،
/// بينما تعرض [SearchReciterHit] القيم الأصلية دون تعديل.
List<SearchReciterHit> searchReciters(
  String rawQuery,
  List<ReciterCatalogEntry> catalog,
) {
  final q = ArabicText.normalize(rawQuery.trim()).toLowerCase();
  if (q.isEmpty) return const [];

  final hits = <SearchReciterHit>[];
  for (final reciter in catalog) {
    final nameAr = ArabicText.normalize(reciter.nameAr).toLowerCase();
    final riwaya = ArabicText.normalize(reciter.styleAr).toLowerCase();
    if (!nameAr.contains(q) && !riwaya.contains(q)) continue;
    hits.add(
      SearchReciterHit(
        reciterId: reciter.id,
        nameAr: reciter.nameAr,
        nameEn: '',
        riwaya: reciter.styleAr.isEmpty ? null : reciter.styleAr,
      ),
    );
  }
  return hits.toList(growable: false);
}

/// بحث فوري في كل البيانات المخزّنة محليًا، مع بحث بالمعنى عبر Gemini
/// يُستخدم فيه الذكاء الاصطناعي للمراجع فقط، ثم تُجلب النصوص من المصدر المحلي.
class SearchService {
  SearchService({AppDatabase? db, ApiClient? api, HadithService? hadith})
    : _db = db ?? AppDatabase.instance,
      _hadith = hadith ?? HadithService();

  final AppDatabase _db;
  final HadithService _hadith;

  Map<int, String>? _surahNames;

  Future<Map<int, String>> _names() async {
    final cached = _surahNames;
    if (cached != null) return cached;
    // الأسماء من الكتالوج المولّد من مصدر المصحف، فتظهر حتى لو فشلت المزامنة.
    final map = {for (final m in kSurahCatalog) m.number: m.name};
    _surahNames = map;
    return map;
  }

  Future<SearchResults> search(String query) async {
    final q = ArabicText.normalize(query);
    if (q.isEmpty) return const SearchResults();

    final names = await _names();
    final ayahRows = await _db.searchAyahs(q);

    final ayahs = <SearchHit>[];
    for (final row in ayahRows) {
      final a = Ayah.fromMap(row);
      ayahs.add(
        SearchHit(
          kind: SearchKind.ayah,
          title: names[a.surahNumber] ?? surahNameAr(a.surahNumber),
          snippet: a.text,
          reference: 'الآية ${a.numberInSurah} — صفحة ${a.page}',
          surahNumber: a.surahNumber,
          ayahNumber: a.numberInSurah,
        ),
      );
    }

    final hadiths = <SearchHit>[];
    // البحث في أرشيف HadeethEnc المحلي الرسمي (واجهة عربية).
    final localHadiths = await _hadith.search(
      q,
      language: HadithLanguage.arabic,
    );
    for (final h in localHadiths) {
      hadiths.add(
        SearchHit(
          kind: SearchKind.hadith,
          title: 'الموسوعة الحديثية',
          snippet: h.text,
          reference: '${h.chapterTitle} — حديث ${h.number}',
          bookKey: h.collectionId,
          hadithNumber: h.number,
        ),
      );
    }

    final surahs = <SearchHit>[];
    for (final entry in names.entries) {
      if (ArabicText.normalize(entry.value).contains(q)) {
        surahs.add(
          SearchHit(
            kind: SearchKind.surah,
            title: entry.value,
            snippet: 'عدد آياتها ${surahAyahCount(entry.key)}',
            reference: 'سورة',
            surahNumber: entry.key,
          ),
        );
      }
    }

    final athkar = await _searchAthkar(q);
    final reciterResults = await _searchReciters(q);
    final astronomy = await _searchAstronomy(query);

    return SearchResults(
      ayahs: ayahs,
      hadiths: hadiths,
      surahs: surahs,
      athkar: athkar,
      reciters: reciterResults.hits,
      astronomy: astronomy,
      compound: reciterResults.compound,
    );
  }

  /// بحث محلي في فئات الأذكار ونصوصها المرفقة.
  Future<List<SearchHit>> _searchAthkar(String q) async {
    final hits = <SearchHit>[];
    try {
      final categories = await const AthkarRepository().load();
      for (final category in categories) {
        final matching = category.items
            .where(
              (item) =>
                  ArabicText.normalize('${item.titleAr} ${item.text}')
                      .contains(q),
            )
            .toList();
        final titleMatch = ArabicText.normalize(category.titleAr).contains(q);
        if (matching.isEmpty && !titleMatch) continue;
        hits.add(
          SearchHit(
            kind: SearchKind.athkar,
            title: category.titleAr,
            snippet: matching.isNotEmpty
                ? matching.first.text
                : category.titleAr,
            reference: 'أذكار · ${category.items.length} ذكرًا',
            bookKey: category.id,
          ),
        );
        if (hits.length >= 10) break;
      }
    } catch (_) {
      // غياب أصل الأذكار لا يُفشل بقية البحث.
    }
    return hits;
  }

  /// بحث في كتالوج القراء المحفوظ محليًا (قد يتعذّر دون اتصال).
  Future<({List<SearchHit> hits, CompoundRecitationMatch? compound})>
  _searchReciters(String q) async {
    final hits = <SearchHit>[];
    CompoundRecitationMatch? compound;
    try {
      final catalog = await ReciterCatalogService().load();
      // استعلام مركّب مثل «سورة الكهف بصوت الحصري»: نقدّم القارئ مع السورة.
      compound = parseCompoundRecitationQuery(
        rawQuery: q,
        surahs: kSurahCatalog,
        reciters: catalog.reciters,
      );
      if (compound != null) {
        hits.add(
          SearchHit(
            kind: SearchKind.reciter,
            title: compound.reciterNameAr,
            snippet: compound.riwaya ?? '',
            reference: 'قارئ · ${compound.surahNameAr}',
            bookKey: compound.reciterId,
            surahNumber: compound.surahId,
          ),
        );
      }
      for (final hit in searchReciters(q, catalog.reciters)) {
        if (hits.any((h) => h.bookKey == hit.reciterId)) continue;
        hits.add(
          SearchHit(
            kind: SearchKind.reciter,
            title: hit.nameAr,
            snippet: hit.riwaya ?? '',
            reference: 'قارئ',
            bookKey: hit.reciterId,
          ),
        );
        if (hits.length >= 10) break;
      }
    } catch (_) {
      // الكتالوج يحتاج تحميلًا أوليًا؛ نتجاهله بهدوء عند غيابه.
    }
    return (hits: hits, compound: compound);
  }

  /// بحث في عناصر الفهرس الفلكية وأحداث السنة.
  Future<List<SearchHit>> _searchAstronomy(String query) async {
    final hits = <SearchHit>[];
    try {
      final index = MasterIndexRepository();
      await index.ensureBuilt();
      final results = await index.search((
        text: query,
        kinds: {IndexCategory.astronomy, IndexCategory.event},
        limit: 10,
      ));
      for (final hit in results) {
        hits.add(
          SearchHit(
            kind: SearchKind.astronomy,
            title: hit.title,
            snippet: hit.subtitle,
            reference: 'الفلك',
            bookKey: hit.target,
            subTab: 1,
          ),
        );
      }
    } catch (_) {
      // الفهرس غير متاح لا يمنع نتائج القرآن والحديث.
    }
    return hits;
  }
}
