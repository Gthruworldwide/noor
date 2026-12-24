import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../astronomy/presentation/astronomy_hub_screen.dart';
import '../../astronomy/presentation/design/sky_numbers.dart';
import '../../core/app_version.dart';
import '../../core/constants.dart';
import '../../core/di.dart';
import 'about_screen.dart';
import 'sources_screen.dart';
import '../../core/prefs.dart';
import '../../widgets/common.dart';
import '../../widgets/update_dialog.dart';

import '../../core/index/presentation/global_index_screen.dart';
import '../../core/locale/locale_controller.dart';
import '../../l10n/app_localizations.dart';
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
  final Map<String, TextEditingController> _offsets = {
    for (final key in kPrayerOrder) key: TextEditingController(text: '0'),
  };
  String _asrSchool = 'shafi';
  bool _wifiOnly = true;
  bool _astronomyArabicDigits = true;
  int _usedBytes = 0;
  int _downloadCount = 0;
  String _localeCode = 'ar';
  String _currentVersion = kFallbackAppVersion;
  int? _lastUpdateCheckAt;
  bool _checkingUpdate = false;
  final Map<String, bool> _dailyCategories = {
    for (final key in AppPrefs.dailyNotificationCategories) key: false,
  };
  late final TextEditingController _dailyTimeController;

  @override
  void initState() {
    super.initState();
    _dailyTimeController = TextEditingController(text: '07:00');
    _load();
  }

  @override
  void dispose() {
    for (final controller in _offsets.values) {
      controller.dispose();
    }
    _dailyTimeController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final wifi = await AppPrefs.wifiOnly();
    final school = await AppPrefs.asrSchool();
    final offsets = await AppPrefs.prayerOffsets();
    final arabicDigits = await AppPrefs.astronomyArabicDigits();
    final used = await downloadService.usedBytes();
    final items = await downloadService.database.downloads();
    final localeCode = await AppPrefs.appLocale();
    final version = await appUpdateService.currentVersion();
    final lastCheck = await AppPrefs.lastUpdateCheckAt();
    final dailyTime = await AppPrefs.dailyNotificationTime();
    final dailyEntries = <String, bool>{
      for (final key in AppPrefs.dailyNotificationCategories)
        key: await AppPrefs.dailyNotificationEnabled(key),
    };
    if (!mounted) return;
    setState(() {
      _asrSchool = school;
      for (final key in kPrayerOrder) {
        _offsets[key]!.text = (offsets[key] ?? 0).toString();
      }
      _wifiOnly = wifi;
      _astronomyArabicDigits = arabicDigits;
      _usedBytes = used;
      _downloadCount = items.length;
      _localeCode = localeCode;
      _currentVersion = version;
      _lastUpdateCheckAt = lastCheck;
      _dailyTimeController.text = dailyTime;
      _dailyCategories
        ..clear()
        ..addAll(dailyEntries);
    });
  }

  String _formatLastCheck(int? milliseconds) {
    if (milliseconds == null) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}/${two(date.month)}/${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    final l10n = AppLocalizations.of(context)!;
    try {
      final result = await appUpdateService.checkForUpdate(manual: true);
      final checkedAt = await AppPrefs.lastUpdateCheckAt();
      if (!mounted) return;
      setState(() {
        _checkingUpdate = false;
        _currentVersion = result.currentVersion;
        _lastUpdateCheckAt = checkedAt;
      });
      final update = result.update;
      if (update == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.appUpdatesUpToDate(result.currentVersion)),
          ),
        );
        return;
      }
      await showUpdateAvailableDialog(
        context,
        update: update,
        executor: appUpdaterExecutor,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingUpdate = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.appUpdatesCheckFailed)));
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
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.prayerSettingsSaved)));
  }

  Future<void> _saveDailyNotificationSettings() async {
    final normalized = AppPrefs.normalizeDailyNotificationTime(
      _dailyTimeController.text,
    );
    await AppPrefs.setDailyNotificationTime(normalized);
    for (final entry in _dailyCategories.entries) {
      await AppPrefs.setDailyNotificationEnabled(entry.key, entry.value);
    }
    final result = await dailyNotificationCoordinator.sync(force: true);
    if (!mounted) return;
    _dailyTimeController.text = normalized;
    final message = !result.supported
        ? (result.message ??
              'التنبيهات اليومية المحلية غير مدعومة على هذا النظام.')
        : result.enabledCategories.isEmpty
        ? 'تم حفظ الإعدادات وإلغاء الإشعار اليومي لعدم وجود فئات مفعّلة.'
        : result.scheduled
        ? 'تم حفظ الإعدادات وجدولة الإشعار اليومي الموحد.'
        : (result.message ??
              'تم حفظ الإعدادات لكن تعذّرت جدولة الإشعار اليومي.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.system_update_alt_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.appUpdatesTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(l10n.appUpdatesCurrentVersion(_currentVersion)),
                  const SizedBox(height: 4),
                  Text(
                    _lastUpdateCheckAt == null
                        ? l10n.appUpdatesNeverChecked
                        : l10n.appUpdatesLastCheck(
                            _formatLastCheck(_lastUpdateCheckAt),
                          ),
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.appUpdatesAutoNote,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: _checkingUpdate ? null : _checkForUpdates,
                    icon: _checkingUpdate
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _checkingUpdate
                          ? l10n.appUpdatesChecking
                          : l10n.appUpdatesCheckNow,
                    ),
                  ),
                ],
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
          const SectionTitle('الإشعار اليومي الموحد'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'إشعار واحد يوميًا عند الوقت المحلي المحدد، '
                    'ويضم فقط الفئات المفعّلة. لا يؤثر على إشعارات الأذان.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _dailyTimeController,
                    decoration: const InputDecoration(
                      labelText: 'وقت الإشعار المحلي (HH:mm)',
                      hintText: '07:00',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('ديني'),
                    value: _dailyCategories['religious'] ?? false,
                    onChanged: (v) =>
                        setState(() => _dailyCategories['religious'] = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('فلكي'),
                    value: _dailyCategories['astronomical'] ?? false,
                    onChanged: (v) =>
                        setState(() => _dailyCategories['astronomical'] = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تاريخي'),
                    value: _dailyCategories['historical'] ?? false,
                    onChanged: (v) =>
                        setState(() => _dailyCategories['historical'] = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('علمي'),
                    value: _dailyCategories['scientific'] ?? false,
                    onChanged: (v) =>
                        setState(() => _dailyCategories['scientific'] = v),
                  ),
                  FilledButton(
                    onPressed: _saveDailyNotificationSettings,
                    child: const Text('حفظ إعدادات الإشعار اليومي'),
                  ),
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
              l10n.appVersion(_currentVersion),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
