/// The two text modes that may use either the Worker or Firebase AI Logic.
///
/// Astronomy intentionally stays on the Worker because it needs the local
/// deterministic tool loop; it is not part of this interface.
abstract interface class AiProvider {
  /// Stable identifier used for diagnostics, never for user content.
  String get id;

  /// Whether this build has enough configuration to send a request.
  Future<bool> isConfigured();

  /// General-information answer. Never religious source text.
  Future<String> ask(String question);

  /// Candidate references; the caller must validate every item locally.
  Future<List<Map<String, dynamic>>> meaningRefs(String description);
}
