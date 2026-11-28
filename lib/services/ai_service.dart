import '../astronomy/data/astronomy_ai_result.dart';
import '../core/api.dart';
import '../core/constants.dart';
import '../core/failures.dart';
import '../core/prefs.dart';

/// كل ما يخص الذكاء الاصطناعي في مكان واحد.
/// لا يُرسل أي مفتاح API من التطبيق، ولا تُطلب منه نصوص دينية؛
/// يُطلب فقط وصف عام أو مراجع يُتحقَّق منها محليًا قبل عرضها.
class AiService {
  AiService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  /// العنوان العام للخادم الوسيط: قيمة الإعدادات إن وُجدت، وإلا قيمة البناء.
  Future<String> _endpoint() async {
    final saved = await AppPrefs.aiEndpoint();
    final endpoint = (saved ?? AppConstants.aiEndpoint).trim();
    if (endpoint.isEmpty) throw const MissingEndpointFailure();
    return endpoint;
  }

  /// إجابة معلومات عامة. التنبيه الثابت يُعرض في الواجهة دائمًا.
  Future<String> ask(String question) async {
    final data = await _api.aiRequest(
      endpoint: await _endpoint(),
      question: question.trim(),
      deviceId: await AppPrefs.aiDeviceId(),
    );
    final answer = data['answer'];
    if (answer is! String || answer.trim().isEmpty) throw const ParseFailure();
    return answer.trim();
  }

  /// سؤال فلكي: الخادم ينفّذ الأدوات، والتطبيق يتحقق من جدول النتائج قبل العرض.
  Future<AstronomyAiResult> askAstronomy(String question) async {
    final data = await _api.aiRequest(
      endpoint: await _endpoint(),
      question: question.trim(),
      mode: 'astronomy',
      deviceId: await AppPrefs.aiDeviceId(),
    );
    return AstronomyAiResult.fromJson(data);
  }

  /// يُرجع مراجع فقط؛ على SearchService التحقق من وجودها في البيانات المحلية.
  Future<List<Map<String, dynamic>>> meaningRefs(String description) async {
    final data = await _api.aiRequest(
      endpoint: await _endpoint(),
      question: 'ابحث عن: ${description.trim()}',
      mode: 'refs',
      deviceId: await AppPrefs.aiDeviceId(),
    );
    final refs = data['refs'];
    if (refs is! List) return const [];
    return refs.whereType<Map<String, dynamic>>().toList();
  }
}
