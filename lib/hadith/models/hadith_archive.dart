import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/models/hadith_source.dart';
import 'package:noor/hadith/models/hadith_collection.dart';

///combinates a source with a language and stores the archive locally.
final class HadithArchive {
  const HadithArchive({
    required this.schemaVersion,
    required this.language,
    required this.source,
    required this.collection,
  });

  final int schemaVersion;
  final HadithLanguage language;
  final HadithSource source;
  final HadithCollection collection;
}
