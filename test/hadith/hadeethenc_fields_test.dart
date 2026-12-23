import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/core/arabic.dart';
import 'package:noor/hadith/data/hadith_archive_codec.dart';
import 'package:noor/hadith/models/hadith_entry.dart';
import 'package:noor/hadith/presentation/hadith_card.dart';

Map<String, dynamic> _readHadeethEnc(String language) {
  final raw = File('assets/data/hadith/$language/hadeethenc.json')
      .readAsStringSync(encoding: utf8);
  return jsonDecode(raw) as Map<String, dynamic>;
}

Map<String, dynamic> _itemById(Map<String, dynamic> archive, int id) {
  for (final rawChapter in archive['chapters'] as List<dynamic>) {
    final chapter = rawChapter as Map<String, dynamic>;
    for (final rawHadith in chapter['hadiths'] as List<dynamic>) {
      final hadith = rawHadith as Map<String, dynamic>;
      if (hadith['id'] == id) return hadith;
    }
  }
  throw StateError('hadith $id not found');
}

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

HadithGrade _documentedGrade(String label) => HadithGrade(
  label: label,
  gradedBy: '',
  sourceName: 'HadeethEnc.com',
  sourceUrl: 'https://hadeethenc.com',
  sourceLabel: label,
);

void main() {
  group('HadeethEnc source fields are preserved and isolated from display', () {
    test('fixed id, verbatim text, grade, attribution and searchText', () {
      final archive = _readHadeethEnc('ar');
      final item = _itemById(archive, 3377);
      final text = item['text'] as String;
      final searchText = item['searchText'] as String;

      expect(item['id'], 3377);
      expect(text, contains('يُدْخِلُنِي'));
      expect(searchText, isNot(text));
      expect(searchText, contains('يدخلني'));
      expect(searchText, isNot(contains('يُدْخِلُنِي')));
      expect(text.trim(), isNot(searchText));
      expect((item['grade'] as String).trim(), isNotEmpty);
      expect((item['attribution'] as String).trim(), isNotEmpty);

      final entry = HadithEntry(
        collectionId: 'hadeethenc',
        chapterNumber: 1,
        chapterTitle: 'تفسير القرآن',
        number: 3377,
        text: text,
        language: HadithLanguage.arabic,
        sourceUrl:
            'https://hadeethenc.com/api/v1/hadeeths/one?language=ar&id=3377',
        sourceName: 'HadeethEnc.com',
        sourceId: '${item['id']}',
        attribution: item['attribution'] as String,
        grade: _documentedGrade(item['grade'] as String),
      );

      // Display model keeps the original text untouched; search is separate.
      expect(entry.text, text);
      expect(entry.text, contains('يُدْخِلُنِي'));
      expect(entry.hasSourceId, isTrue);
      expect(entry.sourceId, '3377');
      expect(entry.hasSource, isTrue);
      expect(entry.hasAttribution, isTrue);
      expect(entry.hasGrade, isTrue);
    });

    testWidgets(
      'card shows source, fixed id, attribution and documented grade',
      (tester) async {
        final archive = _readHadeethEnc('ar');
        final item = _itemById(archive, 3377);
        final grade = item['grade'] as String;
        final attribution = item['attribution'] as String;
        final text = item['text'] as String;
        final entry = HadithEntry(
          collectionId: 'hadeethenc',
          chapterNumber: 1,
          chapterTitle: 'تفسير القرآن',
          number: 3377,
          text: text,
          language: HadithLanguage.arabic,
          sourceUrl:
              'https://hadeethenc.com/api/v1/hadeeths/one?language=ar&id=3377',
          sourceName: 'HadeethEnc.com',
          sourceId: '${item['id']}',
          attribution: attribution,
          grade: _documentedGrade(grade),
        );

        await tester.pumpWidget(
          _app(
            Scaffold(
              body: SingleChildScrollView(
                child: HadithCard(hadith: entry, onFavorite: () {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('المصدر: HadeethEnc.com'), findsOneWidget);
        expect(find.text('معرّف السجل في المصدر: 3377'), findsOneWidget);
        expect(find.text('التخريج: $attribution'), findsOneWidget);
        expect(find.text('الدرجة: $grade — HadeethEnc.com'), findsOneWidget);
        expect(find.textContaining('Sunnah.com'), findsNothing);

        final selectable = tester
            .widgetList<SelectableText>(find.byType(SelectableText))
            .map((widget) => widget.data)
            .toList();
        expect(selectable, contains(text));
        expect(selectable, isNot(contains(item['searchText'])));
      },
    );

    test('English archive anomaly is preserved verbatim', () {
      final archive = _readHadeethEnc('en');
      final item = _itemById(archive, 5338);
      final text = item['text'] as String;
      final searchText = item['searchText'] as String;
      expect(text.startsWith('\u0650'), isTrue);
      expect(searchText, isNot(text));
      expect(text, isNot(equals(ArabicText.normalize(text))));
    });
  });

  group('Hadeeth archive codec does not invent grades', () {
    const archiveJson = '''
{
  "schema_version": 1,
  "language": "ar",
  "source": {
    "id": "hadeethenc",
    "name": "HadeethEnc.com",
    "url": "https://hadeethenc.com",
    "dataset_url": "https://hadeethenc.com/api/v1",
    "retrieved_at": "2026-12-23"
  },
  "collection": {
    "id": "hadeethenc",
    "title": "الموسوعة الحديثية",
    "title_ar": "الموسوعة الحديثية",
    "author": "HadeethEnc.com",
    "source_url": "https://hadeethenc.com",
    "chapters": [
      {
        "number": 1,
        "title": "الفقه",
        "hadiths": [
          {
            "number": 1,
            "text": "إنما الأعمال بالنيات",
            "source_url": "https://hadeethenc.com/api/v1/hadeeths/one?language=ar&id=123",
            "source_id": 123,
            "source_name": "HadeethEnc.com",
            "attribution": "رواه البخاري"
          }
        ]
      }
    ]
  }
}
''';

    test('missing grade stays null while source fields are decoded', () {
      final archive = HadithArchiveCodec.decodeArchive(archiveJson);
      final entry = archive.collection.chapters.single.hadiths.single;
      expect(entry.hasGrade, isFalse);
      expect(entry.grade, isNull);
      expect(entry.hasSourceId, isTrue);
      expect(entry.sourceId, '123');
      expect(entry.sourceName, 'HadeethEnc.com');
      expect(entry.attribution, 'رواه البخاري');
      expect(entry.text, 'إنما الأعمال بالنيات');
    });

    testWidgets('card shows no grade when the record has none', (tester) async {
      final archive = HadithArchiveCodec.decodeArchive(archiveJson);
      final entry = archive.collection.chapters.single.hadiths.single;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: HadithCard(hadith: entry, onFavorite: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('المصدر: HadeethEnc.com'), findsOneWidget);
      expect(find.text('معرّف السجل في المصدر: 123'), findsOneWidget);
      expect(find.text('التخريج: رواه البخاري'), findsOneWidget);
      expect(find.textContaining('الدرجة:'), findsNothing);
      expect(find.textContaining('Sunnah.com'), findsNothing);
    });
  });
}
