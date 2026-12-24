/// فلاتر نتائج البحث الموحّد في `SearchView`.
///
/// «الكل» يجمع كل المصادر المعروضة، والبقية تُضيّق النتائج إلى نوع واحد.
enum SearchFilterCategory {
  all('الكل'),
  ayahs('الآيات'),
  hadiths('الأحاديث'),
  reciters('القراء');

  final String label;
  const SearchFilterCategory(this.label);
}
