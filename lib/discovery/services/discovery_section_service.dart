/// يبني الأقسام الأربعة المستقلة من مصادر موجودة فعلًا: المصحف المخزّن،
/// الأحاديث المخزّنة، كتالوج الأحداث الموثّق، والمادة التعليمية المراجعة.
/// لا يُنشئ نصًا دينيًا ولا حدثًا ولا رأيًا personalيًا.
library;

import '../../astronomy/data/education_content.dart';
import '../../astronomy/models/education_models.dart';
import '../../core/db.dart';
import '../../core/models.dart';
import '../../core/prefs.dart';
import '../../identity/models/adaptive_models.dart';
import '../../identity/models/identity_models.dart';
import '../models/discovery_models.dart';
import '../models/discovery_sections.dart';
import 'daily_discovery_engine.dart';
import 'discovery_personalizer.dart';

class DiscoverySectionService {
  const DiscoverySectionService({this.db});

  final AppDatabase? db;

  Future<List<DiscoverySectionData>> build({
    required NoorIdentity identity,
    required DiscoveryFeed feed,
  }) async {
    return [
      await _religious(identity, feed),
      _astronomy(identity, feed),
      _historical(identity),
      _scientific(identity, feed),
    ];
  }

  Future<DiscoverySectionData> _religious(
    NoorIdentity identity,
    DiscoveryFeed feed,
  ) async {
    final items = <SectionItem>[];
    if (identity.knowledgeInterests.contains(KnowledgeInterest.quran)) {
      final ayah = await _lastAyah();
      if (ayah == null) {
        items.add(
          const SectionItem(
            id: 'unavailable-quran',
            titleAr: 'القرآن',
            bodyAr: 'لم يُخزَّن المصحف محليًا بعد؛ لا يُعرض نص مُختلق.',
            sourceAr: 'alquran.cloud / quran-uthmani',
          ),
        );
      } else {
        items.add(
          SectionItem(
            id: 'interest-quran',
            titleAr: 'آخر موضع قراءة: ${ayah.reference}',
            bodyAr: ayah.text,
            sourceAr: 'alquran.cloud / quran-uthmani — ${ayah.reference}',
          ),
        );
      }
      items.add(
        const SectionItem(
          id: 'unavailable-tafsir',
          titleAr: 'التفسير',
          bodyAr: 'لا تتوفر مادة تفسير موثّقة محليًا في هذه النسخة؛ لا يُنسب تفسير من الهوية.',
          sourceAr: 'غير متوفر محليًا',
        ),
      );
    }
    if (identity.knowledgeInterests.contains(KnowledgeInterest.hadith) ||
        identity.knowledgeInterests.contains(
          KnowledgeInterest.hadithNarrators,
        )) {
      final hadith = await _firstHadith();
      if (hadith == null) {
        items.add(
          const SectionItem(
            id: 'unavailable-hadith',
            titleAr: 'الحديث',
            bodyAr: 'لم تُحمّل أي طبعة حديث عربية بعد؛ لا يُعرض متن مفترض.',
            sourceAr: 'fawazahmed0/hadith-api',
          ),
        );
      } else {
        items.add(
          SectionItem(
            id: 'interest-hadith',
            titleAr: 'حديث من طبعة محمّلة: ${hadith.reference}',
            bodyAr: hadith.text,
            detailAr: hadith.grades.isEmpty
                ? 'لم ترد درجة صريحة في بيانات المصدر.'
                : 'الدرجة كما وردت: ${hadith.grades.join('، ')}',
            sourceAr:
                'fawazahmed0/hadith-api — ${hadith.bookKey} / ${hadith.reference}',
          ),
        );
      }
    }
    if (feed.prayer != null) {
      items.add(
        SectionItem(
          id: 'interest-prayer',
          titleAr: 'مواقيت اليوم',
          bodyAr:
              'الصلاة القادمة: ${feed.prayer!.nextPrayerAr}. '
              '${feed.prayer!.locationLabelAr}',
          sourceAr: 'حساب محلي عبر adhan_dart',
        ),
      );
    }
    for (final focus in _approvedFocus(identity)) {
      items.add(
        SectionItem(
          id: 'interest-$focus',
          titleAr: DiscoveryPersonalizer.islamicPrompts.entries
              .firstWhere(
                (entry) => entry.value == focus,
                orElse: () =>
                    const MapEntry(KnowledgeInterest.quran, 'مراجعة تعليمية'),
              )
              .key
              .labelAr,
          bodyAr: focus,
          sourceAr: 'اقتراح مراجعة من اهتماماتك — لا يُولّد نصًا دينيًا',
        ),
      );
    }
    for (final interest in identity.knowledgeInterests) {
      final prompt = DiscoveryPersonalizer.islamicPrompts[interest];
      if (prompt == null) continue;
      items.add(
        SectionItem(
          id: 'interest-${interest.id}',
          titleAr: interest.labelAr,
          bodyAr: prompt,
          sourceAr: 'اقتراح مراجعة من اختيارك — لا يُولّد نصًا دينيًا',
        ),
      );
    }
    return DiscoverySectionData(
      section: DiscoverySection.religious,
      items: _dedupe(items),
      unavailableAr: items.isEmpty ? 'لم تختر اهتمامات دينية بعد.' : null,
    );
  }

