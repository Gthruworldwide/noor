/// مصدر واحد للحديث (مثل: البخاري، مسلم).
final class HadithSource {
  const HadithSource({
    required this.id,
    required this.name,
    required this.url,
    required this.datasetUrl,
    required this.retrievedAt,
    required this.datasetVersion,
    required this.note,
  });

  final String id;
  final String name;
  final String url;
  final String? datasetUrl;
  final String retrievedAt;
  final String datasetVersion;
  final String note;
}
