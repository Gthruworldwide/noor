import 'package:flutter_test/flutter_test.dart';

import 'package:noor/hadith/models/hadith_grade.dart';

void main() {
  group('HadithGrade Model', () {
    test('HadithGrade with all fields', () {
      final grade = HadithGrade(
        label: 'hasan',
        gradedBy: 'التيمي',
        sourceName: 'Musnad Ahmad',
        sourceUrl: 'https://al-musnad.com',
        sourceLabel: 'Musnad Al-Iman',
      );
      expect(grade.label, equals('hasan'));
      expect(grade.gradedBy, equals('التيمي'));
      expect(grade.sourceName, equals('Musnad Ahmad'));
      expect(grade.sourceUrl, startsWith('https://'));
      expect(grade.sourceLabel, equals('Musnad Al-Iman'));
      expect(grade.isDocumented, isTrue);
    });

    test('HadithGrade empty is not documented', () {
      final grade = HadithGrade(
        label: '',
        gradedBy: '',
        sourceName: '',
        sourceUrl: '',
        sourceLabel: '',
      );
      expect(grade.isDocumented, isFalse);
    });

    test('HadithGrade partial fields', () {
      final grade = HadithGrade(
        label: 'weak',
        gradedBy: '',
        sourceName: '',
        sourceUrl: '',
        sourceLabel: '',
      );
      // gradedBy empty means isDocumented should be false
      expect(grade.isDocumented, isFalse);
    });
  });
}
