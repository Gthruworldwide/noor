/// بطاقة هوية نور للعرض فقط. لا تعرض أي درجة أو ترتيب أو استنتاج ديني.
library;

import 'package:material_ui/material_ui.dart';

import '../models/birth_profile.dart';
import '../models/identity_models.dart';
import '../repositories/identity_repository.dart';
import '../services/birth_sky_service.dart';
import '../services/identity_classifier.dart';
import '../services/reading_progress.dart';
import 'birth_sky_profile_screen.dart';
import 'identity_editor_screen.dart';

class IdentityCardScreen extends StatefulWidget {
  const IdentityCardScreen({
    super.key,
    required this.repository,
    this.progressService = const ReadingProgressService(),
    this.birthSkyService,
  });

  final IdentityRepository repository;
  final ReadingProgressService progressService;
  final BirthSkyService? birthSkyService;

  @override
  State<IdentityCardScreen> createState() => _IdentityCardScreenState();
}

class _IdentityCardScreenState extends State<IdentityCardScreen> {
  late Future<(NoorIdentity, ReadingProgress?)> _data;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _data = _combine(widget.repository.load(), widget.progressService.load());
  }

  Future<void> _openEditor() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => IdentityEditorScreen(repository: widget.repository),
      ),
    );
    if (changed == true && mounted) {
      setState(_reload);
    }
  }

  Future<void> _openBirthSky() async {
    final service = widget.birthSkyService;
    if (service == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BirthSkyProfileScreen(
          repository: widget.repository,
          service: service,
        ),
      ),
    );
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بطاقة هوية نور')),
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data;
          if (data == null) {
            return const Center(
              child: Text('تعذّر تحميل الهوية على هذا الجهاز.'),
            );
          }
          final identity = data.$1;
          final progress = data.$2;
          final groups = const IdentityClassifier().selectedPaths(identity);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'هويتك ما اخترته أنت فقط',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'لا درجة، ولا ترتيب، ولا استنتاج عن التدين أو الصحة أو الشخصية. '
                        'كل الحقول اختيارية ومحفوظة على جهازك.',
                        style: TextStyle(fontSize: 13),
                      ),
                      if (identity.isEmpty) ...[
                        const SizedBox(height: 12),
                        const Text('لم تختر أي مسار بعد.'),
                      ],
                    ],
                  ),
                ),
              ),
              _group('المعارف الإسلامية', groups['معارف إسلامية'] ?? const []),
              _group(
                'الاهتمامات الفلكية',
                groups['اهتمامات فلكية'] ?? const [],
              ),
              _group('الموضوعات المفضلة', groups['موضوعات مفضلة'] ?? const []),
              Card(
                child: ListTile(
                  title: const Text('مستوى التعلّم'),
                  subtitle: Text(
                    identity.learningLevel == null
                        ? 'لم تختر مستوى بعد'
                        : learningLevelAr(identity.learningLevel!),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  title: const Text('قراءة المصحف'),
                  subtitle: Text(
                    progress?.labelAr ?? 'لم يُحفظ بعد موضع قراءة.',
                  ),
                ),
              ),
              if (progress != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: LinearProgressIndicator(
                    value: progress.surahFraction.clamp(0.0, 1.0),
                    minHeight: 8,
                  ),
                ),
              if (progress != null)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'التقدير مبني على رقم السورة من 114 فقط، لا على عدد الآيات.',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              Card(
                child: ListTile(
                  title: const Text('منطقة الرصد المختارة'),
                  subtitle: Text(identity.observationRegion.labelAr),
                ),
              ),
              Card(
                child: ListTile(
                  title: const Text('التخصيص التكيّفي'),
                  subtitle: Text(
                    identity.adaptive.enabled
                        ? 'مفعّل — ${identity.adaptive.signals.length} إشارة اعتمادها المستخدم'
                        : 'متوقف؛ لا تُسجَّل تفاعلات',
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  title: const Text('بيانات الميلاد'),
                  subtitle: Text(
                    identity.birthProfile == null
                        ? 'غير مُفعّلة ولا مُجمَعة'
                        : 'محفوظة محليًا فقط — '
                              '${birthTimeCertaintyAr(identity.birthProfile!.certainty)}',
                  ),
                  trailing: const Icon(Icons.arrow_back_ios_new),
                  onTap: widget.birthSkyService == null ? null : _openBirthSky,
                ),
              ),
              _group(
                'فئات المحتوى المفضّلة',
                identity.preferredContentCategories.toList()..sort(),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'الإشعارات',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text('الصلاة: ${_flag(identity.notification.prayer)}'),
                      Text('القرآن: ${_flag(identity.notification.quran)}'),
                      Text('الحديث: ${_flag(identity.notification.hadith)}'),
                      Text('الفلك: ${_flag(identity.notification.astronomy)}'),
                      Text(
                        'فرص الرصد: ${_flag(identity.notification.observation)}',
                      ),
                      Text(
                        'الاكتشاف الديني: ${_flag(identity.notification.religious)}',
                      ),
                      Text(
                        'الاكتشاف التاريخي: ${_flag(identity.notification.historical)}',
                      ),
                      Text(
                        'الاكتشاف العلمي: ${_flag(identity.notification.scientific)}',
                      ),
                      Text(
                        'وقت الراحة: ${_flag(identity.notification.quietHoursEnabled)}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _openEditor,
                child: const Text('تعديل الهوية والإشعارات'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _group(String title, List<String> values) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (values.isEmpty) const Text('لا شيء مختار'),
            for (final value in values)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(value)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _flag(bool value) => value ? 'مفعّل' : 'مغلق';
}

Future<(A, B)> _combine<A, B>(Future<A> first, Future<B> second) =>
    Future.wait<dynamic>([first, second])
        .then((values) => (values[0] as A, values[1] as B));
