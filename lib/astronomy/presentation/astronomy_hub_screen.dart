/// مدخل الميزة الفلكية مستقل عن التبويبات الخمسة؛ يُفتح من الإعدادات.
library;

import 'package:material_ui/material_ui.dart';

import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import '../services/astronomy_location.dart';
import '../services/astronomy_notification_scheduler.dart';
import 'astronomy_ask_screen.dart';
import 'astronomy_sources_screen.dart';
import 'astronomy_year_screen.dart';
import 'birth_sky_screen.dart';
import 'dashboard_screen.dart';
import 'education_screen.dart';
import 'egyptian_heritage_screen.dart';
import 'notification_screen.dart';
import 'planetarium/planetarium_screen.dart';

class AstronomyHubScreen extends StatefulWidget {
  const AstronomyHubScreen({
    super.key,
    required this.repository,
    required this.scheduler,
    this.locationResolver = const AstronomyLocationResolver(),
  });

  final AstronomyRepository repository;
  final AstronomyNotificationScheduler scheduler;
  final AstronomyLocationResolver locationResolver;

  @override
  State<AstronomyHubScreen> createState() => _AstronomyHubScreenState();
}

class _AstronomyHubScreenState extends State<AstronomyHubScreen> {
  AstronomyLocation? _location;

  @override
  void initState() {
    super.initState();
    widget.locationResolver.resolve().then((location) {
      if (!mounted) return;
      setState(() => _location = location);
    });
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final location = _location ?? AstronomyLocation.cairo;
    return Scaffold(
      appBar: AppBar(title: const Text('الفلك وأسرار السماء')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'علم رصد وتقويم، لا تنبؤ',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: scheme.onPrimaryContainer),
                ),
                const SizedBox(height: 6),
                Text(
                  kAstronomyDisclaimer,
                  style: TextStyle(color: scheme.onPrimaryContainer),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'موقع الرصد: ${location.labelAr}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (location.isDefault)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'موقع افتراضي؛ اضبط موقعك من شاشة المواقيت للحصول على أوقات أدق.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('سماء اليوم'),
              subtitle: const Text(
                'القمر والشمس والكواكب والأحداث القادمة بالتوقيت المحلي',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(
                DashboardScreen(
                  repository: widget.repository,
                  location: location,
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.baby_changing_station_outlined),
              title: const Text('سماء الميلاد'),
              subtitle: const Text(
                'مواضع الأجرام في تاريخ محدد، دون تفسير شخصي',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(BirthSkyScreen(repository: widget.repository)),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('اسأل الفلك بالأدوات'),
              subtitle: const Text(
                'جدول نتائج الحساب أولًا، ثم شرح فيزيائي بلا أرقام من النموذج',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(const AstronomyAskScreen()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.history_edu_outlined),
              title: const Text('التعليم الفلكي المصري'),
              subtitle: const Text(
                'الديكان، الشعرى، التقويم، دندرة، الساعات الشمسية، وحياة الإنسان',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(const EducationScreen()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_balance_outlined),
              title: const Text('الفلك المصري القديم'),
              subtitle: const Text(
                'الشعرى وسوبدت، التقويم القبطي، دورة سوتيس، والمصادر',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(const EgyptianHeritageScreen()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event_note_outlined),
              title: const Text('أحداث السنة'),
              subtitle: const Text(
                'تصفّح شهرًا بشهر: أطوار وفصول وظواهر وشروق/غروب محسوبة، '
                'والكسوف والشهب من لقطة موثّقة',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(
                AstronomyYearScreen(
                  repository: widget.repository,
                  scheduler: widget.scheduler,
                  location: location,
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: const Text('مصادر الفلك وتراخيصه'),
              subtitle: const Text(
                'Meeus وIAU وNASA وastronomy-engine بإسناد محلي',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(const AstronomySourcesScreen()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('إشعارات الفلك'),
              subtitle: const Text('اختر الأحداث التي تهمك، وافحص مصادرها'),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(
                AstronomyNotificationScreen(
                  repository: widget.repository,
                  scheduler: widget.scheduler,
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.blur_on_outlined),
              title: const Text('القبة السماوية التفاعلية'),
              subtitle: const Text(
                'سحب وتكبير، بوصلة حية، شريط زمني، ودليل رؤية لكل جرم',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _push(
                PlanetariumScreen(
                  latitude: location.latitude,
                  longitude: location.longitude,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'الحسابات المحلية مبنية على خوارزميات Meeus عبر astronomia 1.1.1. '
            'أحداث ناسا مراجعة من صفحاتها الرسمية، وكل حدث يحمل مصدره.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
