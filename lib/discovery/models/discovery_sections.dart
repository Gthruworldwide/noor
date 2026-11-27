/// الأقسام الأربعة المستقلة لاكتشاف اليوم. لكل قسم معرّف ثابت، وفلاتر،
/// وقناة إشعار مستقلة. لا يخفي قسم منها الأحداث الاستثنائية العالمية.
library;

import 'discovery_models.dart';

enum DiscoverySection {
  religious('religious', 'الاكتشاف الديني', 'religious'),
  astronomy('astronomy', 'الاكتشاف الفلكي', 'astronomy'),
  historical('historical', 'الاكتشاف التاريخي', 'historical'),
  scientific('scientific', 'الاكتشاف العلمي', 'scientific');

  const DiscoverySection(this.id, this.labelAr, this.notificationChannel);

  final String id;
  final String labelAr;
  final String notificationChannel;

  static DiscoverySection? fromId(String id) => switch (id) {
    'religious' => DiscoverySection.religious,
    'astronomy' => DiscoverySection.astronomy,
    'historical' => DiscoverySection.historical,
    'scientific' => DiscoverySection.scientific,
    _ => null,
  };
}

/// الفلاتر اختيارية، وتطبَّق داخل القسم فقط. «الكل» لا يعني إخفاء الأحداث
/// الاستثنائية من التغذية العامة.
enum DiscoveryFilter { all, selected, local, verified }

String discoveryFilterAr(DiscoveryFilter filter) => switch (filter) {
  DiscoveryFilter.all => 'الكل',
  DiscoveryFilter.selected => 'حسب اهتماماتي',
  DiscoveryFilter.local => 'وصف رصد محلي',
  DiscoveryFilter.verified => 'مصادر موثّقة',
};

class SectionItem {
  const SectionItem({
    required this.id,
    required this.titleAr,
    required this.bodyAr,
    required this.sourceAr,
    this.detailAr,
    this.event,
  });

  final String id;
  final String titleAr;
  final String bodyAr;
  final String sourceAr;
  final String? detailAr;
  final DiscoveryEvent? event;

  bool get hasEvent => event != null;
}

class DiscoverySectionData {
  const DiscoverySectionData({
    required this.section,
    required this.items,
    required this.unavailableAr,
  });

  final DiscoverySection section;
  final List<SectionItem> items;
  final String? unavailableAr;

  DiscoverySectionData filtered(DiscoveryFilter filter) {
    if (filter == DiscoveryFilter.all) return this;
    final filteredItems = items
        .where(
          (item) =>
              item.event?.category == DiscoveryEventCategory.exceptional ||
              switch (filter) {
                DiscoveryFilter.selected => item.id.startsWith('interest-'),
                DiscoveryFilter.local =>
                  item.event != null &&
                      _localText(item.event!.visibilityRegionAr),
                DiscoveryFilter.verified => item.hasEvent,
                DiscoveryFilter.all => true,
              },
        )
        .toList(growable: false);
    return DiscoverySectionData(
      section: section,
      items: filteredItems,
      unavailableAr: filteredItems.isEmpty ? unavailableAr : null,
    );
  }

  static bool _localText(String text) => text.trim().isNotEmpty;
}
