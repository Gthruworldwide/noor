import '../astronomy/data/astronomy_ai_result.dart';
import '../core/api.dart';
import '../core/constants.dart';
import '../core/failures.dart';
import 'ai/ai_content_guard.dart';
import 'ai/ai_provider.dart';
import 'ai/firebase_ai_provider.dart';
import 'ai/worker_ai_provider.dart';

/// كل ما يخص الذكاء الاصطناعي في مكان واحد.
/// لا يُرسل أي مفتاح API من التطبيق، ولا تُطلب منه نصوص دينية؛
/// يُطلب فقط وصف عام أو مراجع يُتحقَّق منها محليًا قبل عرضها.
///
/// `NOOR_AI_PROVIDER` يختار مسار ask/refs فقط، والافتراضي worker.
/// الفلك يظل دائمًا على Worker لأن حسابه يحتاج دورة الأدوات الحتمية.
class AiService {
  AiService({
    ApiClient? api,
    AiProvider? provider,
    WorkerAiProvider? workerProvider,
    DateTime Function()? clock,
    Duration? cooldown,
  }) : _worker = workerProvider ?? WorkerAiProvider(api: api ?? ApiClient()),
       _clock = clock ?? DateTime.now,
       _cooldown = cooldown ?? AppConstants.aiCooldown {
    _provider =
        provider ??
        (AppConstants.useFirebaseAi ? FirebaseAiProvider() : _worker);
  }

  late final AiProvider _provider;
  final WorkerAiProvider _worker;
  final DateTime Function() _clock;
  final Duration _cooldown;
  DateTime? _lastRequestAt;

  /// The active text provider (`worker` by default, or `firebase`).
  String get providerId => _provider.id;

  /// Whether the selected provider has the configuration it needs.
  Future<bool> isConfigured() => _provider.isConfigured();

  /// يفحص وصول التطبيق إلى Worker ووجود مزوّد مهيأ، دون إرسال سؤال.
  /// لا يستهلك رصيد النموذج ولا يثبت صلاحية مفاتيح المزوّد. يظل هذا الفحص
  /// خاصًا بـ Worker حتى في بناء Firebase، لأن الفلك والتراجع يعتمدان عليه.
  Future<void> checkAvailability({String? endpoint}) =>
      _worker.checkAvailability(endpoint: endpoint);

  /// إجابة معلومات عامة. التنبيه الثابت يُعرض في الواجهة دائمًا.
  Future<String> ask(String question) async {
    final normalized = normalizeAiQuestion(question);
    _enforceCooldown();
    return _provider.ask(normalized);
  }

  /// سؤال فلكي: الخادم ينفّذ الأدوات، والتطبيق يتحقق من جدول النتائج قبل العرض.
  Future<AstronomyAiResult> askAstronomy(String question) async {
    final normalized = normalizeAiQuestion(question);
    _enforceCooldown();
    return _worker.askAstronomy(normalized);
  }

  /// يُرجع مراجع فقط؛ على SearchService التحقق من وجودها في البيانات المحلية.
  Future<List<Map<String, dynamic>>> meaningRefs(String description) async {
    // التحقق على الطلب الكامل؛ المزوّد يضيف البادئة مرة واحدة فقط.
    normalizeAiQuestion('ابحث عن: ${description.trim()}');
    _enforceCooldown();
    return _provider.meaningRefs(description.trim());
  }

  void _enforceCooldown() {
    final now = _clock();
    final last = _lastRequestAt;
    if (last != null) {
      final elapsed = now.difference(last);
      if (elapsed < _cooldown) {
        throw MessageFailure(
          'انتظر ${_cooldown.inSeconds} ثوانٍ بين طلبات الذكاء الاصطناعي.',
        );
      }
    }
    _lastRequestAt = now;
  }
}
