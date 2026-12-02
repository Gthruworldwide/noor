/// Services for question and meaning have been effectively disabled;
/// no questions are sent to any external provider.
/// Astronomy calculations are handled locally within the app.
class AiService {
  AiService._();

  /// Whether a selected provider is configured — always false now.
  Future<bool> isConfigured() => Future.value(false);

  /// Checks availability of the worker without sending a question.
  Future<void> checkAvailability({String? endpoint}) => Future.value();

  /// Question service has been disabled; throws a clear error.
  Future<String> ask(String question) {
    throw UnsupportedError('خدمة السؤال ألغيت; لا تُرسل أسئلة إلى مزوّد خارجي.');
  }

  /// Astronomy question service has been disabled; computes locally.
  Future<void> askAstronomy(String question) async {
    // No-op; astronomy computed locally.
  }

  /// Looks up meaning references from local data only.
  Future<List<Map<String, dynamic>>> meaningRefs(String description) async {
    return const <Map<String, dynamic>>[];
  }
}