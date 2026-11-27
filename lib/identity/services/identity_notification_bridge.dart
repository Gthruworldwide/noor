/// يوفّق إعدادات إشعارات الهوية مع قنوات التطبيق القائمة دون لمس منطق الأذان.
/// لا تُنشأ هنا إشعارات جديدة؛ تُكتب فقط تفضيلات محلية يقرأها النظام الحالي.
library;

import '../../astronomy/services/astronomy_notification_types.dart';
import '../../core/constants.dart';
import '../../core/prefs.dart';
import '../models/identity_models.dart';

class IdentityNotificationBridge {
  const IdentityNotificationBridge();

  Future<void> apply(NotificationSettings settings) async {
    for (final key in kActualPrayers) {
      await AppPrefs.setNotificationEnabled(key, settings.prayer);
    }
    for (final category in kAstroNotificationCategories) {
      final enabled =
          settings.astronomy ||
          (category.key == 'opportunity' && settings.observation);
      await AppPrefs.setAstroNotificationEnabled(category.key, enabled);
    }
  }

  /// إعادة الضبط تعيد التفضيلات إلى قيمها الافتراضية المعلنة.
  Future<void> reset() => apply(const NotificationSettings());
}
