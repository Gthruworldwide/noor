import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/core/models.dart';
import 'package:noor/core/navigation/noor_link_bus.dart';
import 'package:noor/features/search/search_screen.dart';
import 'package:noor/services/compound_recitation_parser.dart';
import 'package:noor/services/search_service.dart';

/// خدمة بحث ثابتة تعيد استعلامًا مركّبًا محددًا.
class _CompoundSearchService extends SearchService {
  @override
  Future<SearchResults> search(String query) async => const SearchResults(
    reciters: [
      SearchHit(
        kind: SearchKind.reciter,
        title: 'محمود خليل الحصري',
        snippet: 'مرتل',
        reference: 'قارئ · الكهف',
        bookKey: 'husary',
        surahNumber: 18,
      ),
    ],
    compound: CompoundRecitationMatch(
      surahId: 18,
      surahNameAr: 'الكهف',
      reciterId: 'husary',
      reciterNameAr: 'محمود خليل الحصري',
      riwaya: 'مرتل',
    ),
  );
}

void main() {
  setUp(() => NoorLinkBus.instance.reset());
  tearDown(() => NoorLinkBus.instance.reset());

  testWidgets('compound banner launches the matched surah and reciter', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SearchScreen(
                      initialQuery: 'الكهف الحصري',
                      searchService: _CompoundSearchService(),
                    ),
                  ),
                ),
                child: const Text('فتح البحث'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح البحث'));
    await tester.pumpAndSettle();

    expect(find.text('تشغيل الكهف'), findsOneWidget);
    expect(find.textContaining('بصوت محمود خليل الحصري'), findsOneWidget);

    await tester.tap(find.text('استماع'));
    await tester.pumpAndSettle();

    final intent = NoorLinkBus.instance.consume<PlaySurahAudioIntent>();
    expect(intent, isNotNull);
    expect(intent!.surahId, 18);
    expect(intent.reciterId, 'husary');
  });
}
