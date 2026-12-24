import 'package:material_ui/material_ui.dart';

import '../../core/navigation/noor_link_bus.dart';
import '../../core/prefs.dart';
import 'athkar_data.dart';
import 'athkar_reader_page.dart';

class AthkarScreen extends StatefulWidget {
  const AthkarScreen({
    super.key,
    this.embedded = false,
    this.initialCategoryId,
  });

  /// عند التضمين داخل «الحديث والأذكار» نعرض المحتوى بلا Scaffold إضافي.
  final bool embedded;

  /// فئة تُفتح تلقائيًا عند الدخول (من رابط أو ناقل التنقل).
  final String? initialCategoryId;

  @override
  State<AthkarScreen> createState() => _AthkarScreenState();
}

class _AthkarScreenState extends State<AthkarScreen> {
  static const _repository = AthkarRepository();

  late final NoorLinkBus _bus;
  List<AthkarCategoryData> _categories = const [];
  Map<String, int> _counts = const {};
  bool _loading = true;
  Object? _error;
  String? _pendingCategoryId;

  @override
  void initState() {
    super.initState();
    _bus = NoorLinkBus.instance;
    _bus.addListener(_onLink);
    _pendingCategoryId = widget.initialCategoryId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePending());
    _load();
  }

  @override
  void dispose() {
    _bus.removeListener(_onLink);
    super.dispose();
  }

  void _onLink() => _consumePending();

  /// يستهلك نية فتح فئة أذكار؛ إن لم تُحمَّل الفئات بعد تُحفظ للتنفيذ بعد التحميل.
  void _consumePending() {
    final intent = _bus.consume<OpenAthkarCategoryIntent>();
    if (intent == null) return;
    _openCategoryById(intent.categoryId);
  }

  void _openCategoryById(String id) {
    for (final category in _categories) {
      if (category.id == id) {
        _open(category);
        return;
      }
    }
    _pendingCategoryId = id;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final categories = await _repository.load();
      final counts = await AppPrefs.athkarProgress();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _counts = counts;
        _loading = false;
      });
      final pending = _pendingCategoryId;
      if (pending != null) {
        _pendingCategoryId = null;
        _openCategoryById(pending);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  int _completed(AthkarCategoryData category) => category.items
      .where((item) => (_counts[item.id] ?? item.repeat) <= 0)
      .length;

  Future<void> _open(AthkarCategoryData category) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AthkarReaderPage(
          category: category,
          initialCounts: _counts,
          onCountsChanged: (counts) {
            if (mounted) setState(() => _counts = counts);
          },
        ),
      ),
    );
    if (!mounted) return;
    // أعِد القراءة من التخزين لالتقاط أي تغيير خارجي أو تصفير يومي.
    final counts = await AppPrefs.athkarProgress();
    if (mounted) setState(() => _counts = counts);
  }

  Future<void> _resetAll() async {
    await AppPrefs.resetAthkarProgress();
    if (!mounted) return;
    setState(() => _counts = const {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تصفير عدّادات الأذكار لليوم')),
    );
  }

  IconData _iconFor(String id) {
    switch (id) {
      case 'morning':
        return Icons.wb_sunny_outlined;
      case 'evening':
        return Icons.nightlight_outlined;
      case 'afterPrayer':
        return Icons.mosque_outlined;
      case 'sleep':
        return Icons.bedtime_outlined;
      case 'waking':
        return Icons.bed_outlined;
      case 'ruqyah':
        return Icons.health_and_safety_outlined;
      case 'duas':
        return Icons.volunteer_activism_outlined;
      default:
        return Icons.menu_book_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    if (widget.embedded) {
      return Column(
        children: [
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
              child: Row(
                children: [
                  Text(
                    'الأذكار والأدعية',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'تصفير عدّادات اليوم',
                    onPressed: _categories.isEmpty ? null : _resetAll,
                    icon: const Icon(Icons.restart_alt),
                  ),
                ],
              ),
            ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار'),
        actions: [
          IconButton(
            tooltip: 'تصفير عدّادات اليوم',
            onPressed: _categories.isEmpty ? null : _resetAll,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _ErrorBody(onRetry: _load);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          'أذكار وأدعية من «حصن المسلم» ونصوص قرآنية محفوظة محليًا، '
          'تُقرأ دون إنترنت.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        for (final category in _categories)
          _CategoryCard(
            category: category,
            icon: _iconFor(category.id),
            completed: _completed(category),
            onTap: () => _open(category),
          ),
        const SizedBox(height: 8),
        Text(
          'اضغط أي ذكر لإنقاص عدّاده. يُصفَّر التقدّم تلقائيًا مع بداية '
          'يوم جديد.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.icon,
    required this.completed,
    required this.onTap,
  });

  final AthkarCategoryData category;
  final IconData icon;
  final int completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = category.items.length;
    final progress = total == 0 ? 0.0 : completed / total;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: theme.colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.titleAr,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$completed/$total',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_back_ios_new, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            const Text(
              'تعذّر تحميل ملفات الأذكار المرفقة.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}
