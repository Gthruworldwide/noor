import '../core/api.dart';
import '../core/arabic.dart';
import '../core/constants.dart';
import '../core/db.dart';
import '../core/models.dart';
import '../core/surah_names.dart';
import 'ai_service.dart';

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
  SearchService({AppDatabase? db, AiService? ai, ApiClient? api})
    : _db = db ?? AppDatabase.instance,
      _ai = ai ?? AiService(api: api);

  final AppDatabase _db;
  final AiService _ai;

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
    final hadithRows = await _db.searchHadiths(q);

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
    for (final row in hadithRows) {
      final h = Hadith.fromMap(row);
      final bookName =
          kHadithBooks
              .where((b) => b.key == h.bookKey)
              .map((b) => b.arabicName)
              .firstOrNull ??
          h.bookKey;
      hadiths.add(
        SearchHit(
          kind: SearchKind.hadith,
          title: bookName,
          snippet: h.text,
          reference: '${h.sectionName} — حديث ${h.hadithNumber}',
          bookKey: h.bookKey,
          hadithNumber: h.hadithNumber,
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

  /// المراجع التي يقرّحها النموذج تُقبل فقط إن وُجدت فعليًا في قاعدة البيانات.
  Future<List<SearchHit>> meaningSearch(String description) async {
    final refs = await _ai.meaningRefs(description);
    final names = await _names();
    final hits = <SearchHit>[];

    for (final ref in refs) {
      final type = ref['type']?.toString();
      if (type == 'ayah') {
        final parts = ref['value']?.toString().split(':') ?? const [];
        if (parts.length != 2) continue;
        final s = int.tryParse(parts[0]);
        final a = int.tryParse(parts[1]);
        if (s == null || a == null) continue;
        final ayah = await _db.ayahBy(s, a);
        if (ayah == null) continue;
        hits.add(
          SearchHit(
            kind: SearchKind.ayah,
            title: names[s] ?? surahNameAr(s),
            snippet: ayah.text,
            reference: 'الآية $a',
            surahNumber: s,
            ayahNumber: a,
          ),
        );
      } else if (type == 'hadith') {
        final book = ref['book']?.toString() ?? '';
        final number = int.tryParse(ref['number']?.toString() ?? '');
        if (number == null || !kHadithBooks.any((b) => b.key == book)) continue;
        final hadith = await _db.hadithBy(book, number);
        if (hadith == null) continue;
        hits.add(
          SearchHit(
            kind: SearchKind.hadith,
            title: kHadithBooks.firstWhere((b) => b.key == book).arabicName,
            snippet: hadith.text,
            reference: '${hadith.sectionName} — حديث $number',
            bookKey: book,
            hadithNumber: number,
          ),
        );
      }
    }
    return hits;
  }
}
