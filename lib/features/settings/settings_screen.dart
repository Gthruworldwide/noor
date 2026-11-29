import 'package:material_ui/material_ui.dart';

import '../../astronomy/presentation/astronomy_hub_screen.dart';
import '../../astronomy/presentation/design/sky_numbers.dart';
import '../../core/constants.dart';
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value.isEmpty ? 'تم حذف العنوان' : 'تم حفظ عنوان الخدمة'),
      ),
    );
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
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم حفظ إعدادات المواقيت')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.nightlight_outlined),
              title: const Text('الفلك وأسرار السماء'),
              subtitle: const Text(
                'سماء اليوم، سماء الميلاد، تعليم، وإشعارات — معلومات تعليمية لا تنبؤ',
              ),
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
              title: const Text('بطاقة هوية نور'),
              subtitle: const Text(
                'مسارات ومستوى تعلّم تختارها أنت — بلا درجة أو استنتاج شخصي',
              ),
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
              title: const Text('اكتشاف اليوم'),
              subtitle: const Text(
                'مواقيت، اهتماماتك، أحداث فلكية موثّقة، ومادة تعليمية',
              ),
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
              title: const Text('اكتشاف اليوم — الأقسام الأربعة'),
              subtitle: const Text(
                'ديني، فلكي، تاريخي، علمي — تنقّل وفلاتر وإشعارات مستقلة',
              ),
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
              title: const Text('عن التطبيق'),
              subtitle: const Text('شعار نور، الهوية، والتراخيص'),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.library_books_outlined),
              title: const Text('الفهرس الشامل'),
              subtitle: const Text('بحث وتصفح كل المحتوى والتنقل noor://'),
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
              title: const Text('المصادر والتراخيص'),
              subtitle: const Text('الخطوط وإسناد الميزات'),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppSourcesScreen(),
                ),
              ),
            ),
          ),
          const Divider(height: 32),
          const SectionTitle('خدمة السؤال (اختيارية)'),
          const SizedBox(height: 8),
          TextField(
            controller: _endpoint,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'https://YOUR-WORKER.workers.dev/ask',
              hintText: 'رابط Cloudflare Worker',
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _saveEndpoint,
            child: Text(_hasEndpoint ? 'تحديث العنوان' : 'حفظ العنوان'),
          ),
          const SizedBox(height: 6),
          const Text(
            'لا تكتب مفتاح API هنا. المفتاح واسم الطراز محفوظان على الخادم الوسيط. '
            'يمكنك أيضًا ضبط العنوان عند البناء بـ --dart-define=NOOR_AI_ENDPOINT.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                AppConstants.aiPrivacyNotice,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
          const Divider(height: 32),
          const SectionTitle('ضبط المواقيت'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey<String>(_asrSchool),
            initialValue: _asrSchool,
            itemHeight: 48,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'مذهب العصر'),
            items: const [
              DropdownMenuItem(
                value: 'shafi',
                child: Text('الشافعي — العصر الأسبق'),
              ),
              DropdownMenuItem(
                value: 'hanafi',
                child: Text('الحنفي — العصر الآخر'),
              ),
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
                  const Text(
                    'تعديل الدقائق (من -60 إلى +60). اتركها صفرًا للقيمة الافتراضية.',
                    style: TextStyle(fontSize: 12),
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
                          labelText: 'تعديل ${kPrayerNamesAr[key]} بالدقائق',
                          suffixText: 'دقيقة',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FilledButton(
                    onPressed: _savePrayerSettings,
                    child: const Text('حفظ إعدادات المواقيت'),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 32),
          SwitchListTile(
            title: const Text('الوضع الليلي'),
            value: widget.isDark,
            onChanged: (_) => widget.onToggleTheme(),
          ),
          SwitchListTile(
            title: const Text('اللغة'),
            subtitle: const Text(
              'العربية / English — RTL للعربية، LTR للإنجليزية',
            ),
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
            title: const Text('الأرقام الهندية العربية في الفلك'),
            subtitle: const Text('الافتراض ٠١٢٣ — يمكن عرض 1234 فورًا'),
            value: _astronomyArabicDigits,
            onChanged: (value) async {
              await SkyNumerals.setEnabled(value);
              if (!mounted) return;
              setState(() => _astronomyArabicDigits = value);
            },
          ),
          SwitchListTile(
            title: const Text('التحميل على الواي فاي فقط'),
            value: _wifiOnly,
            onChanged: (v) async {
              await downloadService.setWifiOnly(v);
              if (!mounted) return;
              setState(() => _wifiOnly = v);
            },
          ),
          const Divider(height: 32),
          const SectionTitle('التخزين والتحميلات'),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.storage_outlined),
              title: const Text('إدارة تخزين التلاوات'),
              subtitle: const Text(
                'مساحة القارئ، ملفات .mp3 الموحّدة، حذف السور',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      StorageManagementScreen(onDeleteConfirmed: (_) {}),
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
                  Text('ملفات صوتية: $_downloadCount سورة'),
                  Text(
                    'الحجم المستخدم: ${(_usedBytes / 1048576).round()} ميجابايت',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'على iPhone: ثبّت التطبيق من زر المشاركة ← إضافة إلى الشاشة الرئيسية، '
                    'وأبقِ التطبيق مفتوحًا أثناء التحميل. على Android يعمل التحميل في الخلفية.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 32),
          const SectionTitle('النسخة الاحتياطية المحلية'),
          const SizedBox(height: 8),
          // المرحلة الأولى: `LocalBackupService` نسخة محلية حقيقية بلا سحابة.
          AccountSyncTile(onSyncChanged: (_) {}),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'نور 1.0.0 — بياناتك كلها على جهازك',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
