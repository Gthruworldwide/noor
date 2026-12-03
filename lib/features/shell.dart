import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

import 'athkar/athkar_screen.dart';
import 'audio/audio_screen.dart';
import 'hadith/hadith_screen.dart';
import 'prayer/prayer_screen.dart';
import 'quran/quran_screen.dart';
import 'search/search_view.dart';
import 'settings/settings_screen.dart';

import '../astronomy/presentation/astronomy_hub_screen.dart';
import '../core/di.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.onToggleTheme,
    required this.isDark,
    required this.locale,
    required this.onSetLocale,
  });

  final Future<void> Function() onToggleTheme;
  final bool isDark;
  final Locale locale;
  final Future<void> Function(String code) onSetLocale;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 4; // الصلاة tab by default (matches requested order).

  /// لا نبني كل التبويبات في أول إطار: تبويب المصحف وحده يفكّ JSON بحجم ~2MB.
  /// نبني التبويب عند أول زيارة ثم نُبقيه حيًّا للحفاظ على حالته.
  final Set<int> _visitedTabs = <int>{4};
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  static const _destinations = <({IconData icon, IconData selected, String label})>[
    (icon: Icons.menu_book_outlined, selected: Icons.menu_book, label: 'المصحف'),
    (icon: Icons.headphones_outlined, selected: Icons.headphones, label: 'الاستماع'),
    (icon: Icons.mosque_outlined, selected: Icons.mosque, label: 'الأذكار'),
    (icon: Icons.library_books_outlined, selected: Icons.library_books, label: 'الحديث'),
    (icon: Icons.access_time_outlined, selected: Icons.access_time_filled, label: 'الصلاة'),
    (icon: Icons.explore_outlined, selected: Icons.explore, label: 'الفلك'),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          isDark: widget.isDark,
          onToggleTheme: widget.onToggleTheme,
          locale: widget.locale,
          onSetLocale: widget.onSetLocale,
        ),
      ),
    );
  }

  Widget _buildBodyContent() {
    final content = _query.trim().isEmpty
        ? IndexedStack(
            index: _tab,
            children: [
              for (var i = 0; i < _destinations.length; i++)
                _visitedTabs.contains(i)
                    ? _buildTab(i)
                    : const SizedBox.shrink(),
            ],
          )
        : SearchView(query: _query.trim());
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: content,
      ),
    );
  }

  Widget _buildTab(int index) {
    switch (index) {
      case 0:
        return QuranScreen();
      case 1:
        return AudioScreen();
      case 2:
        return AthkarScreen();
      case 3:
        return HadithScreen();
      case 4:
        return const PrayerScreen();
      case 5:
        return AstronomyHubScreen(
          repository: astronomyRepository,
          scheduler: astronomyNotificationScheduler,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      _visitedTabs.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 800;
    final extendedRail = width >= 1150;

    final body = SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              textAlign: TextAlign.right,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث بكلمة، جزء آية، أو حديث…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          Expanded(child: _buildBodyContent()),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ImageIcon(
              const AssetImage(
                'assets/brand/icons/notification_icon_white_256.png',
              ),
              size: 24,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(_query.trim().isEmpty ? 'نور' : 'البحث'),
          ],
        ),
        actions: [
          IconButton(
            tooltip:
                AppLocalizations.of(context)?.changeTheme ?? 'تغيير المظهر',
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: widget.onToggleTheme,
          ),
          IconButton(
            tooltip: AppLocalizations.of(context)?.openSettings ?? 'الإعدادات',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: useRail
          ? Row(
              children: [
                // RTL: first child renders on the right.
                SafeArea(
                  child: NavigationRail(
                    selectedIndex: _tab,
                    onDestinationSelected: _selectTab,
                    extended: extendedRail,
                    labelType: extendedRail
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    destinations: [
                      for (final d in _destinations)
                        NavigationRailDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.selected),
                          label: Text(d.label, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                  ),
                ),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: useRail
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _selectTab,
              labelTextStyle: WidgetStateProperty.all(
                const TextStyle(fontSize: 11, overflow: TextOverflow.ellipsis),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selected),
                    label: d.label,
                  ),
              ],
            ),
    );
  }
}
