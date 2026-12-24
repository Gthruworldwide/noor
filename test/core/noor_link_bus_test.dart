import 'package:flutter_test/flutter_test.dart';

import 'package:noor/core/navigation/noor_link_bus.dart';

void main() {
  group('NoorLinkBus', () {
    test('every intent targets the expected tab', () {
      expect(
        const OpenQuranAyahIntent(surahId: 2, ayahNumber: 255).targetTab,
        AppTab.quran,
      );
      expect(const OpenHadithIntent(hadithId: '3377').targetTab, AppTab.hadith);
      expect(const OpenHadithSearchIntent('النية').targetTab, AppTab.hadith);
      expect(
        const OpenAthkarCategoryIntent('morning').targetTab,
        AppTab.hadith,
      );
      expect(const PlaySurahAudioIntent(surahId: 18).targetTab, AppTab.audio);
      expect(const OpenAudioIntent().targetTab, AppTab.audio);
      expect(
        const OpenPrayerAstronomyIntent().targetTab,
        AppTab.prayerUniverse,
      );
      expect(AppTab.values, hasLength(5));
    });

    test('dispatch stores the pending intent and notifies listeners', () {
      final bus = NoorLinkBus();
      addTearDown(bus.dispose);
      var notified = 0;
      bus.addListener(() => notified++);

      bus.openQuranAyah(1);

      expect(notified, 1);
      final intent = bus.pending;
      expect(intent, isA<OpenQuranAyahIntent>());
      final ayah = intent! as OpenQuranAyahIntent;
      expect(ayah.surahId, 1);
      expect(ayah.ayahNumber, isNull);
    });

    test('all five public links produce their intents', () {
      final bus = NoorLinkBus();
      addTearDown(bus.dispose);

      bus.openQuranAyah(2, ayahNumber: 255);
      expect(
        (bus.consume<OpenQuranAyahIntent>() as OpenQuranAyahIntent).ayahNumber,
        255,
      );

      bus.openHadith('3377', sectionId: 'تفسير القرآن');
      final hadith = bus.consume<OpenHadithIntent>();
      expect(hadith?.hadithId, '3377');
      expect(hadith?.sectionId, 'تفسير القرآن');

      bus.openAthkarCategory('morning');
      expect(bus.consume<OpenAthkarCategoryIntent>()?.categoryId, 'morning');

      bus.playSurahAudio(18, reciterId: 'husary');
      final play = bus.consume<PlaySurahAudioIntent>();
      expect(play?.surahId, 18);
      expect(play?.reciterId, 'husary');

      bus.openAstronomy(subTab: 1);
      expect(bus.consume<OpenPrayerAstronomyIntent>()?.subTabIndex, 1);
    });

    test('consume takes only the matching type and clears it', () {
      final bus = NoorLinkBus();
      addTearDown(bus.dispose);
      bus.openHadith('3377');

      // النية لا تستهلكها شاشة من نوع آخر.
      expect(bus.consume<OpenQuranAyahIntent>(), isNull);
      expect(bus.pending, isNotNull);

      expect(bus.consume<OpenHadithIntent>()?.hadithId, '3377');
      expect(bus.pending, isNull);
    });

    test('a newer intent replaces an unconsumed one', () {
      final bus = NoorLinkBus();
      addTearDown(bus.dispose);
      bus.playSurahAudio(1);
      bus.openPrayerTab(subTabIndex: 1);

      expect(bus.consume<PlaySurahAudioIntent>(), isNull);
      expect(bus.consume<OpenPrayerAstronomyIntent>()?.subTabIndex, 1);
    });

    test('selecting a reciter emits PlaySurahAudio and consumes cleanly', () {
      final bus = NoorLinkBus();
      addTearDown(bus.dispose);

      // `dispatch` هو مكافئ `emit` في الناقل المركزي.
      bus.dispatch(
        const PlaySurahAudioIntent(surahId: 18, reciterId: 'minshawi_murattal'),
      );

      final intent = bus.consume<PlaySurahAudioIntent>();
      expect(intent, isNotNull);
      expect(intent!.surahId, 18);
      expect(intent.reciterId, 'minshawi_murattal');
      expect(bus.consume<PlaySurahAudioIntent>(), isNull);
    });

    test('reset clears the pending intent', () {
      final bus = NoorLinkBus();
      addTearDown(bus.dispose);
      bus.searchHadith('اختبار');
      bus.reset();
      expect(bus.pending, isNull);
    });
  });
}
