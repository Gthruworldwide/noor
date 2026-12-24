import 'package:material_ui/material_ui.dart';

import '../../core/navigation/noor_link_bus.dart';
import '../athkar/athkar_screen.dart';
import 'hadith_screen.dart';

/// تبويب «الحديث والأذكار»: مكتبة HadeethEnc المحلية مع الأذكار والأدعية
/// في تبويبين علويين.
class HadithAthkarHubScreen extends StatefulWidget {
  const HadithAthkarHubScreen({super.key});

  @override
  State<HadithAthkarHubScreen> createState() => _HadithAthkarHubScreenState();
}

class _HadithAthkarHubScreenState extends State<HadithAthkarHubScreen>
    with SingleTickerProviderStateMixin {
  late final NoorLinkBus _bus;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _bus = NoorLinkBus.instance;
    // لا نستهلك النية هنا: AthkarScreen هو من ينفّذها بعد بنائه.
    final hasPendingAthkar = _bus.pending is OpenAthkarCategoryIntent;
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: hasPendingAthkar ? 1 : 0,
    );
    _bus.addListener(_onLink);
  }

  void _onLink() {
    if (_bus.pending is! OpenAthkarCategoryIntent) return;
    if (_tabs.index != 1) _tabs.animateTo(1);
  }

  @override
  void dispose() {
    _bus.removeListener(_onLink);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 800) {
          // اللابتوب: العرضان جنبًا لبعضهما دون تبويب فرعي.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: const HadithScreen()),
              Expanded(child: const AthkarScreen(embedded: true)),
            ],
          );
        }
        return Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: TabBar(
                controller: _tabs,
                tabs: const [
                  Tab(
                    text: 'الأحاديث النبوية',
                    icon: Icon(Icons.library_books_outlined),
                  ),
                  Tab(
                    text: 'الأذكار والأدعية',
                    icon: Icon(Icons.mosque_outlined),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: const [HadithScreen(), AthkarScreen(embedded: true)],
              ),
            ),
          ],
        );
      },
    );
  }
}
