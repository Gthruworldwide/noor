import '../../astronomy/data/astronomy_ai_result.dart';
import '../../core/api.dart';
import '../../core/constants.dart';
import '../../core/failures.dart';
import '../../core/prefs.dart';
import 'ai_content_guard.dart';
import 'ai_provider.dart';

/// Existing Cloudflare Worker path. Kept intact as the default and rollback.
class WorkerAiProvider implements AiProvider {
  WorkerAiProvider({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  @override
  String get id => 'worker';

  /// The public endpoint from Settings, falling back to the build-time value.
  Future<String> _endpoint() async {
    final saved = await AppPrefs.aiEndpoint();
    final endpoint = (saved ?? AppConstants.aiEndpoint).trim();
    if (endpoint.isEmpty) throw const MissingEndpointFailure();
    return endpoint;
  }

  /// Checks Worker reachability and provider configuration without calling an LLM.
  /// [endpoint] lets Settings test the text field before it is saved.
  Future<void> checkAvailability({String? endpoint}) async {
    final supplied = endpoint?.trim();
    if (supplied != null && supplied.isEmpty) {
      throw const MissingEndpointFailure();
    }
    await _api.aiHealthCheck(endpoint: supplied ?? await _endpoint());
  }

  @override
  Future<bool> isConfigured() async {
    try {
      return (await _endpoint()).isNotEmpty;
    } on AppFailure {
      return false;
    }
  }

  @override
  Future<String> ask(String question) async {
    final data = await _api.aiRequest(
      endpoint: await _endpoint(),
      question: normalizeAiQuestion(question),
      deviceId: await AppPrefs.aiDeviceId(),
    );
    return validateAiAnswer(data['answer'] as String?);
  }

  /// Astronomy is always handled by the Worker tool loop.
  Future<AstronomyAiResult> askAstronomy(String question) async {
    final data = await _api.aiRequest(
      endpoint: await _endpoint(),
      question: normalizeAiQuestion(question),
      mode: 'astronomy',
      deviceId: await AppPrefs.aiDeviceId(),
    );
    return AstronomyAiResult.fromJson(data);
  }

  @override
  Future<List<Map<String, dynamic>>> meaningRefs(String description) async {
    final data = await _api.aiRequest(
      endpoint: await _endpoint(),
      question: normalizeAiQuestion('ابحث عن: ${description.trim()}'),
      mode: 'refs',
      deviceId: await AppPrefs.aiDeviceId(),
    );
    return sanitizeAiRefs(data);
  }
}
