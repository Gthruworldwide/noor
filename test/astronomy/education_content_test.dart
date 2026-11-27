import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/data/education_content.dart';
import 'package:noor/astronomy/models/education_models.dart';

void main() {
  group('EducationContent', () {
    test('كل الموضوعات لها فصل صريح بين العلم والتاريخ والادعاء', () {
      final topics = EducationContent.topics();
      expect(topics.length, greaterThanOrEqualTo(6));
      for (final topic in topics) {
        expect(topic.id, isNotEmpty);
        expect(topic.titleAr, isNotEmpty);
        expect(topic.summaryAr, isNotEmpty);
        expect(
          topic.claims.map((c) => c.kind).toSet(),
          contains(EducationClaimKind.unverifiedClaim),
          reason: 'كل موضوع يجب أن يوضّح الادعاءات غير الموثّقة: ${topic.id}',
        );
        expect(
          topic.claims
              .where((c) => c.kind != EducationClaimKind.unverifiedClaim)
              .map((c) => c.kind)
              .toSet(),
          isNotEmpty,
          reason: 'كل موضوع يجب أن يحتوي معلومة موثّقة: ${topic.id}',
        );
      }
    });

    test('المصادر الموثّقة HTTPS واسم المصدر موجود', () {
      for (final topic in EducationContent.topics()) {
        for (final claim in topic.claims) {
          expect(
            claim.hasValidSource,
            isTrue,
            reason: '${topic.id}/${claim.titleAr}',
          );
          if (claim.kind == EducationClaimKind.unverifiedClaim) {
            expect(claim.sourceUrl, isEmpty);
            expect(claim.bodyAr, startsWith('ادعاء غير موثّق:'));
          } else {
            expect(claim.sourceUrl, startsWith('https://'));
            expect(claim.sourceName, isNotEmpty);
          }
        }
      }
    });

    test('النموذج يرفض ادعاءً غير موثّق بلا تنبيه صريح', () {
      const claim = EducationClaim(
        kind: EducationClaimKind.unverifiedClaim,
        titleAr: 'ادعاء',
        bodyAr: 'المريخ يسبب الحزن',
      );
      expect(claim.hasValidSource, isFalse);
      const sourced = EducationClaim(
        kind: EducationClaimKind.verifiedScience,
        titleAr: 'حقيقة',
        bodyAr: 'الشمس مصدر الضوء',
        sourceName: 'NASA',
        sourceUrl: 'https://science.nasa.gov/',
      );
      expect(sourced.hasValidSource, isTrue);
      const insecure = EducationClaim(
        kind: EducationClaimKind.historicalInterpretation,
        titleAr: 'تاريخ',
        bodyAr: 'تفسير قديم',
        sourceName: 'مصدر',
        sourceUrl: 'http://example.com',
      );
      expect(insecure.hasValidSource, isFalse);
    });

    test('الديكان 36 رقمًا بلا أسماء مُختلقة', () {
      expect(EducationContent.decanNumbers.length, 36);
      expect(EducationContent.decanNumbers.first, 1);
      expect(EducationContent.decanNumbers.last, 36);
      expect(EducationContent.decanNoteAr, contains('دون اختراع أسماء'));
      final decans = EducationContent.topicById('decans');
      expect(decans, isNotNull);
      expect(
        decans!.claims
            .where((c) => c.kind == EducationClaimKind.unverifiedClaim)
            .map((c) => c.bodyAr)
            .join(' '),
        contains('ادعاء غير موثّق'),
      );
    });

    test('توجد مادة تعليمية عن الفلك وحياة الإنسان بلا تشخيص شخصي', () {
      final topic = EducationContent.topicById('daily-life');
      expect(topic, isNotNull);
      expect(
        topic!.claims
            .where((c) => c.kind == EducationClaimKind.verifiedScience)
            .length,
        greaterThanOrEqualTo(4),
      );
      for (final claim in topic.claims) {
        if (claim.kind == EducationClaimKind.unverifiedClaim) {
          expect(claim.bodyAr, contains('لا تستخدم هذه الميزة'));
        }
      }
    });

    test('البحث بمعرّف موضوع غير موجود يعيد null', () {
      expect(EducationContent.topicById('horoscope'), isNull);
      expect(EducationContent.topicById('sirius'), isNotNull);
    });

    test('التسلسل JSON يحفظ نوع الادعاء ومصدره', () {
      final first = EducationContent.topics().first;
      final json = first.toJson();
      expect(json['id'], first.id);
      final claims = json['claims'] as List<Object?>;
      expect(claims.length, first.claims.length);
      expect((claims.first as Map<String, Object?>)['kind'], 'verifiedScience');
    });
  });
}
