import 'package:noor/hadith/models/hadith_entry.dart';

/// HasithCollectionRef with language support for index displays.
final class HadithCollectionRef {
  const HadithCollectionRef({
    required this.id,
    required this.sourceId,
    required this.titleAr,
    required this.titleEn,
    required this.hadithCount,
    required this.chapterCount,
    required this.languages,
    required this.arAsset,
    required this.enAsset,
  });

  final String id;
  final String sourceId;
  final String titleAr;
  final String titleEn;
  final int hadithCount;
  final int chapterCount;
  final Set<HadithLanguage> languages;
  final String arAsset;
  final String enAsset;

  bool supports(HadithLanguage language) => languages.contains(language);

  String assetFor(HadithLanguage language) =>
      language == HadithLanguage.arabic ? arAsset : enAsset;

  String titleFor(HadithLanguage language) =>
      language == HadithLanguage.arabic ? titleAr : titleEn;
}
