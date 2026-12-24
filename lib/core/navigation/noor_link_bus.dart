/// عصب الربط المركزي بين وحدات التطبيق.
///
/// أي شاشة تحتاج فتح ميزة أخرى (آية، حديث، أذكار، تلاوة، فلك) تُرسل «نية»
/// هنا. الـ shell ينتقل إلى التبويب المناسب، والتبويب المستهدف يستهلك النية
/// وينفّذها. لا يحمل الناقل منطق عرض ولا أسرارًا.
library;

import 'package:flutter/foundation.dart';

/// التبويبات الرئيسية الخمسة بترتيب شريط التنقل.
enum AppTab {
  home('الرئيسية'),
  quran('القرآن'),
  hadith('الحديث والأذكار'),
  audio('الصوتيات'),
  prayerUniverse('المواقيت والكون');

  const AppTab(this.label);

  final String label;
}

/// نية تنقل واحدة؛ النوع الفرعي يحدد التبويب المستهدف ومعطياته.
sealed class NoorLinkIntent {
  const NoorLinkIntent();

  /// التبويب الذي يجب فتحه لتنفيذ النية.
  AppTab get targetTab;

  /// معرّف مختصر للاختبارات والتشخيص.
  String get debugLabel;
}

final class OpenQuranAyahIntent extends NoorLinkIntent {
  const OpenQuranAyahIntent({required this.surahId, this.ayahNumber});

  final int surahId;
  final int? ayahNumber;

  @override
  AppTab get targetTab => AppTab.quran;

  @override
  String get debugLabel => 'quran:$surahId:${ayahNumber ?? 1}';
}

final class OpenHadithIntent extends NoorLinkIntent {
  const OpenHadithIntent({required this.hadithId, this.sectionId});

  final String hadithId;
  final String? sectionId;

  @override
  AppTab get targetTab => AppTab.hadith;

  @override
  String get debugLabel => 'hadith:$hadithId';
}

final class OpenHadithSearchIntent extends NoorLinkIntent {
  const OpenHadithSearchIntent(this.query);

  final String query;

  @override
  AppTab get targetTab => AppTab.hadith;

  @override
  String get debugLabel => 'hadith-search:$query';
}

final class OpenAthkarCategoryIntent extends NoorLinkIntent {
  const OpenAthkarCategoryIntent(this.categoryId);

  final String categoryId;

  @override
  AppTab get targetTab => AppTab.hadith;

  @override
  String get debugLabel => 'athkar:$categoryId';
}

final class PlaySurahAudioIntent extends NoorLinkIntent {
  const PlaySurahAudioIntent({required this.surahId, this.reciterId});

  final int surahId;
  final String? reciterId;

  @override
  AppTab get targetTab => AppTab.audio;

  @override
  String get debugLabel => 'play:$surahId';
}

final class OpenAudioIntent extends NoorLinkIntent {
  const OpenAudioIntent({this.reciterId});

  final String? reciterId;

  @override
  AppTab get targetTab => AppTab.audio;

  @override
  String get debugLabel => 'audio:${reciterId ?? ''}';
}

final class OpenPrayerAstronomyIntent extends NoorLinkIntent {
  const OpenPrayerAstronomyIntent({this.subTabIndex = 0});

  /// 0 = المواقيت والقبلة، 1 = الفلك والكون.
  final int subTabIndex;

  @override
  AppTab get targetTab => AppTab.prayerUniverse;

  @override
  String get debugLabel => 'prayer-astronomy:$subTabIndex';
}

final class SwitchTabIntent extends NoorLinkIntent {
  const SwitchTabIntent(this.index);

  final int index;

  @override
  AppTab get targetTab {
    if (index < 0 || index >= AppTab.values.length) return AppTab.home;
    return AppTab.values[index];
  }

  @override
  String get debugLabel => 'tab:$index';
}

/// ناقل قابل للاختبار: نسخة عامة للتطبيق [instance] ونسخ منفصلة للاختبارات.
class NoorLinkBus extends ChangeNotifier {
  NoorLinkBus();

  /// النسخة المشتركة التي تستخدمها الشاشات.
  static final NoorLinkBus instance = NoorLinkBus();

  NoorLinkIntent? _pending;

  /// النية التي لم تُستهلك بعد؛ التبويب المبني لاحقًا يقرأها عند initState.
  NoorLinkIntent? get pending => _pending;

  void openQuranAyah(int surahId, {int? ayahNumber}) =>
      dispatch(OpenQuranAyahIntent(surahId: surahId, ayahNumber: ayahNumber));

  void openHadith(String hadithId, {String? sectionId}) =>
      dispatch(OpenHadithIntent(hadithId: hadithId, sectionId: sectionId));

  void searchHadith(String query) => dispatch(OpenHadithSearchIntent(query));

  void openAthkarCategory(String categoryId) =>
      dispatch(OpenAthkarCategoryIntent(categoryId));

  void playSurahAudio(int surahId, {String? reciterId}) =>
      dispatch(PlaySurahAudioIntent(surahId: surahId, reciterId: reciterId));

  void openAudio({String? reciterId}) =>
      dispatch(OpenAudioIntent(reciterId: reciterId));

  void openAstronomy({int subTab = 0}) =>
      dispatch(OpenPrayerAstronomyIntent(subTabIndex: subTab));

  void openPrayerTab({int subTabIndex = 0}) =>
      dispatch(OpenPrayerAstronomyIntent(subTabIndex: subTabIndex));

  /// ينقل إلى التبويب المحدد بالفهرس (0-4).
  void switchTab(int index) => dispatch(SwitchTabIntent(index));

  /// ينقل إلى تبويب المواقيت والكون مع التبويب الفرعي المطلوب.
  void openPrayerAndAstro({int subTabIndex = 0}) =>
      dispatch(OpenPrayerAstronomyIntent(subTabIndex: subTabIndex));

  /// ينشر نية جديدة؛ الأحدث تلغي ما لم يُستهلك قبلها.
  void dispatch(NoorLinkIntent intent) {
    _pending = intent;
    notifyListeners();
  }

  /// يستهلك النية إن كانت من النوع [T]، وإلا يبقيها للتبويب المستهدف.
  T? consume<T extends NoorLinkIntent>() {
    final current = _pending;
    if (current is T) {
      _pending = null;
      return current;
    }
    return null;
  }

  /// يمسح الحالة (للاختبارات أو عند الخروج).
  @visibleForTesting
  void reset() {
    _pending = null;
  }
}
