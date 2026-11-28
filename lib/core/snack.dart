import 'package:material_ui/material_ui.dart';

/// إظهار SnackBar واحد فقط، وتفادي تكرار «لا يوجد إنترنت حاليًا»
/// عند التنقّل بين الشاشات المحلية أو تكرار نفس الخطأ في فترة قصيرة.
class NoorSnack {
  static DateTime? _lastNetworkAt;
  static String? _lastNetworkMessage;

  static const Duration _networkCooldown = Duration(seconds: 3);

  /// شريط شبكة مُزال التكرار: يُغلق الحالي ولا يكدّس عدّة.
  static void networkOnce(
    BuildContext context, {
    String message = 'لا يوجد إنترنت حاليًا',
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final now = DateTime.now();
    if (_lastNetworkMessage == message &&
        _lastNetworkAt != null &&
        now.difference(_lastNetworkAt!) < _networkCooldown) {
      return;
    }
    _lastNetworkAt = now;
    _lastNetworkMessage = message;
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
