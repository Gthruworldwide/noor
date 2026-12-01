import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../astronomy/presentation/astronomy_hub_screen.dart';
import '../../astronomy/presentation/design/sky_numbers.dart';
import '../../core/constants.dart';
import '../../core/failures.dart';
import '../../discovery/presentation/daily_discovery_screen.dart';
import '../../discovery/presentation/sectioned_discovery_screen.dart';
import '../../identity/presentation/identity_card_screen.dart';
import '../../core/di.dart';
import 'about_screen.dart';
import 'sources_screen.dart';
import '../../core/prefs.dart';
import '../../widgets/common.dart';

import '../../core/index/presentation/global_index_screen.dart';
import '../../core/locale/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
import '../../storage/presentation/storage_management_screen.dart';
import '../../sync/presentation/account_sync_tile.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.isDark = false,
    this.onToggleTheme = _noopToggleTheme,
    this.locale = const Locale('ar'),
    this.onSetLocale = _noopSetLocale,
  });

  final bool isDark;
  final Future<void> Function() onToggleTheme;
  final Locale locale;
  final Future<void> Function(String code) onSetLocale;

  static Future<void> _noopToggleTheme() async {}
  static Future<void> _noopSetLocale(String _) async {}

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _endpoint = TextEditingController();
  final Map<String, TextEditingController> _offsets = {
    for (final key in kPrayerOrder) key: TextEditingController(text: '0'),
  };
  String _asrSchool = 'shafi';
  bool _hasEndpoint = false;
  bool _checkingAi = false;
  String? _workerCheckMessage;
  bool _workerCheckSucceeded = false;
  bool _wifiOnly = true;
  bool _astronomyArabicDigits = true;
  int _usedBytes = 0;
  int _downloadCount = 0;
  String _localeCode = 'ar';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _endpoint.dispose();
    for (final controller in _offsets.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final saved = await AppPrefs.aiEndpoint();
    final endpoint = (saved ?? AppConstants.aiEndpoint).trim();
    final wifi = await AppPrefs.wifiOnly();
    final school = await AppPrefs.asrSchool();
    final offsets = await AppPrefs.prayerOffsets();
    final arabicDigits = await AppPrefs.astronomyArabicDigits();
    final used = await downloadService.usedBytes();
    final items = await downloadService.database.downloads();
    final localeCode = await AppPrefs.appLocale();
    if (!mounted) return;
    setState(() {
      _endpoint.text = endpoint;
      _hasEndpoint = endpoint.isNotEmpty;
      _workerCheckMessage = null;
      _asrSchool = school;
      for (final key in kPrayerOrder) {
        _offsets[key]!.text = (offsets[key] ?? 0).toString();
      }
      _wifiOnly = wifi;
      _astronomyArabicDigits = arabicDigits;
      _usedBytes = used;
      _downloadCount = items.length;
      _localeCode = localeCode;
    });
  }

  Future<void> _saveEndpoint() async {
    final value = _endpoint.text.trim();
    await AppPrefs.setAiEndpoint(value);
    await _load();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value.isEmpty ? l10n.endpointCleared : l10n.endpointSaved,
        ),
      ),
    );
  }

  Future<void> _checkAiService() async {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    setState(() {
      _checkingAi = true;
      _workerCheckMessage = null;
    });
    try {
      await aiService.checkAvailability(endpoint: _endpoint.text);
      if (!mounted) return;
      setState(() {
        _workerCheckSucceeded = true;
        _workerCheckMessage = l10n.workerReady;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _workerCheckSucceeded = false;
        _workerCheckMessage = error is AppFailure
            ? error.message
            : 'تعذر فحص الخدمة حاليًا. حاول مرة أخرى.';
      });
    } finally {
      if (mounted) setState(() => _checkingAi = false);
    }
  }

  Future<void> _savePrayerSettings() async {
    final offsets = <String, int>{};
    for (final key in kPrayerOrder) {
      var value = int.tryParse(_offsets[key]!.text.trim()) ?? 0;
      if (value > 60) value = 60;
      if (value < -60) value = -60;
      offsets[key] = value;
    }
    await AppPrefs.setAsrSchool(_asrSchool);
    await AppPrefs.setPrayerOffsets(offsets);
    await prayerService.loadSettings();
    prayerSettingsRevision.value++;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.prayerSettingsSaved)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    final usesFirebase = AppConstants.useFirebaseAi;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.nightlight_outlined),
              title: Text(l10n.astronomyAndSky),
              subtitle: Text(l10n.astronomyHub),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AstronomyHubScreen(
                    repository: astronomyRepository,
                    scheduler: astronomyNotificationScheduler,
                  ),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(l10n.identityCardTitle),
              subtitle: Text(l10n.identityCardSubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => IdentityCardScreen(
                    repository: identityRepository,
                    birthSkyService: birthSkyService,
                  ),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(l10n.dailyDiscovery),
              subtitle: Text(l10n.dailyDiscoverySubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DailyDiscoveryScreen(
                    service: dailyDiscoveryService,
                    identityRepository: identityRepository,
                    scheduler: identityNotificationScheduler,
                  ),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_tree_outlined),
              title: Text(l10n.sectionedDiscovery),
              subtitle: Text(l10n.sectionedDiscoverySubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SectionedDiscoveryScreen(
                    discoveryService: dailyDiscoveryService,
                    identityRepository: identityRepository,
                    sectionService: discoverySectionService,
                  ),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outlined),
              title: Text(l10n.about),
              subtitle: Text(l10n.aboutSubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.library_books_outlined),
              title: Text(l10n.globalIndex),
              subtitle: Text(l10n.globalIndexSubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GlobalIndexScreen(),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(l10n.sources),
              subtitle: Text(l10n.sourcesSubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppSourcesScreen(),
                ),
              ),
            ),
          ),
          const Divider(height: 32),
          SectionTitle(l10n.askServiceTitle),
          const SizedBox(height: 8),
          TextField(
            controller: _endpoint,
            onChanged: (_) => setState(() => _workerCheckMessage = null),
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: l10n.workerLabel,
              hintText: l10n.workerHint,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _saveEndpoint,
            child: Text(_hasEndpoint ? l10n.updateAddress : l10n.saveAddress),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _checkingAi ? null : _checkAiService,
            icon: _checkingAi
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi_tethering_outlined),
            label: Text(_checkingAi ? l10n.workerChecking : l10n.testWorker),
          ),
          if (_workerCheckMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              _workerCheckMessage!,
              style: TextStyle(
                fontSize: 12,
                color: _workerCheckSucceeded
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(l10n.aiPrivacyNote, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                usesFirebase
                    ? l10n.aiProviderNoticeFirebase
                    : l10n.aiProviderNoticeWorker,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
          const Divider(height: 32),
          SectionTitle(l10n.prayerSettings),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey<String>(_asrSchool),
            initialValue: _asrSchool,
            itemHeight: 48,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.asrSchool),
            items: [
              DropdownMenuItem(value: 'shafi', child: Text(l10n.asrShafi)),
              DropdownMenuItem(value: 'hanafi', child: Text(l10n.asrHanafi)),
            ],
            onChanged: (value) => setState(() => _asrSchool = value ?? 'shafi'),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.minutesAdjustNote,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  ...kPrayerOrder.map(
                    (key) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: _offsets[key],
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.prayerOffset(kPrayerNamesAr[key]!),
                          suffixText: l10n.prayerOffsetSuffix,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FilledButton(
                    onPressed: _savePrayerSettings,
                    child: Text(l10n.savePrayerSettings),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 32),
          SwitchListTile(
            title: Text(l10n.darkMode),
            value: widget.isDark,
            onChanged: (_) => widget.onToggleTheme(),
          ),
          SwitchListTile(
            title: Text(l10n.language),
            subtitle: Text(l10n.languageSubtitle),
            value: _localeCode == 'en',
            onChanged: (value) async {
              final code = value ? 'en' : 'ar';
              await LocaleController.setLocale(code);
              await widget.onSetLocale(code);
              if (!mounted) return;
              setState(() => _localeCode = code);
            },
          ),
          SwitchListTile(
            title: Text(l10n.arabicDigits),
            subtitle: Text(l10n.arabicDigitsSubtitle),
            value: _astronomyArabicDigits,
            onChanged: (value) async {
              await SkyNumerals.setEnabled(value);
              if (!mounted) return;
              setState(() => _astronomyArabicDigits = value);
            },
          ),
          SwitchListTile(
            title: Text(l10n.wifiOnly),
            value: _wifiOnly,
            onChanged: (v) async {
              await downloadService.setWifiOnly(v);
              if (!mounted) return;
              setState(() => _wifiOnly = v);
            },
          ),
          const Divider(height: 32),
          SectionTitle(l10n.storageTitle),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.storage_outlined),
              title: Text(l10n.storageManagement),
              subtitle: Text(l10n.storageManagementSubtitle),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => StorageManagementScreen(
                    onDeleteConfirmed: (_) => unawaited(_load()),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.downloadedSurahs(_downloadCount)),
                  Text(l10n.usedSpace((_usedBytes / 1048576).round())),
                  const SizedBox(height: 8),
                  Text(l10n.downloadNote, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
          const Divider(height: 32),
          SectionTitle(l10n.backupTitle),
          const SizedBox(height: 8),
          // المرحلة الأولى: `LocalBackupService` نسخة محلية حقيقية بلا سحابة.
          AccountSyncTile(onSyncChanged: (_) {}),
          const SizedBox(height: 24),
          Center(
            child: Text(
              l10n.appVersion('1.0.0'),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
