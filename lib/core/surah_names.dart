/// ملف مولّد آليًا — لا تُعدّل يدويًا.
/// المصدر: https://api.alquran.cloud/v1/quran/quran-uthmani
/// تاريخ التوليد: 2026-11-28T22:18:12Z
/// السكربت: scripts/generate_surah_catalog.ps1
/// الاسم وعدد الآيات ونوع النزول منعكسة كما وردت في الرد الخام للمصدر.
/// النص القرآني نفسه لا يُلمس هنا؛ هذا بيانات وصفية للعرض فقط.

library;

const String kSurahCatalogAsset = 'assets/quran/surah_catalog.json';
const String kSurahCatalogSource =
    'https://api.alquran.cloud/v1/quran/quran-uthmani';
const String kSurahCatalogGeneratedAt = '2026-11-28T22:18:12Z';
const int kSurahCount = 114;

class SurahMeta {
  const SurahMeta({
    required this.number,
    required this.name,
    required this.ayahCount,
    required this.revelationType,
  });

  final int number;
  final String name;
  final int ayahCount;
  final String revelationType;
}

/// الأسماء الـ114 بالترتيب، جاهزة بلا شبكة حتى لو فشلت مزامنة النص.
const List<SurahMeta> kSurahCatalog = [
  SurahMeta(
    number: 1,
    name: 'سُورَةُ ٱلْفَاتِحَةِ',
    ayahCount: 7,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 2,
    name: 'سُورَةُ البَقَرَةِ',
    ayahCount: 286,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 3,
    name: 'سُورَةُ آلِ عِمۡرَانَ',
    ayahCount: 200,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 4,
    name: 'سُورَةُ النِّسَاءِ',
    ayahCount: 176,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 5,
    name: 'سُورَةُ المَائـِدَةِ',
    ayahCount: 120,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 6,
    name: 'سُورَةُ الأَنۡعَامِ',
    ayahCount: 165,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 7,
    name: 'سُورَةُ الأَعۡرَافِ',
    ayahCount: 206,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 8,
    name: 'سُورَةُ الأَنفَالِ',
    ayahCount: 75,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 9,
    name: 'سُورَةُ التَّوۡبَةِ',
    ayahCount: 129,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 10,
    name: 'سُورَةُ يُونُسَ',
    ayahCount: 109,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 11,
    name: 'سُورَةُ هُودٍ',
    ayahCount: 123,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 12,
    name: 'سُورَةُ يُوسُفَ',
    ayahCount: 111,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 13,
    name: 'سُورَةُ الرَّعۡدِ',
    ayahCount: 43,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 14,
    name: 'سُورَةُ إِبۡرَاهِيمَ',
    ayahCount: 52,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 15,
    name: 'سُورَةُ الحِجۡرِ',
    ayahCount: 99,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 16,
    name: 'سُورَةُ النَّحۡلِ',
    ayahCount: 128,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 17,
    name: 'سُورَةُ الإِسۡرَاءِ',
    ayahCount: 111,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 18,
    name: 'سُورَةُ الكَهۡفِ',
    ayahCount: 110,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 19,
    name: 'سُورَةُ مَرۡيَمَ',
    ayahCount: 98,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 20,
    name: 'سُورَةُ طه',
    ayahCount: 135,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 21,
    name: 'سُورَةُ الأَنبِيَاءِ',
    ayahCount: 112,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 22,
    name: 'سُورَةُ الحَجِّ',
    ayahCount: 78,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 23,
    name: 'سُورَةُ المُؤۡمِنُونَ',
    ayahCount: 118,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 24,
    name: 'سُورَةُ النُّورِ',
    ayahCount: 64,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 25,
    name: 'سُورَةُ الفُرۡقَانِ',
    ayahCount: 77,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 26,
    name: 'سُورَةُ الشُّعَرَاءِ',
    ayahCount: 227,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 27,
    name: 'سُورَةُ النَّمۡلِ',
    ayahCount: 93,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 28,
    name: 'سُورَةُ القَصَصِ',
    ayahCount: 88,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 29,
    name: 'سُورَةُ العَنكَبُوتِ',
    ayahCount: 69,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 30,
    name: 'سُورَةُ الرُّومِ',
    ayahCount: 60,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 31,
    name: 'سُورَةُ لُقۡمَانَ',
    ayahCount: 34,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 32,
    name: 'سُورَةُ السَّجۡدَةِ',
    ayahCount: 30,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 33,
    name: 'سُورَةُ الأَحۡزَابِ',
    ayahCount: 73,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 34,
    name: 'سُورَةُ سَبَإٍ',
    ayahCount: 54,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 35,
    name: 'سُورَةُ فَاطِرٍ',
    ayahCount: 45,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 36,
    name: 'سُورَةُ يسٓ',
    ayahCount: 83,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 37,
    name: 'سُورَةُ الصَّافَّاتِ',
    ayahCount: 182,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 38,
    name: 'سُورَةُ صٓ',
    ayahCount: 88,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 39,
    name: 'سُورَةُ الزُّمَرِ',
    ayahCount: 75,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 40,
    name: 'سُورَةُ غَافِرٍ',
    ayahCount: 85,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 41,
    name: 'سُورَةُ فُصِّلَتۡ',
    ayahCount: 54,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 42,
    name: 'سُورَةُ الشُّورَىٰ',
    ayahCount: 53,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 43,
    name: 'سُورَةُ الزُّخۡرُفِ',
    ayahCount: 89,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 44,
    name: 'سُورَةُ الدُّخَانِ',
    ayahCount: 59,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 45,
    name: 'سُورَةُ الجَاثِيَةِ',
    ayahCount: 37,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 46,
    name: 'سُورَةُ الأَحۡقَافِ',
    ayahCount: 35,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 47,
    name: 'سُورَةُ مُحَمَّدٍ',
    ayahCount: 38,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 48,
    name: 'سُورَةُ الفَتۡحِ',
    ayahCount: 29,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 49,
    name: 'سُورَةُ الحُجُرَاتِ',
    ayahCount: 18,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 50,
    name: 'سُورَةُ قٓ',
    ayahCount: 45,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 51,
    name: 'سُورَةُ الذَّارِيَاتِ',
    ayahCount: 60,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 52,
    name: 'سُورَةُ الطُّورِ',
    ayahCount: 49,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 53,
    name: 'سُورَةُ النَّجۡمِ',
    ayahCount: 62,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 54,
    name: 'سُورَةُ القَمَرِ',
    ayahCount: 55,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 55,
    name: 'سُورَةُ الرَّحۡمَٰن',
    ayahCount: 78,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 56,
    name: 'سُورَةُ الوَاقِعَةِ',
    ayahCount: 96,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 57,
    name: 'سُورَةُ الحَدِيدِ',
    ayahCount: 29,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 58,
    name: 'سُورَةُ المُجَادلَةِ',
    ayahCount: 22,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 59,
    name: 'سُورَةُ الحَشۡرِ',
    ayahCount: 24,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 60,
    name: 'سُورَةُ المُمۡتَحنَةِ',
    ayahCount: 13,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 61,
    name: 'سُورَةُ الصَّفِّ',
    ayahCount: 14,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 62,
    name: 'سُورَةُ الجُمُعَةِ',
    ayahCount: 11,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 63,
    name: 'سُورَةُ المُنَافِقُونَ',
    ayahCount: 11,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 64,
    name: 'سُورَةُ التَّغَابُنِ',
    ayahCount: 18,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 65,
    name: 'سُورَةُ الطَّلَاقِ',
    ayahCount: 12,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 66,
    name: 'سُورَةُ التَّحۡرِيمِ',
    ayahCount: 12,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 67,
    name: 'سُورَةُ المُلۡكِ',
    ayahCount: 30,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 68,
    name: 'سُورَةُ القَلَمِ',
    ayahCount: 52,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 69,
    name: 'سُورَةُ الحَاقَّةِ',
    ayahCount: 52,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 70,
    name: 'سُورَةُ المَعَارِجِ',
    ayahCount: 44,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 71,
    name: 'سُورَةُ نُوحٍ',
    ayahCount: 28,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 72,
    name: 'سُورَةُ الجِنِّ',
    ayahCount: 28,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 73,
    name: 'سُورَةُ المُزَّمِّلِ',
    ayahCount: 20,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 74,
    name: 'سُورَةُ المُدَّثِّرِ',
    ayahCount: 56,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 75,
    name: 'سُورَةُ القِيَامَةِ',
    ayahCount: 40,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 76,
    name: 'سُورَةُ الإِنسَانِ',
    ayahCount: 31,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 77,
    name: 'سُورَةُ المُرۡسَلَاتِ',
    ayahCount: 50,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 78,
    name: 'سُورَةُ النَّبَإِ',
    ayahCount: 40,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 79,
    name: 'سُورَةُ النَّازِعَاتِ',
    ayahCount: 46,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 80,
    name: 'سُورَةُ عَبَسَ',
    ayahCount: 42,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 81,
    name: 'سُورَةُ التَّكۡوِيرِ',
    ayahCount: 29,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 82,
    name: 'سُورَةُ الانفِطَارِ',
    ayahCount: 19,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 83,
    name: 'سُورَةُ المُطَفِّفِينَ',
    ayahCount: 36,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 84,
    name: 'سُورَةُ الانشِقَاقِ',
    ayahCount: 25,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 85,
    name: 'سُورَةُ البُرُوجِ',
    ayahCount: 22,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 86,
    name: 'سُورَةُ الطَّارِقِ',
    ayahCount: 17,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 87,
    name: 'سُورَةُ الأَعۡلَىٰ',
    ayahCount: 19,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 88,
    name: 'سُورَةُ الغَاشِيَةِ',
    ayahCount: 26,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 89,
    name: 'سُورَةُ الفَجۡرِ',
    ayahCount: 30,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 90,
    name: 'سُورَةُ البَلَدِ',
    ayahCount: 20,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 91,
    name: 'سُورَةُ الشَّمۡسِ',
    ayahCount: 15,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 92,
    name: 'سُورَةُ اللَّيۡلِ',
    ayahCount: 21,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 93,
    name: 'سُورَةُ الضُّحَىٰ',
    ayahCount: 11,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 94,
    name: 'سُورَةُ الشَّرۡحِ',
    ayahCount: 8,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 95,
    name: 'سُورَةُ التِّينِ',
    ayahCount: 8,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 96,
    name: 'سُورَةُ العَلَقِ',
    ayahCount: 19,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 97,
    name: 'سُورَةُ القَدۡرِ',
    ayahCount: 5,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 98,
    name: 'سُورَةُ البَيِّنَةِ',
    ayahCount: 8,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 99,
    name: 'سُورَةُ الزَّلۡزَلَةِ',
    ayahCount: 8,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 100,
    name: 'سُورَةُ العَادِيَاتِ',
    ayahCount: 11,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 101,
    name: 'سُورَةُ القَارِعَةِ',
    ayahCount: 11,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 102,
    name: 'سُورَةُ التَّكَاثُرِ',
    ayahCount: 8,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 103,
    name: 'سُورَةُ العَصۡرِ',
    ayahCount: 3,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 104,
    name: 'سُورَةُ الهُمَزَةِ',
    ayahCount: 9,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 105,
    name: 'سُورَةُ الفِيلِ',
    ayahCount: 5,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 106,
    name: 'سُورَةُ قُرَيۡشٍ',
    ayahCount: 4,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 107,
    name: 'سُورَةُ المَاعُونِ',
    ayahCount: 7,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 108,
    name: 'سُورَةُ الكَوۡثَرِ',
    ayahCount: 3,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 109,
    name: 'سُورَةُ الكَافِرُونَ',
    ayahCount: 6,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 110,
    name: 'سُورَةُ النَّصۡرِ',
    ayahCount: 3,
    revelationType: 'Medinan',
  ),
  SurahMeta(
    number: 111,
    name: 'سُورَةُ المَسَدِ',
    ayahCount: 5,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 112,
    name: 'سُورَةُ الإِخۡلَاصِ',
    ayahCount: 4,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 113,
    name: 'سُورَةُ الفَلَقِ',
    ayahCount: 5,
    revelationType: 'Meccan',
  ),
  SurahMeta(
    number: 114,
    name: 'سُورَةُ النَّاسِ',
    ayahCount: 6,
    revelationType: 'Meccan',
  ),
];

/// لا يُعرض أبدًا «سورة رقم» كبديل؛ النطاق خارج 1..114 يعطي وصفًا عامًا.
String surahNameAr(int n) {
  if (n < 1 || n > kSurahCatalog.length) return 'اسم السورة غير متاح';
  return kSurahCatalog[n - 1].name;
}

int surahAyahCount(int n) =>
    n < 1 || n > kSurahCatalog.length ? 0 : kSurahCatalog[n - 1].ayahCount;

String surahRevelationType(int n) => n < 1 || n > kSurahCatalog.length
    ? ''
    : kSurahCatalog[n - 1].revelationType;
