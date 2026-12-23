import '../core/api.dart';
import '../core/arabic.dart';
import '../core/db.dart';
import '../core/models.dart';
import '../core/surah_names.dart';
import '../hadith/models/hadith_entry.dart';
import '../hadith/services/hadith_service.dart';

class SearchResults {
  final List<SearchHit> ayahs;
  final List<SearchHit> hadiths;
  final List<SearchHit> surahs;

  const SearchResults({
    this.ayahs = const [],
    this.hadiths = const [],
    this.surahs = const [],
  });

  bool get isEmpty => ayahs.isEmpty && hadiths.isEmpty && surahs.isEmpty;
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

    return SearchResults(ayahs: ayahs, hadiths: hadiths, surahs: surahs);
  }
}
