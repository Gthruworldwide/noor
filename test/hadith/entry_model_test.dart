import 'package:flutter_test/flutter_test.dart';

import 'package:noor/hadith/models/hadith_grade.dart';
import 'package:noor/hadith/models/hadith_chapter.dart';
import 'package:noor/hadith/models/hadith_collection.dart';

void main() {
  group('Hadith Models', () {
    test('HadithEntry default creation', () {
      final entry = HadithEntry(
        collectionId: 'bukhari',
        chapterNumber: 1,
        chapterTitle: 'كتاب العلم',
        number: 1,
        text: 'حديث test',
        language: HadithLanguage.arabic,
        sourceUrl: '',
      );
      expect(entry.id, equals('bukhari:1:1'));
      expect(entry.hasNarrator, isFalse);
      expect(entry.hasGrade, isFalse);
    });

    test('HadithEntry with narrator and grade', () {
      final grade = HadithGrade(
        label: 'صحيح',
        gradedBy: 'البخاري',
        sourceName: 'Sahih Al-Bukhari',
        sourceUrl: 'https://sunnah.com/bukhari',
        sourceLabel: 'Sunnah.com',
      );
      final entry = HadithEntry(
        collectionId: 'bukhari',
        chapterNumber: 1,
        chapterTitle: 'كتاب العلم',
        number: 1,
        text: 'حديث test',
        language: HadithLanguage.arabic,
        sourceUrl: '',
        narrator: 'عائشة',
        grade: grade,
      );
      expect(entry.hasNarrator, isTrue);
      expect(entry.hasGrade, isTrue);
      expect(entry.grade!.label, equals('صحيح'));
    });

    test('HadithGrade isDocumented', () {
      final documentedGrade = HadithGrade(
        label: 'صحيح',
        gradedBy: 'البخاري',
        sourceName: 'Sahih Al-Bukhari',
        sourceUrl: 'https://sunnah.com/bukhari',
        sourceLabel: 'Sunnah.com',
      );
      expect(documentedGrade.isDocumented, isTrue);

      final undocumentedGrade = HadithGrade(
        label: '',
        gradedBy: '',
        sourceName: '',
        sourceUrl: '',
        sourceLabel: '',
      );
      expect(undocumentedGrade.isDocumented, isFalse);
    });

    test('HadithChapter has hadithCount', () {
      final entry1 = HadithEntry(
        collectionId: 'bukhari',
        chapterNumber: 1,
        chapterTitle: 'الكتاب',
        number: 1,
        text: 'حديث',
        language: HadithLanguage.arabic,
        sourceUrl: '',
      );
      final entry2 = HadithEntry(
        collectionId: 'bukhari',
        chapterNumber: 1,
        chapterTitle: 'الكتاب',
        number: 2,
        text: 'حديث',
        language: HadithLanguage.arabic,
        sourceUrl: '',
      );
      final chapter = HadithChapter(
        number: 1,
        title: 'باب العلم',
        hadiths: [entry1, entry2],
      );
      expect(chapter.hadithCount, equals(2));
    });

    test('HadithCollection reflects chapters and hadiths', () {
      final entry = HadithEntry(
        collectionId: 'bukhari',
        chapterNumber: 1,
        chapterTitle: 'الكتاب',
        number: 1,
        text: 'حديث',
        language: HadithLanguage.arabic,
        sourceUrl: '',
      );
      final chapter = HadithChapter(
        number: 1,
        title: 'باب العلم',
        hadiths: [entry],
      );
      final collection = HadithCollection(
        id: 'bukhari',
        title: 'صحيح البخاري',
        titleAr: 'صحيح البخاري',
        author: '',
        sourceUrl: '',
        chapters: [chapter],
        language: HadithLanguage.arabic,
      );
      expect(collection.hadithCount, equals(1));
      expect(collection.chapters.length, equals(1));
    });
  });
}

