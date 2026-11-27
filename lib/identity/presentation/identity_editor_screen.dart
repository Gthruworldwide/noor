/// محرّر بطاقة الهوية. جميع الحقول اختيارية؛ بيانات الميلاد لا تُجمع هنا بل
/// من شاشة منفصلة يتفعّلها المستخدم صراحةً. لا تُسأل أسئلة عن التدين
/// أو الصحة أو الشخصية. الحفظ محلي بالكامل.
library;

import 'package:material_ui/material_ui.dart';

import '../models/adaptive_models.dart';
import '../models/identity_models.dart';
import '../repositories/identity_repository.dart';
import '../services/identity_classifier.dart';

class IdentityEditorScreen extends StatefulWidget {
  const IdentityEditorScreen({super.key, required this.repository});

  final IdentityRepository repository;

  @override
  State<IdentityEditorScreen> createState() => _IdentityEditorScreenState();
}

class _IdentityEditorScreenState extends State<IdentityEditorScreen> {
  NoorIdentity _identity = const NoorIdentity();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final saved = await widget.repository.load();
    if (!mounted) return;
    setState(() {
      _identity = saved;
      _loading = false;
    });
  }

  void _toggleKnowledge(KnowledgeInterest value, bool? checked) {
    final next = {..._identity.knowledgeInterests};
    if (checked == true) {
      next.add(value);
    } else {
      next.remove(value);
    }
    setState(() => _identity = _identity.copyWith(knowledgeInterests: next));
  }

  void _toggleAstronomy(AstronomyInterest value, bool? checked) {
    final next = {..._identity.astronomyInterests};
    if (checked == true) {
      next.add(value);
    } else {
      next.remove(value);
    }
    setState(() => _identity = _identity.copyWith(astronomyInterests: next));
  }

  void _toggleCategory(String id, bool? checked) {
    final next = {..._identity.preferredContentCategories};
    if (checked == true) {
      next.add(id);
    } else {
      next.remove(id);
    }
    setState(
      () => _identity = _identity.copyWith(preferredContentCategories: next),
    );
  }

  void _toggleFavorite(String id, bool? checked) {
    final next = {..._identity.favoriteSubjectIds};
    if (checked == true) {
      next.add(id);
    } else {
      next.remove(id);
    }
    setState(() => _identity = _identity.copyWith(favoriteSubjectIds: next));
  }

  NotificationSettings get _notification => _identity.notification;

  void _updateNotification(NotificationSettings next) {
    setState(() => _identity = _identity.copyWith(notification: next));
  }

  Future<void> _save() async {
    await widget.repository.save(_identity);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ الهوية على هذا الجهاز فقط')),
    );
    Navigator.of(context).pop(true);
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إعادة ضبط الهوية؟'),
        content: const Text(
          'سيُحذف ما اخترته من اهتمامات ومفضلة وسجل تكيّف وبيانات ميلاد، وتعود إشعارات الفلك والقرآن والحديث إلى قيمها الافتراضية.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.reset();
    if (!mounted) return;
    setState(() => _identity = const NoorIdentity());
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تمت إعادة الضبط')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تعديل هوية نور')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                const Text(
                  'اختر ما يهمك فقط. لا يسأل التطبيق عن ميلادك أو تدينك أو صحتك، '
                  'ولا يمنحك درجة أو ترتيبًا. كل حقل اختياري.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  key: const ValueKey('adaptive-toggle'),
                  title: const Text('تخصيص تكيّفي بموافقتي'),
                  subtitle: const Text(
                    'متوقف افتراضيًا؛ يسجّل فقط ما تضغط «اعتماد» عليه، ويمكن إيقافه ومسح سجله.',
                  ),
                  value: _identity.adaptive.enabled,
                  onChanged: (value) => setState(
                    () => _identity = _identity.copyWith(
                      adaptive: value
                          ? _identity.adaptive.copyWith(enabled: true)
                          : const AdaptiveSettings(),
                    ),
                  ),
                ),
                if (_identity.adaptive.enabled)
                  TextButton(
                    onPressed: () => setState(
                      () => _identity = _identity.copyWith(
                        adaptive: _identity.adaptive.cleared(),
                      ),
                    ),
                    child: const Text('مسح سجل التفاعل فقط'),
                  ),
                const Divider(),
                const Text(
                  'المعارف الإسلامية',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ...KnowledgeInterest.values.map(
                  (value) => CheckboxListTile(
                    key: ValueKey('k-${value.id}'),
                    value: _identity.knowledgeInterests.contains(value),
                    onChanged: (checked) => _toggleKnowledge(value, checked),
                    title: Text(value.labelAr),
                  ),
                ),
                const Divider(),
                const Text(
                  'الاهتمامات الفلكية',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ...AstronomyInterest.values.map(
                  (value) => CheckboxListTile(
                    key: ValueKey('a-${value.id}'),
                    value: _identity.astronomyInterests.contains(value),
                    onChanged: (checked) => _toggleAstronomy(value, checked),
                    title: Text(value.labelAr),
                  ),
                ),
                const Divider(),
                const Text(
                  'مستوى التعلّم (اختيارك، لا تقييم من التطبيق)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<LearningLevel>(
                  initialValue: _identity.learningLevel,
                  itemHeight: 48,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'المستوى',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final level in LearningLevel.values)
                      DropdownMenuItem(
                        value: level,
                        child: Text(learningLevelAr(level)),
                      ),
                  ],
                  onChanged: (value) => setState(
                    () => _identity = _identity.copyWith(learningLevel: value),
                  ),
                ),
                const Divider(),
                const Text(
                  'منطقة الرصد (اختيارية)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<ObservationRegion>(
                  initialValue: _identity.observationRegion,
                  itemHeight: 48,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'المنطقة',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final region in ObservationRegion.values)
                      DropdownMenuItem(
                        value: region,
                        child: Text(region.labelAr),
                      ),
                  ],
                  onChanged: (value) => setState(
                    () => _identity = _identity.copyWith(
                      observationRegion: value ?? ObservationRegion.unspecified,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'تُستخدم لمطابقة وصف المنطقة في مصدر الحدث فقط، '
                    'ولا تعني أن الرؤية مضمونة.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const Divider(),
                const Text(
                  'فئات المحتوى المفضّلة (اختيارك)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final id in const [
                  'religious',
                  'astronomy',
                  'historical',
                  'scientific',
                ])
                  CheckboxListTile(
                    key: ValueKey('c-$id'),
                    value: _identity.preferredContentCategories.contains(id),
                    onChanged: (checked) => _toggleCategory(id, checked),
                    title: Text(_categoryLabel(id)),
                  ),
                const Divider(),
                const Text(
                  'موضوعات مفضلة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ...IdentityClassifier.allowedSubjectIds.map(
                  (id) => CheckboxListTile(
                    key: ValueKey('f-$id'),
                    value: _identity.favoriteSubjectIds.contains(id),
                    onChanged: (checked) => _toggleFavorite(id, checked),
                    title: Text(IdentityClassifier.labelForSubject(id)),
                  ),
                ),
                const Divider(),
                const Text(
                  'الإشعارات — كل قناة مستقلة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SwitchListTile(
                  title: const Text('تنبيهات الصلاة'),
                  value: _notification.prayer,
                  onChanged: (v) =>
                      _updateNotification(_notification.copyWith(prayer: v)),
                ),
                SwitchListTile(
                  title: const Text('تذكير قراءة القرآن'),
                  value: _notification.quran,
                  onChanged: (v) =>
                      _updateNotification(_notification.copyWith(quran: v)),
                ),
                SwitchListTile(
                  title: const Text('تذكير الحديث والتعلم'),
                  value: _notification.hadith,
                  onChanged: (v) =>
                      _updateNotification(_notification.copyWith(hadith: v)),
                ),
                SwitchListTile(
                  title: const Text('أحداث الفلك'),
                  value: _notification.astronomy,
                  onChanged: (v) =>
                      _updateNotification(_notification.copyWith(astronomy: v)),
                ),
                SwitchListTile(
                  title: const Text('فرص الرصد من موقعي'),
                  value: _notification.observation,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(observation: v),
                  ),
                ),
                SwitchListTile(
                  title: const Text('تنبيه الاكتشاف الديني'),
                  value: _notification.religious,
                  onChanged: (v) =>
                      _updateNotification(_notification.copyWith(religious: v)),
                ),
                SwitchListTile(
                  title: const Text('تنبيه الاكتشاف التاريخي'),
                  value: _notification.historical,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(historical: v),
                  ),
                ),
                SwitchListTile(
                  title: const Text('تنبيه الاكتشاف العلمي'),
                  value: _notification.scientific,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(scientific: v),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('وقت الراحة (لا إشعارات داخله)'),
                  value: _notification.quietHoursEnabled,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(quietHoursEnabled: v),
                  ),
                ),
                _hourField(
                  label: 'بداية وقت الراحة',
                  value: _notification.quietStartHour,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(quietStartHour: v),
                  ),
                ),
                _hourField(
                  label: 'نهاية وقت الراحة',
                  value: _notification.quietEndHour,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(quietEndHour: v),
                  ),
                ),
                _hourField(
                  label: 'ساعة تذكير القرآن',
                  value: _notification.quranReminderHour,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(quranReminderHour: v),
                  ),
                ),
                _hourField(
                  label: 'ساعة تذكير الحديث',
                  value: _notification.hadithReminderHour,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(hadithReminderHour: v),
                  ),
                ),
                _hourField(
                  label: 'ساعة الاكتشاف الديني',
                  value: _notification.religiousReminderHour,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(religiousReminderHour: v),
                  ),
                ),
                _hourField(
                  label: 'ساعة الاكتشاف التاريخي',
                  value: _notification.historicalReminderHour,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(historicalReminderHour: v),
                  ),
                ),
                _hourField(
                  label: 'ساعة الاكتشاف العلمي',
                  value: _notification.scientificReminderHour,
                  onChanged: (v) => _updateNotification(
                    _notification.copyWith(scientificReminderHour: v),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _save,
                  child: const Text('حفظ الهوية'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _confirmReset,
                  child: const Text('إعادة ضبط الهوية'),
                ),
              ],
            ),
    );
  }

  String _categoryLabel(String id) => switch (id) {
    'religious' => 'الاكتشاف الديني',
    'astronomy' => 'الاكتشاف الفلكي',
    'historical' => 'الاكتشاف التاريخي',
    'scientific' => 'الاكتشاف العلمي',
    _ => id,
  };

  Widget _hourField({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: DropdownButtonFormField<int>(
        initialValue: value,
        itemHeight: 48,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: [
          for (var hour = 0; hour < 24; hour++)
            DropdownMenuItem(value: hour, child: Text('$hour:00')),
        ],
        onChanged: (next) => onChanged(next ?? value),
      ),
    );
  }
}
