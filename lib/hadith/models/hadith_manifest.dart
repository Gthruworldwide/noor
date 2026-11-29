import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/models/hadith_source.dart';
import 'package:noor/hadith/models/hadith_collection_ref.dart';

/// HadithManifest with grade glossary for offline display.
final class HadithManifest {
  const HadithManifest({
    required this.schemaVersion,
    required this.generatedAt,
    required this.sources,
    required this.collections,
    required this.attribution,
    required this.gradeGlossary,
  });

  final int schemaVersion;
  final String generatedAt;
  final List<HadithSource> sources;
  final List<HadithCollectionRef> collections;
  final String attribution;
  final Map<String, String> gradeGlossary;

  /// يحمّل الكتب المتاحة بلغة محددة من دون الخلط بين اللغتين.
  List<HadithCollectionRef> collectionsFor(HadithLanguage language) {
    return collections.where((c) => c.supports(language)).toList();
  }
}
