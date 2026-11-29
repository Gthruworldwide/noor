/// الأسماء الإنجليزية الرسمية لـ 114 سورة من مصدر quran.com الرسمي.
/// الحقل `name` هو `name_simple` (الاسم اللاتيني الرسمي)، و`translation` هو
/// `translated_name` (ترجمة المعنى). كليهما من quran.com ولا تُعدّل.
/// الصيغة للعرض في اللغة الإنجليزية: «Al-Fatihah — The Opener».
/// لا تُرسل هذه الأسماء لأي ترجمة آلية؛ هي أسماء علم ومعانٍ موثقة من المصدر.
library;

class SurahNameEn {
  const SurahNameEn({
    required this.number,
    required this.name,
    required this.translation,
  });

  final int number;

  /// الاسم اللاتيني الرسمي من quran.com (حقل name_simple).
  final String name;

  /// ترجمة المعنى من quran.com (حقل translated_name).
  final String translation;

  /// الصيغة الموحّدة للعرض: «Al-Fatihah — The Opener».
  String get display => '$name — $translation';
}

/// القائمة بالتر按照 رقم السورة (1..114).
const List<SurahNameEn> kSurahNamesEn = [
  SurahNameEn(number: 1, name: 'Al-Fatihah', translation: 'The Opener'),
  SurahNameEn(number: 2, name: 'Al-Baqarah', translation: 'The Cow'),
  SurahNameEn(number: 3, name: 'Ali \'Imran', translation: 'Family of Imran'),
  SurahNameEn(number: 4, name: 'An-Nisa', translation: 'The Women'),
  SurahNameEn(number: 5, name: 'Al-Ma\'idah', translation: 'The Table Spread'),
  SurahNameEn(number: 6, name: 'Al-An\'am', translation: 'The Cattle'),
  SurahNameEn(number: 7, name: 'Al-A\'raf', translation: 'The Heights'),
  SurahNameEn(number: 8, name: 'Al-Anfal', translation: 'The Spoils of War'),
  SurahNameEn(number: 9, name: 'At-Tawbah', translation: 'The Repentance'),
  SurahNameEn(number: 10, name: 'Yunus', translation: 'Jonah'),
  SurahNameEn(number: 11, name: 'Hud', translation: 'Hud'),
  SurahNameEn(number: 12, name: 'Yusuf', translation: 'Joseph'),
  SurahNameEn(number: 13, name: 'Ar-Ra\'d', translation: 'The Thunder'),
  SurahNameEn(number: 14, name: 'Ibrahim', translation: 'Abraham'),
  SurahNameEn(number: 15, name: 'Al-Hijr', translation: 'The Rocky Tract'),
  SurahNameEn(number: 16, name: 'An-Nahl', translation: 'The Bee'),
  SurahNameEn(number: 17, name: 'Al-Isra', translation: 'The Night Journey'),
  SurahNameEn(number: 18, name: 'Al-Kahf', translation: 'The Cave'),
  SurahNameEn(number: 19, name: 'Maryam', translation: 'Mary'),
  SurahNameEn(number: 20, name: 'Taha', translation: 'Ta-Ha'),
  SurahNameEn(number: 21, name: 'Al-Anbya', translation: 'The Prophets'),
  SurahNameEn(number: 22, name: 'Al-Hajj', translation: 'The Pilgrimage'),
  SurahNameEn(number: 23, name: 'Al-Mu\'minun', translation: 'The Believers'),
  SurahNameEn(number: 24, name: 'An-Nur', translation: 'The Light'),
  SurahNameEn(number: 25, name: 'Al-Furqan', translation: 'The Criterion'),
  SurahNameEn(number: 26, name: 'Ash-Shu\'ara', translation: 'The Poets'),
  SurahNameEn(number: 27, name: 'An-Naml', translation: 'The Ant'),
  SurahNameEn(number: 28, name: 'Al-Qasas', translation: 'The Stories'),
  SurahNameEn(number: 29, name: 'Al-\'Ankabut', translation: 'The Spider'),
  SurahNameEn(number: 30, name: 'Ar-Rum', translation: 'The Romans'),
  SurahNameEn(number: 31, name: 'Luqman', translation: 'Luqman'),
  SurahNameEn(number: 32, name: 'As-Sajdah', translation: 'The Prostration'),
  SurahNameEn(number: 33, name: 'Al-Ahzab', translation: 'The Combined Forces'),
  SurahNameEn(number: 34, name: 'Saba', translation: 'Sheba'),
  SurahNameEn(number: 35, name: 'Fatir', translation: 'Originator'),
  SurahNameEn(number: 36, name: 'Ya-Sin', translation: 'Ya Sin'),
  SurahNameEn(
    number: 37,
    name: 'As-Saffat',
    translation: 'Those who set the Ranks',
  ),
  SurahNameEn(number: 38, name: 'Sad', translation: 'The Letter "Saad"'),
  SurahNameEn(number: 39, name: 'Az-Zumar', translation: 'The Troops'),
  SurahNameEn(number: 40, name: 'Ghafir', translation: 'The Forgiver'),
  SurahNameEn(number: 41, name: 'Fussilat', translation: 'Explained in Detail'),
  SurahNameEn(number: 42, name: 'Ash-Shuraa', translation: 'The Consultation'),
  SurahNameEn(
    number: 43,
    name: 'Az-Zukhruf',
    translation: 'The Ornaments of Gold',
  ),
  SurahNameEn(number: 44, name: 'Ad-Dukhan', translation: 'The Smoke'),
  SurahNameEn(number: 45, name: 'Al-Jathiyah', translation: 'The Crouching'),
  SurahNameEn(
    number: 46,
    name: 'Al-Ahqaf',
    translation: 'The Wind-Curved Sandhills',
  ),
  SurahNameEn(number: 47, name: 'Muhammad', translation: 'Muhammad'),
  SurahNameEn(number: 48, name: 'Al-Fath', translation: 'The Victory'),
  SurahNameEn(number: 49, name: 'Al-Hujurat', translation: 'The Rooms'),
  SurahNameEn(number: 50, name: 'Qaf', translation: 'The Letter "Qaf"'),
  SurahNameEn(
    number: 51,
    name: 'Adh-Dhariyat',
    translation: 'The Winnowing Winds',
  ),
  SurahNameEn(number: 52, name: 'At-Tur', translation: 'The Mount'),
  SurahNameEn(number: 53, name: 'An-Najm', translation: 'The Star'),
  SurahNameEn(number: 54, name: 'Al-Qamar', translation: 'The Moon'),
  SurahNameEn(number: 55, name: 'Ar-Rahman', translation: 'The Beneficent'),
  SurahNameEn(number: 56, name: 'Al-Waqi\'ah', translation: 'The Inevitable'),
  SurahNameEn(number: 57, name: 'Al-Hadid', translation: 'The Iron'),
  SurahNameEn(
    number: 58,
    name: 'Al-Mujadila',
    translation: 'The Pleading Woman',
  ),
  SurahNameEn(number: 59, name: 'Al-Hashr', translation: 'The Exile'),
  SurahNameEn(
    number: 60,
    name: 'Al-Mumtahanah',
    translation: 'She that is to be examined',
  ),
  SurahNameEn(number: 61, name: 'As-Saf', translation: 'The Ranks'),
  SurahNameEn(
    number: 62,
    name: 'Al-Jumu\'ah',
    translation: 'The Congregation, Friday',
  ),
  SurahNameEn(number: 63, name: 'Al-Munafiqun', translation: 'The Hypocrites'),
  SurahNameEn(
    number: 64,
    name: 'At-Taghabun',
    translation: 'The Mutual Disillusion',
  ),
  SurahNameEn(number: 65, name: 'At-Talaq', translation: 'The Divorce'),
  SurahNameEn(number: 66, name: 'At-Tahrim', translation: 'The Prohibition'),
  SurahNameEn(number: 67, name: 'Al-Mulk', translation: 'The Sovereignty'),
  SurahNameEn(number: 68, name: 'Al-Qalam', translation: 'The Pen'),
  SurahNameEn(number: 69, name: 'Al-Haqqah', translation: 'The Reality'),
  SurahNameEn(
    number: 70,
    name: 'Al-Ma\'arij',
    translation: 'The Ascending Stairways',
  ),
  SurahNameEn(number: 71, name: 'Nuh', translation: 'Noah'),
  SurahNameEn(number: 72, name: 'Al-Jinn', translation: 'The Jinn'),
  SurahNameEn(
    number: 73,
    name: 'Al-Muzzammil',
    translation: 'The Enshrouded One',
  ),
  SurahNameEn(
    number: 74,
    name: 'Al-Muddaththir',
    translation: 'The Cloaked One',
  ),
  SurahNameEn(number: 75, name: 'Al-Qiyamah', translation: 'The Resurrection'),
  SurahNameEn(number: 76, name: 'Al-Insan', translation: 'The Man'),
  SurahNameEn(number: 77, name: 'Al-Mursalat', translation: 'The Emissaries'),
  SurahNameEn(number: 78, name: 'An-Naba', translation: 'The Tidings'),
  SurahNameEn(
    number: 79,
    name: 'An-Nazi\'at',
    translation: 'Those who drag forth',
  ),
  SurahNameEn(number: 80, name: '\'Abasa', translation: 'He Frowned'),
  SurahNameEn(number: 81, name: 'At-Takwir', translation: 'The Overthrowing'),
  SurahNameEn(number: 82, name: 'Al-Infitar', translation: 'The Cleaving'),
  SurahNameEn(number: 83, name: 'Al-Mutaffifin', translation: 'The Defrauding'),
  SurahNameEn(number: 84, name: 'Al-Inshiqaq', translation: 'The Sundering'),
  SurahNameEn(
    number: 85,
    name: 'Al-Buruj',
    translation: 'The Mansions of the Stars',
  ),
  SurahNameEn(number: 86, name: 'At-Tariq', translation: 'The Nightcommer'),
  SurahNameEn(number: 87, name: 'Al-A\'la', translation: 'The Most High'),
  SurahNameEn(
    number: 88,
    name: 'Al-Ghashiyah',
    translation: 'The Overwhelming',
  ),
  SurahNameEn(number: 89, name: 'Al-Fajr', translation: 'The Dawn'),
  SurahNameEn(number: 90, name: 'Al-Balad', translation: 'The City'),
  SurahNameEn(number: 91, name: 'Ash-Shams', translation: 'The Sun'),
  SurahNameEn(number: 92, name: 'Al-Layl', translation: 'The Night'),
  SurahNameEn(number: 93, name: 'Ad-Duhaa', translation: 'The Morning Hours'),
  SurahNameEn(number: 94, name: 'Ash-Sharh', translation: 'The Relief'),
  SurahNameEn(number: 95, name: 'At-Tin', translation: 'The Fig'),
  SurahNameEn(number: 96, name: 'Al-\'Alaq', translation: 'The Clot'),
  SurahNameEn(number: 97, name: 'Al-Qadr', translation: 'The Power'),
  SurahNameEn(number: 98, name: 'Al-Bayyinah', translation: 'The Clear Proof'),
  SurahNameEn(number: 99, name: 'Az-Zalzalah', translation: 'The Earthquake'),
  SurahNameEn(number: 100, name: 'Al-\'Adiyat', translation: 'The Courser'),
  SurahNameEn(number: 101, name: 'Al-Qari\'ah', translation: 'The Calamity'),
  SurahNameEn(
    number: 102,
    name: 'At-Takathur',
    translation: 'The Rivalry in world increase',
  ),
  SurahNameEn(number: 103, name: 'Al-\'Asr', translation: 'The Declining Day'),
  SurahNameEn(number: 104, name: 'Al-Humazah', translation: 'The Traducer'),
  SurahNameEn(number: 105, name: 'Al-Fil', translation: 'The Elephant'),
  SurahNameEn(number: 106, name: 'Quraysh', translation: 'Quraysh'),
  SurahNameEn(
    number: 107,
    name: 'Al-Ma\'un',
    translation: 'The Small kindnesses',
  ),
  SurahNameEn(number: 108, name: 'Al-Kawthar', translation: 'The Abundance'),
  SurahNameEn(number: 109, name: 'Al-Kafirun', translation: 'The Disbelievers'),
  SurahNameEn(number: 110, name: 'An-Nasr', translation: 'The Divine Support'),
  SurahNameEn(number: 111, name: 'Al-Masad', translation: 'The Palm Fiber'),
  SurahNameEn(number: 112, name: 'Al-Ikhlas', translation: 'The Sincerity'),
  SurahNameEn(number: 113, name: 'Al-Falaq', translation: 'The Daybreak'),
  SurahNameEn(number: 114, name: 'An-Nas', translation: 'Mankind'),
];

/// الاسم الإنجليزي الرسمي مع الترجمة، أو سلسلة فارغة إذا كان الرقم خارج النطاق.
String surahNameEnDisplay(int n) =>
    n < 1 || n > kSurahNamesEn.length ? '' : kSurahNamesEn[n - 1].display;

/// الاسم اللاتيني الرسمي فقط (name_simple) من quran.com.
String surahNameEnSimple(int n) =>
    n < 1 || n > kSurahNamesEn.length ? '' : kSurahNamesEn[n - 1].name;

/// ترجمة المعنى فقط (translated_name) من quran.com.
String surahNameEnTranslation(int n) =>
    n < 1 || n > kSurahNamesEn.length ? '' : kSurahNamesEn[n - 1].translation;
