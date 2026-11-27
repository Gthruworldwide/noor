/// نماذج المحتوى التعليمي. الفصل بين «علم مؤكد» و«تفسير تاريخي» و«ادعاء غير
/// موثّق» إلزامي على مستوى البيانات، وليس مجرد تنسيق في الواجهة.
library;

enum EducationClaimKind {
  verifiedScience,
  historicalInterpretation,
  unverifiedClaim,
}

class EducationClaim {
  final EducationClaimKind kind;
  final String titleAr;
  final String bodyAr;
  final String sourceName;
  final String sourceUrl;
  final String? noteAr;

  const EducationClaim({
    required this.kind,
    required this.titleAr,
    required this.bodyAr,
    this.sourceName = '',
    this.sourceUrl = '',
    this.noteAr,
  });

  /// الادعاءات غير الموثّقة تُعرض بصيغة تحذيرية، ولا تحتاج مصدر إثبات.
  /// أما العلم والتاريخ فيلزمهما مصدر HTTPS صريح.
  bool get hasValidSource => kind == EducationClaimKind.unverifiedClaim
      ? bodyAr.startsWith('ادعاء غير موثّق:')
      : sourceName.trim().isNotEmpty && sourceUrl.startsWith('https://');

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'title_ar': titleAr,
    'body_ar': bodyAr,
    'source_name': sourceName,
    'source_url': sourceUrl,
    'note_ar': noteAr,
  };
}

class EducationTopic {
  final String id;
  final String titleAr;
  final String summaryAr;
  final List<EducationClaim> claims;

  const EducationTopic({
    required this.id,
    required this.titleAr,
    required this.summaryAr,
    required this.claims,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'title_ar': titleAr,
    'summary_ar': summaryAr,
    'claims': claims.map((c) => c.toJson()).toList(),
  };
}
