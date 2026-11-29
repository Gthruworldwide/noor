/// تخزين محلي اختياري لهوية نور. كل الحقول اختيارية، ولا يُحفظ أي حقل
/// ممنوع (ميلاد، تدين، مذهب، صحة، شخصية، قدر، تقييم أو ترتيب).
library;

import 'dart:convert';

import '../../astronomy/services/astronomy_notification_types.dart';
import '../../core/constants.dart';
import '../../core/prefs.dart';
import '../../discovery/services/daily_discovery_service.dart';
import '../models/identity_models.dart';
import '../services/discovery_notification_scheduler.dart';
import '../services/identity_classifier.dart';
import '../services/identity_notification_bridge.dart';

class IdentityRepository {
  IdentityRepository({this.bridge = const IdentityNotificationBridge()});

  static const String storageKey = 'noor_identity_v1';

  final IdentityNotificationBridge bridge;

  /// جدولة الإشعار اليومي المجمع تلقائيًا عند حفظ الإعدادات.
  /// يُربط عبر [attachScheduler]؛ إن غاب، الحفظ محلي فقط.
  DiscoveryNotificationScheduler? scheduler;
  DailyDiscoveryService? discoveryService;

  /// P1: يربط الجدولة التلقائية بحفظ الإعدادات.
  void attachScheduler({
    required DiscoveryNotificationScheduler scheduler,
    required DailyDiscoveryService discoveryService,
  }) {
    this.scheduler = scheduler;
    this.discoveryService = discoveryService;
  }

  Future<NoorIdentity> load() async {
    final prefs = await AppPrefs.instance;
    final raw = prefs.getString(storageKey);
    var identity = const NoorIdentity();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final safe = <String, dynamic>{};
          for (final entry in decoded.entries) {
            final key = entry.key.toString();
            if (!IdentityClassifier.isForbiddenField(key)) {
              safe[key] = entry.value;
            }
          }
          identity = NoorIdentity.fromJson(safe);
        }
      } on Object {
        // بيانات تالفة: لا نخترع هوية بديلة، نعود للفراغ المعلن.
        identity = const NoorIdentity();
      }
    }
    // إعدادات الصلاة والفلك مصدرها شاشاتها القائمة. نقرأ الحالة الفعلية عند
    // العرض دون إعادة كتابتها، حتى لا تُتجاهل اختيارات المستخدم.
    return identity.copyWith(
      notification: await _liveNotificationFlags(identity.notification),
    );
  }

  Future<NotificationSettings> _liveNotificationFlags(
    NotificationSettings saved,
  ) async {
    var prayer = false;
    for (final key in kActualPrayers) {
      if (await AppPrefs.notificationEnabled(key)) {
        prayer = true;
        break;
      }
    }
    var astronomy = false;
    for (final category in kAstroNotificationCategories) {
      if (category.key == 'opportunity') continue;
      if (await AppPrefs.astroNotificationEnabled(category.key)) {
        astronomy = true;
        break;
      }
    }
    final observation = await AppPrefs.astroNotificationEnabled('opportunity');
    return saved.copyWith(
      prayer: prayer,
      astronomy: astronomy,
      observation: observation,
    );
  }

  Future<void> save(NoorIdentity identity) async {
    final json = identity.toJson();
    final containsForbidden = json.keys.any(
      IdentityClassifier.isForbiddenField,
    );
    if (containsForbidden) {
      throw ArgumentError('الهوية لا تقبل حقولًا ممنوعة');
    }
    await (await AppPrefs.instance).setString(storageKey, jsonEncode(json));
    await bridge.apply(identity.notification);
    // P1: أعِد جدولة الإشعار اليومي المجمع تلقائيًا عند حفظ الإعدادات.
    await _reschedule();
  }

  Future<void> _reschedule() async {
    final s = scheduler;
    final d = discoveryService;
    if (s == null || d == null) return;
    try {
      await s.sync(identityRepository: this, discoveryService: d);
    } on Object {
      // فشل الجدولة لا يوقف حفظ الهوية المحلي.
    }
  }

  Future<void> reset() async {
    final prefs = await AppPrefs.instance;
    await prefs.remove(storageKey);
    await bridge.reset();
  }
}
