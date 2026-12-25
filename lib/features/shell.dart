import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/di.dart';
import '../l10n/app_localizations.dart';
import 'audio/audio_screen.dart';
import '../widgets/persistent_mini_player.dart';
import 'hadith/hadith_athkar_hub_screen.dart';
import 'home/home_dashboard_screen.dart';
import 'prayer/prayer_astronomy_hub_screen.dart';
import 'quran/quran_screen.dart';
import 'search/search_screen.dart';
import 'settings/settings_screen.dart';
import 'settings/sources_screen.dart';
import 'shell/keyboard_shortcuts_dialog.dart';

import '../core/navigation/noor_link_bus.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.onToggleTheme,
    required this.isDark,
    required this.locale,
    required this.onSetLocale,
    this.tabsForTesting,
  });

  final Future<void> Function() onToggleTheme;
  final bool isDark;
  final Locale locale;
  final Future<void> Function(String code) onSetLocale;

  /// تبويبات بديلة في اختبارات التنقل فقط؛ لا تُستخدم في التطبيق.
  final List<Widget>? tabsForTesting;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  bool _isSearchOpen = false;
  bool _isShortcutsHelpOpen = false;

  /// لا نبني كل التبويبات في أول إطار: تبويب المصحف وحده يفكّ JSON بحجم ~2MB.
  /// نبني التبويب عند أول زيارة ثم نُبقيه حيًّا للحفاظ على حالته.
  final Set<int> _visitedTabs = <int>{0};
  late final NoorLinkBus _bus;

  static List<({IconData icon, IconData selected, String label})>
  _destinationsFor(AppLocalizations l10n) => [
    (icon: Icons.home_outlined, selected: Icons.home, label: l10n.appName),
    (
      icon: Icons.menu_book_outlined,
      selected: Icons.menu_book,
      label: l10n.quran,
    ),
    (
      icon: Icons.library_books_outlined,
      selected: Icons.library_books,
      label: l10n.hadith,
    ),
    (
      icon: Icons.headphones_outlined,
      selected: Icons.headphones,
      label: l10n.audio,
    ),
    (
      icon: Icons.explore_outlined,
      selected: Icons.explore,
      label: l10n.astronomy,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _bus = NoorLinkBus.instance;
    _bus.addListener(_onLinkIntent);
  }

  @override
  void dispose() {
    _bus.removeListener(_onLinkIntent);
    super.dispose();
  }

  /// ينتقل إلى التبويب المستهدف؛ التبويب نفسه يستهلك النية بعد بنائه.
  void _onLinkIntent() {
    final intent = _bus.pending;
    if (intent == null || !mounted) return;
    final index = intent.targetTab.index;
    if (index == _tab && _visitedTabs.contains(index)) return;
    setState(() {
      _tab = index;
      _visitedTabs.add(index);
    });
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

  void _openSources() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AppSourcesScreen()));
  }

  Widget _buildTab(int index) {
    final overrides = widget.tabsForTesting;
    if (overrides != null) return overrides[index];
    switch (index) {
      case 0:
        return const HomeDashboardScreen();
      case 1:
        return const QuranScreen();
      case 2:
        return const HadithAthkarHubScreen();
      case 3:
        return const AudioScreen();
      case 4:
        return const PrayerAstronomyHubScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  void _selectTab(int index) {
    if (index < 0 || index >= destinations.length) return;
    setState(() {
      _tab = index;
      _visitedTabs.add(index);
    });
  }

  bool _isTypingInTextField() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    final widget = focusContext.widget;
    if (widget is EditableText) return true;
    return focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  Future<void> _openUnifiedSearch() async {
    if (_isSearchOpen) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    _isSearchOpen = true;
    try {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const SearchScreen()));
    } finally {
      _isSearchOpen = false;
    }
  }

  Future<void> _openShortcutsHelpDialog() async {
    if (_isShortcutsHelpOpen) return;
    _isShortcutsHelpOpen = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => const KeyboardShortcutsDialog(),
      );
    } finally {
      _isShortcutsHelpOpen = false;
    }
  }

  void _togglePlayPauseFromKeyboard() {
    if (_isTypingInTextField()) return;
    if (audioHandler.isPlaying) {
      audioHandler.pause();
    } else {
      audioHandler.play();
    }
  }

  void _nextTrackFromKeyboard() {
    if (_isTypingInTextField()) return;
    audioHandler.skipToNext();
  }

  void _previousTrackFromKeyboard() {
    if (_isTypingInTextField()) return;
    audioHandler.skipToPrevious();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final destinations = _destinationsFor(l10n);
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 800;
    final extendedRail = width >= 1150;

    final body = IndexedStack(
      index: _tab,
      children: [
        for (var i = 0; i < destinations.length; i++)
          _visitedTabs.contains(i) ? _buildTab(i) : const SizedBox.shrink(),
      ],
    );

    // في تبويب الصوتيات للمشغّل عناصره الخاصة، فلا نكرّر الشريط المصغّر فوقها.
    final isAudioTab = _tab == AppTab.audio.index;
    final miniPlayer = isAudioTab
        ? const SizedBox.shrink()
        : PersistentMiniPlayer(
            onOpenAudioTab: () => NoorLinkBus.instance.openAudio(),
          );

    final shellScaffold = Scaffold(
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
            const Text('نور'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'المصادر والتراخيص',
            icon: const Icon(Icons.info_outline),
            onPressed: _openSources,
          ),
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
                      for (final d in destinations)
                        NavigationRailDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.selected),
                          label: Text(d.label, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: body,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : SafeArea(child: body),
      bottomNavigationBar: useRail
          ? SafeArea(top: false, child: miniPlayer)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                miniPlayer,
                NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  labelTextStyle: WidgetStateProperty.all(
                    const TextStyle(
                      fontSize: 10,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  destinations: [
                    for (final d in destinations)
                      NavigationDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selected),
                        label: d.label,
                      ),
                  ],
                ),
              ],
            ),
    );

    final isDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux);
    if (!isDesktop) return shellScaffold;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        // فتح البحث الموحّد
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openUnifiedSearch,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _openUnifiedSearch,

        // التبويبات الخمسة
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            _selectTab(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            _selectTab(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            _selectTab(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            _selectTab(3),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
            _selectTab(4),
        const SingleActivator(LogicalKeyboardKey.numpad1, control: true): () =>
            _selectTab(0),
        const SingleActivator(LogicalKeyboardKey.numpad2, control: true): () =>
            _selectTab(1),
        const SingleActivator(LogicalKeyboardKey.numpad3, control: true): () =>
            _selectTab(2),
        const SingleActivator(LogicalKeyboardKey.numpad4, control: true): () =>
            _selectTab(3),
        const SingleActivator(LogicalKeyboardKey.numpad5, control: true): () =>
            _selectTab(4),

        // المشغل
        const SingleActivator(LogicalKeyboardKey.space):
            _togglePlayPauseFromKeyboard,
        const SingleActivator(LogicalKeyboardKey.mediaPlayPause): () {
          if (audioHandler.isPlaying) {
            audioHandler.pause();
          } else {
            audioHandler.play();
          }
        },
        const SingleActivator(LogicalKeyboardKey.mediaTrackNext):
            audioHandler.skipToNext,
        const SingleActivator(LogicalKeyboardKey.mediaTrackPrevious):
            audioHandler.skipToPrevious,
        const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true):
            _nextTrackFromKeyboard,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
            _previousTrackFromKeyboard,

        // دليل الاختصارات
        const SingleActivator(LogicalKeyboardKey.f1): _openShortcutsHelpDialog,
        const SingleActivator(LogicalKeyboardKey.slash, control: true):
            _openShortcutsHelpDialog,
      },
      child: Focus(autofocus: true, child: shellScaffold),
    );
  }
}
