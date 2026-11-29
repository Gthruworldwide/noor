/// اكتشاف اليوم بأقسامه الأربعة المستقلة. لكل قسم تنقّل وفلاتر وإشعار
/// منفصل. البيانات كلها محلية، ولا تظهر هنا أي درجة أو تقييم شخصي.
library;

import 'package:material_ui/material_ui.dart';

import '../../identity/models/identity_models.dart';
import '../../identity/repositories/identity_repository.dart';
import '../../identity/services/adaptive_service.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
import '../models/discovery_sections.dart';
import '../services/daily_discovery_engine.dart';
import '../services/daily_discovery_service.dart';
import '../services/discovery_section_service.dart';

class SectionedDiscoveryScreen extends StatefulWidget {
  const SectionedDiscoveryScreen({
    super.key,
    required this.discoveryService,
    required this.identityRepository,
    required this.sectionService,
  });

  final DailyDiscoveryService discoveryService;
  final IdentityRepository identityRepository;
  final DiscoverySectionService sectionService;

  @override
  State<SectionedDiscoveryScreen> createState() =>
      _SectionedDiscoveryScreenState();
}

class _SectionedDiscoveryScreenState extends State<SectionedDiscoveryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: DiscoverySection.values.length,
    vsync: this,
  );
  late Future<_DiscoveryBundle> _bundle;
  final Map<DiscoverySection, DiscoveryFilter> _filters = {
    for (final section in DiscoverySection.values) section: DiscoveryFilter.all,
  };

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _reload() {
    _bundle = _load();
  }

  Future<_DiscoveryBundle> _load() async {
    final identity = await widget.identityRepository.load();
    final feed = await widget.discoveryService.forIdentity(identity: identity);
    final sections = await widget.sectionService.build(
      identity: identity,
      feed: feed,
    );
    return _DiscoveryBundle(identity, feed, sections);
  }

  Future<void> _setFilter(
    DiscoverySection section,
    DiscoveryFilter filter,
  ) async {
    setState(() => _filters[section] = filter);
  }

  Future<void> _toggleNotification(
    _DiscoveryBundle bundle,
    DiscoverySection section,
    bool value,
  ) async {
    final settings = bundle.identity.notification;
    final next = switch (section) {
      DiscoverySection.religious => settings.copyWith(religious: value),
      DiscoverySection.astronomy => settings.copyWith(astronomy: value),
      DiscoverySection.historical => settings.copyWith(historical: value),
      DiscoverySection.scientific => settings.copyWith(scientific: value),
    };
    await widget.identityRepository.save(
      bundle.identity.copyWith(notification: next),
    );
    if (!mounted) return;
    setState(_reload);
  }

  Future<void> _confirm(_DiscoveryBundle bundle, SectionItem item) async {
    final service = AdaptiveService(widget.identityRepository);
    if (item.hasEvent) {
      await service.confirmEvent(
        eventId: item.event!.id,
        labelAr: item.titleAr,
        sourceScreen: 'sectioned-discovery',
      );
    } else {
      await service.confirmTopic(
        subjectId: item.id,
        labelAr: item.titleAr,
        sourceScreen: 'sectioned-discovery',
      );
    }
    if (!mounted) return;
    setState(_reload);
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.confirmedTopic)));
  }

  bool _notificationEnabled(NoorIdentity identity, DiscoverySection section) =>
      switch (section) {
        DiscoverySection.religious => identity.notification.religious,
        DiscoverySection.astronomy => identity.notification.astronomy,
        DiscoverySection.historical => identity.notification.historical,
        DiscoverySection.scientific => identity.notification.scientific,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.sectionedTitle),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: l10n.sectionReligious),
            Tab(text: l10n.sectionAstronomy),
            Tab(text: l10n.sectionHistorical),
            Tab(text: l10n.sectionScientific),
          ],
        ),
      ),
      body: FutureBuilder<_DiscoveryBundle>(
        future: _bundle,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final bundle = snapshot.data;
          if (bundle == null) {
            return Center(child: Text(l10n.loadFailed));
          }
          return TabBarView(
            controller: _tabs,
            children: [
              for (final section in DiscoverySection.values)
                _sectionView(context, bundle, section),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionView(
    BuildContext context,
    _DiscoveryBundle bundle,
    DiscoverySection section,
  ) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    final data = bundle.sections.firstWhere(
      (item) => item.section == section,
      orElse: () => DiscoverySectionData(
        section: section,
        items: const [],
        unavailableAr: l10n.sectionUnavailable,
      ),
    );
    final shown = data.filtered(_filters[section] ?? DiscoveryFilter.all);
    return ListView(
      key: ValueKey(section.id),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
      children: [
        Card(
          child: SwitchListTile(
            key: ValueKey('notify-${section.id}'),
            title: Text(l10n.notifySection(section.labelAr)),
            subtitle: Text(l10n.notifySectionSub),
            value: _notificationEnabled(bundle.identity, section),
            onChanged: (value) => _toggleNotification(bundle, section, value),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final filter in DiscoveryFilter.values)
              FilterChip(
                key: ValueKey('${section.id}-${filter.name}'),
                label: Text(discoveryFilterAr(filter)),
                selected: _filters[section] == filter,
                onSelected: (_) => _setFilter(section, filter),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(l10n.exceptionalNote, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        if (bundle.feed.prayer != null &&
            (section == DiscoverySection.religious ||
                section == DiscoverySection.astronomy))
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.todayTimes,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(bundle.feed.prayer!.locationLabelAr),
                  for (final time in bundle.feed.prayer!.timesAr)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(time),
                    ),
                ],
              ),
            ),
          ),
        if (shown.unavailableAr != null) ...[
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(shown.unavailableAr!),
            ),
          ),
        ],
        for (final item in shown.items)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.titleAr,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(item.bodyAr),
                  if (item.detailAr != null) ...[
                    const SizedBox(height: 6),
                    Text(item.detailAr!, style: const TextStyle(fontSize: 12)),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    l10n.source(item.sourceAr),
                    style: const TextStyle(fontSize: 11),
                  ),
                  if (bundle.identity.adaptive.enabled)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        key: ValueKey('confirm-${item.id}'),
                        onPressed: () => _confirm(bundle, item),
                        child: Text(l10n.confirmTopic),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DiscoveryBundle {
  const _DiscoveryBundle(this.identity, this.feed, this.sections);

  final NoorIdentity identity;
  final DiscoveryFeed feed;
  final List<DiscoverySectionData> sections;
}
