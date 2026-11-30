/// توجيه أحداث الإشعارات إلى الواجهة دون ربط دائري بـ DI.
library;

import 'package:material_ui/material_ui.dart';

import '../discovery/presentation/daily_discovery_screen.dart';
import '../discovery/services/daily_discovery_service.dart';
import '../identity/repositories/identity_repository.dart';
import '../identity/services/discovery_notification_scheduler.dart';

/// مفتاح التنقل العام للجذر؛ يُمرَّر إلى `MaterialApp.navigatorKey`.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// يفتح شاشة الاكتشاف اليومي عند ضغط إشعار `daily_digest:YYYY-MM-DD`.
/// أي حمولة أخرى تُجاهل بصمت؛ لا تُفتح شاشة بناءً على نص اقترحه نموذج ذكاء.
Future<bool> handleNotificationPayload(
  String? payload, {
  required DailyDiscoveryService discoveryService,
  required IdentityRepository identityRepository,
  DiscoveryNotificationScheduler? scheduler,
}) async {
  final match = RegExp(r'^daily_digest:(\d{4}-\d{2}-\d{2})$')
      .firstMatch(payload?.trim() ?? '');
  if (match == null) return false;
  if (DateTime.tryParse(match.group(1)!) == null) return false;

  final context = rootNavigatorKey.currentContext;
  if (context == null) return false;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DailyDiscoveryScreen(
        service: discoveryService,
        identityRepository: identityRepository,
        scheduler: scheduler,
      ),
    ),
  );
  return true;
}
