/// شاشة الاكتشاف اليومي: مواقيت + مسارات إسلامية + أحداث فلكية موثّقة،
/// بترتيب يعرض الحدث المهم ولماذا يهم وهل يُمكن رصده وماذا نتعلم.
library;

import 'package:material_ui/material_ui.dart';

import '../../astronomy/models/education_models.dart';
import '../../identity/presentation/identity_editor_screen.dart';
import '../../identity/repositories/identity_repository.dart';
import '../../identity/services/discovery_notification_scheduler.dart';
import '../services/daily_discovery_engine.dart';
import '../services/daily_discovery_service.dart';
import 'discovery_event_card.dart';

class DailyDiscoveryScreen extends StatefulWidget {
  const DailyDiscoveryScreen({
    super.key,
    required this.service,
    required this.identityRepository,
    this.scheduler,
  });

  final DailyDiscoveryService service;
  final IdentityRepository identityRepository;
  final DiscoveryNotificationScheduler? scheduler;

  @override
  State<DailyDiscoveryScreen> createState() => _DailyDiscoveryScreenState();
}

class _DailyDiscoveryScreenState extends State<DailyDiscoveryScreen> {
  late Future<DiscoveryFeed> _feed;

  @override
  void initState() {
    super.initState();
    _feed = widget.service.load();
  }

  void _refresh() {
    setState(() => _feed = widget.service.load());
  }

  Future<void> _openIdentity() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            IdentityEditorScreen(repository: widget.identityRepository),
      ),
    );
    if (changed == true && mounted) _refresh();
  }

  Future<void> _syncNotifications() async {
    final scheduler = widget.scheduler;
    if (scheduler == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('جدولة الإشعارات غير متاحة على هذا الجهاز.'),
        ),
      );
      return;
    }
    try {
      final reminders = await scheduler.sync(
        identityRepository: widget.identityRepository,
        discoveryService: widget.service,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reminders.isEmpty
                ? 'لا توجد تذكيرات مطابقة لاختياراتك الآن.'
                : 'تم جدولة ${reminders.length} تذكيرًا محليًا.',
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّرت جدولة التذكيرات على هذا الجهاز.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('اكتشاف اليوم'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: FutureBuilder<DiscoveryFeed>(
          future: _feed,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || snapshot.data == null) {
              return ListView(
                children: [
                  const SizedBox(height: 80),
                  const Center(
                    child: Text('تعذّر تحميل التغذية اليومية. حاول مرة أخرى.'),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(200, 48),
                      ),
                      onPressed: _refresh,
                      child: const Text('إعادة المحاولة'),
                    ),
                  ),
                ],
              );
            }
            return _feedContent(snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _feedContent(DiscoveryFeed feed) {
    final primary = feed.primary;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
      children: [
        const Text(
          'معلومات تعليمية ورصدية فقط؛ لا أبراج ولا تنبؤات شخصية.',
          style: TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _openIdentity,
                child: const Text('بطاقة الهوية'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: _syncNotifications,
          child: const Text('تحديث إشعارات الاكتشاف'),
        ),
        const SizedBox(height: 12),
        _section(
          'مواقيت اليوم',
          children: [
            if (feed.prayer == null)
              const Text('لا توجد مواقيت محسوبة حاليًا.')
            else ...[
              Text(feed.prayer!.locationLabelAr),
              Text(feed.prayer!.nextPrayerAr),
              ...feed.prayer!.timesAr.map((line) => Text(line)),
            ],
          ],
        ),
        _section(
          '١) حدث اليوم المهم',
          children: [
            if (primary == null)
              const Text('لا توجد أحداث موثّقة ضمن البيانات المتاحة.')
            else
              DiscoveryEventCard(view: primary),
          ],
        ),
        _section(
          '٢) لماذا يهم علميًا؟',
          children: [
            if (feed.learning.scientificClaims.isEmpty)
              const Text(
                'لا توجد مادة علمية مراجعة مرتبطة بالحدث ضمن البيانات.',
              )
            else
              ...feed.learning.scientificClaims.take(3).map(_claimTile),
          ],
        ),
        _section(
          '٣) هل يمكن رصده من موقعي؟',
          children: [
            if (primary == null)
              const Text('لا يوجد حدث لتقييمه.')
            else if (primary.locallyVisible)
              const Text(
                'وصف المصدر يذكر المنطقة التي اخترتها صراحةً؛ هذه فرصة رصد محتملة، لا وعدًا بالرؤية.',
              )
            else
              const Text(
                'لم يطابق وصف المصدر المنطقة التي اخترتها؛ لا نُعلن رؤية محلية.',
              ),
            if (primary != null)
              Text('المنطقة في المصدر: ${primary.event.visibilityRegionAr}'),
          ],
        ),
        _section(
          '٤) ماذا أتعلم عنه؟',
          children: [
            if (feed.learning.topics.isEmpty)
              const Text('لم تختر اهتمامات فلكية؛ اخترها من بطاقة الهوية.')
            else
              ...feed.learning.topics.map(
                (topic) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(topic.titleAr),
                  subtitle: Text(topic.summaryAr),
                ),
              ),
            if (feed.learning.islamicFocus.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'مساراتك الإسلامية المختارة (تذكير بالمراجعة لا نص ديني):',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              ...feed.learning.islamicFocus.map((text) => Text('• $text')),
            ],
          ],
        ),
        _section(
          '٥) معلومات تاريخية ذات صلة',
          children: [
            if (feed.learning.historicalClaims.isEmpty)
              const Text(
                'لا توجد معلومة تاريخية موثّقة مرتبطة ضمن البيانات المراجعة.',
              )
            else
              ...feed.learning.historicalClaims.take(3).map(_claimTile),
          ],
        ),
        _section(
          'الأحداث الاستثنائية العالمية (تبقى ظاهرة دائمًا)',
          children: [
            if (feed.exceptionalEvents.isEmpty)
              const Text('لا توجد أحداث استثنائية موثّقة في النافذة الحالية.')
            else
              ...feed.exceptionalEvents.map(
                (view) => DiscoveryEventCard(view: view),
              ),
          ],
        ),
        _section(
          'الأحداث القادمة حسب اهتماماتك',
          children: [
            if (feed.events.isEmpty)
              const Text('لا توجد أحداث موثّقة ضمن البيانات المتاحة.')
            else
              ...feed.events
                  .take(8)
                  .map((view) => DiscoveryEventCard(view: view)),
          ],
        ),
        _section(
          'المصدر والدقة',
          children: [
            Text(feed.sourceNote),
            Text('المنطقة الزمنية: ${feed.timeZoneName}'),
            Text(
              'وقت التوليد: ${feed.generatedAtLocal.year}/${_two(feed.generatedAtLocal.month)}/${_two(feed.generatedAtLocal.day)}',
            ),
          ],
        ),
      ],
    );
  }

  Widget _claimTile(EducationClaim claim) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(claim.titleAr),
      subtitle: Text(
        '${claim.bodyAr}\nالمصدر: ${claim.sourceName} — ${claim.sourceUrl}',
      ),
      isThreeLine: true,
    );
  }

  Widget _section(String title, {required List<Widget> children}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
