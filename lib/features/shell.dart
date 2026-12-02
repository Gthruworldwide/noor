import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

import 'ask/ask_screen.dart';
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
  int _tab = 0;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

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

  @override
  Widget build(BuildContext context) {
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
          IconButton(
            tooltip: 'الفلك وأسرار السماء',
            icon: const Icon(Icons.explore_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AstronomyHubScreen(
                  repository: astronomyRepository,
                  scheduler: astronomyNotificationScheduler,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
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
            Expanded(
              child: _query.trim().isEmpty
                  ? IndexedStack(
                      index: _tab,
                      children: const [
                        PrayerScreen(),
                        QuranScreen(),
                        AudioScreen(),
                        HadithScreen(),
                        AthkarScreen(),
                        AskScreen(),
                      ],
                    )
                  : SearchView(query: _query.trim()),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.access_time_outlined),
            label: AppLocalizations.of(context)?.prayerTimes ?? 'المواقيت',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            label: AppLocalizations.of(context)?.quran ?? 'المصحف',
          ),
          NavigationDestination(
            icon: Icon(Icons.headphones_outlined),
            label: AppLocalizations.of(context)?.audio ?? 'الاستماع',
          ),
          NavigationDestination(
            icon: Icon(Icons.library_books_outlined),
            label: AppLocalizations.of(context)?.hadith ?? 'الأحاديث',
          ),
          NavigationDestination(
            icon: Icon(Icons.mosque_outlined),
            label: AppLocalizations.of(context)?.athkar ?? 'الأذكار',
          ),
          NavigationDestination(
            icon: Icon(Icons.question_answer_outlined),
            label: AppLocalizations.of(context)?.ask ?? 'اسأل',
          ),
        ],
      ),
    );
  }
}