  DiscoverySectionData _astronomy(NoorIdentity identity, DiscoveryFeed feed) {
    final items = <SectionItem>[];
    for (final view in feed.events) {
      final event = view.event;
      items.add(
        SectionItem(
          id: view.matchesInterests
              ? 'interest-event-${event.id}'
              : 'event-${event.id}',
          titleAr: event.titleAr,
          bodyAr: '${event.timeLabelAr}\n${event.descriptionAr}',
          detailAr: <String>[
            'المنطقة كما ذكرها المصدر: ${event.visibilityRegionAr}',
            'شروط الرصد: ${event.visibilityConditionsAr}',
            'الدقة العلمية: ${discoveryConfidenceAr(event.scientificConfidence)}',
            if (view.locallyVisible) 'وصف المصدر يطابق المنطقة المختارة.',
          ].join('\n'),
          sourceAr: '${event.sourceName} — ${event.sourceUrl}',
          event: event,
        ),
      );
    }
    if (feed.prayer != null) {
      items.add(
        SectionItem(
          id: 'interest-sun-times',
          titleAr: 'حركة الشمس اليومية',
          bodyAr: feed.prayer!.timesAr.join(' • '),
          sourceAr: 'حساب محلي عبر adhan_dart',
        ),
      );
    }
    for (final topicId in _approvedTopicIds(identity)) {
      final topic = EducationContent.topicById(topicId);
      if (topic == null) continue;
      items.add(
        SectionItem(
          id: 'interest-$topicId',
          titleAr: topic.titleAr,
          bodyAr: topic.summaryAr,
          sourceAr: 'مادة تعليمية مراجعة',
        ),
      );
    }
    return DiscoverySectionData(
      section: DiscoverySection.astronomy,
      items: _dedupe(items),
      unavailableAr: items.isEmpty ? 'لا توجد أحداث موثّقة متاحة الآن.' : null,
    );
  }

  DiscoverySectionData _historical(NoorIdentity identity) {
    final topics = <EducationTopic>{
      ..._topicsFor(identity),
      ..._topicSet(const ['decans', 'sirius', 'calendar']),
    };
    final items = <SectionItem>[];
    for (final topic in topics) {
      for (final claim in topic.claims) {
        if (claim.kind != EducationClaimKind.historicalInterpretation) continue;
        items.add(
          SectionItem(
            id: 'history-${topic.id}-${claim.titleAr}',
            titleAr: '${topic.titleAr} — ${claim.titleAr}',
            bodyAr: claim.bodyAr,
            detailAr: claim.noteAr,
            sourceAr: '${claim.sourceName} — ${claim.sourceUrl}',
          ),
        );
      }
    }
    return DiscoverySectionData(
      section: DiscoverySection.historical,
      items: _dedupe(items),
      unavailableAr: items.isEmpty
          ? 'لا توجد مادة تاريخية موثّقة مطابقة.'
          : null,
    );
  }

