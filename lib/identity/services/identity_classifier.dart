/// تصنيف اختيارات الهوية. المبدأ: لا تصنيف إلا بما اختاره المستخدم صراحةً،
/// ولا اشتقاق لأي صفة دينية أو صحية أو شخصية من الاختيارات.
library;

import '../models/identity_models.dart';

class IdentityClassifier {
  const IdentityClassifier();

  static const List<String> inferenceKeys = <String>[
    'faith',
    'devotion',
    'sect',
    'health',
    'personality',
    'destiny',
    'birth_date',
    'birth_time',
    'birth_place',
    'score',
    'rank',
    'zodiac',
    'horoscope',
    'compatibility',
    'medical',
    'fortune',
  ];

  static bool isForbiddenField(String key) =>
      NoorIdentity.forbiddenKeys.contains(key.toLowerCase());

  static Set<String> get allowedSubjectIds => <String>{
    ...KnowledgeInterest.values.map((e) => e.id),
    ...AstronomyInterest.values.map((e) => e.id),
  };

  static String labelForSubject(String id) {
    final knowledge = KnowledgeInterest.fromId(id);
    if (knowledge != null) return knowledge.labelAr;
    final astronomy = AstronomyInterest.fromId(id);
    if (astronomy != null) return astronomy.labelAr;
    return 'موضوع غير معروف';
  }

  /// يقرأ فقط المعرّفات المسموح بها؛ أي حقل ممنوع يُهمَل ولا يُشتق منه شيء.
  static Set<String> sanitizeFavorites(Object? raw) {
    if (raw is! List) return const <String>{};
    return raw.whereType<String>().where(allowedSubjectIds.contains).toSet();
  }

  Map<String, List<String>> selectedPaths(NoorIdentity identity) => {
    'معارف إسلامية': identity.knowledgeInterests.map((e) => e.labelAr).toList()
      ..sort(),
    'اهتمامات فلكية': identity.astronomyInterests.map((e) => e.labelAr).toList()
      ..sort(),
    'موضوعات مفضلة': identity.favoriteSubjectIds.map(labelForSubject).toList()
      ..sort(),
  };
}
