import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../astronomy/presentation/astronomy_hub_screen.dart';
import '../../core/di.dart';
import '../../core/navigation/noor_link_bus.dart';
import 'prayer_screen.dart';

/// تبويب «المواقيت والكون»: مواقيت الصلاة والقبلة مع الفلك والمواقيت
/// الكونية في تبويبين علويين داخل الشاشة نفسها.
class PrayerAstronomyHubScreen extends StatefulWidget {
  const PrayerAstronomyHubScreen({super.key});

  @override
  State<PrayerAstronomyHubScreen> createState() =>
      _PrayerAstronomyHubScreenState();
}

class _PrayerAstronomyHubScreenState extends State<PrayerAstronomyHubScreen>
    with SingleTickerProviderStateMixin {
  late final NoorLinkBus _bus;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _bus = NoorLinkBus.instance;
    // قد تكون النية وصلت قبل بناء التبويب؛ نستهلكها هنا.
    final pending = _bus.consume<OpenPrayerAstronomyIntent>();
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: (pending?.subTabIndex ?? 0).clamp(0, 1),
    );
    _bus.addListener(_onLink);
  }

  void _onLink() {
    final intent = _bus.consume<OpenPrayerAstronomyIntent>();
    if (intent == null) return;
    final index = intent.subTabIndex.clamp(0, 1);
    if (_tabs.index != index) _tabs.animateTo(index);
  }

  @override
  void dispose() {
    _bus.removeListener(_onLink);
    _tabs.dispose();
    super.dispose();
  }

  bool _isTypingInTextField() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    final widget = focusContext.widget;
    if (widget is EditableText) return true;
    return focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _selectSubTab(int index) {
    if (_isTypingInTextField()) return;
    if (index < 0 || index >= _tabs.length) return;
    if (_tabs.index == index) return;
    _tabs.animateTo(index);
  }

  void _toggleSubTab() {
    if (_isTypingInTextField()) return;
    final nextIndex = (_tabs.index + 1) % _tabs.length;
    _tabs.animateTo(nextIndex);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 800) {
          // اللابتوب: الصلاة والفلك جنبًا لبعضهما دون تبويب فرعي.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: const PrayerScreen(embedded: true)),
              Expanded(
                child: AstronomyHubScreen(
                  repository: astronomyRepository,
                  scheduler: astronomyNotificationScheduler,
                  embedded: true,
                ),
              ),
            ],
          );
        }
        final isDesktop =
            !kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.windows ||
                defaultTargetPlatform == TargetPlatform.macOS ||
                defaultTargetPlatform == TargetPlatform.linux);

        final content = Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: TabBar(
                controller: _tabs,
                tabs: const [
                  Tab(text: 'الصلاة والقبلة', icon: Icon(Icons.access_time)),
                  Tab(
                    text: 'الفلك والقبة السماوية',
                    icon: Icon(Icons.explore_outlined),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  const PrayerScreen(embedded: true),
                  AstronomyHubScreen(
                    repository: astronomyRepository,
                    scheduler: astronomyNotificationScheduler,
                    embedded: true,
                  ),
                ],
              ),
            ),
          ],
        );

        if (!isDesktop) return content;

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
                _selectSubTab(0),
            const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
                _selectSubTab(1),
            const SingleActivator(LogicalKeyboardKey.numpad1, alt: true): () =>
                _selectSubTab(0),
            const SingleActivator(LogicalKeyboardKey.numpad2, alt: true): () =>
                _selectSubTab(1),
            const SingleActivator(LogicalKeyboardKey.tab, control: true):
                _toggleSubTab,
          },
          child: Focus(autofocus: false, child: content),
        );
      },
    );
  }
}