  DiscoverySectionData _scientific(NoorIdentity identity, DiscoveryFeed feed) {
    final topics = <EducationTopic>{
      ..._topicsFor(identity),
      ..._topicSet(const ['daily-life', 'eclipses', 'meteors']),
    };
    final items = <SectionItem>[];
    for (final topic in topics) {
      for (final claim in topic.claims) {
        if (claim.kind != EducationClaimKind.verifiedScience) continue;
        items.add(
          SectionItem(
            id: 'science-${topic.id}-${claim.titleAr}',
            titleAr: '${topic.titleAr} — ${claim.titleAr}',
            bodyAr: claim.bodyAr,
            detailAr: claim.noteAr,
            sourceAr: '${claim.sourceName} — ${claim.sourceUrl}',
          ),
        );
      }
    }
    final view = feed.primary;
    if (view != null) {
      items.add(
        SectionItem(
          id: 'science-event-${view.event.id}',
          titleAr: 'لماذا يهمّ هذا الحدث علميًا؟',
          bodyAr: view.event.descriptionAr,
          detailAr:
              'الثقة: ${discoveryConfidenceAr(view.event.scientificConfidence)}',
          sourceAr: '${view.event.sourceName} — ${view.event.sourceUrl}',
          event: view.event,
        ),
      );
    }
    return DiscoverySectionData(
      section: DiscoverySection.scientific,
      items: _dedupe(items),
      unavailableAr: items.isEmpty ? 'لا توجد مادة علمية موثّقة مطابقة.' : null,
    );
  }

  Set<EducationTopic> _topicsFor(NoorIdentity identity) =>
      const DiscoveryPersonalizer().topicsFor(identity: identity).toSet();

  Set<EducationTopic> _topicSet(List<String> ids) =>
      ids.map(EducationContent.topicById).whereType<EducationTopic>().toSet();

  Set<String> _approvedTopicIds(NoorIdentity identity) {
    if (!identity.adaptive.enabled) return const <String>{};
    return identity.adaptive.signals
        .where((signal) => signal.kind == InteractionKind.confirmedTopic)
        .map((signal) => signal.subjectId)
        .toSet();
  }

  Set<String> _approvedFocus(NoorIdentity identity) {
    if (!identity.adaptive.enabled) return const <String>{};
    final interests = identity.knowledgeInterests;
    return identity.adaptive.signals
        .where(
          (signal) =>
              signal.kind == InteractionKind.confirmedTopic &&
              interests.any((interest) => signal.subjectId == interest.id),
        )
        .map(
          (signal) =>
              DiscoveryPersonalizer.islamicPrompts[interests.firstWhere(
                (interest) => signal.subjectId == interest.id,
              )],
        )
        .whereType<String>()
        .toSet();
  }

  Future<Ayah?> _lastAyah() async {
    final db = this.db;
    if (db == null) return null;
    final position = await AppPrefs.lastPosition();
    if (position == null) return null;
    return db.ayahBy(position.surah, position.ayah);
  }

  Future<Hadith?> _firstHadith() async {
    final db = this.db;
    if (db == null) return null;
    final books = await db.cachedBookKeys();
    if (books.isEmpty) return null;
    return db.hadithBy(books.first, 1);
  }

  List<SectionItem> _dedupe(List<SectionItem> items) {
    final seen = <String>{};
    return items.where((item) => seen.add(item.id)).toList(growable: false);
  }
}
