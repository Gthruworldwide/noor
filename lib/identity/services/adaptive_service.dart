/// خدمة التخصيص التكيّفي: لا تسجّل سوى ما يضغط المستخدم على «اعتماد»،
/// ولا تعمل إطلاقًا عندما يكون التخصيص متوقفًا. لا توجد درجات أو ترتيب.
library;

import '../models/adaptive_models.dart';
import '../models/identity_models.dart';
import '../repositories/identity_repository.dart';

class AdaptiveService {
  const AdaptiveService(this._repository);

  final IdentityRepository _repository;

  Future<AdaptiveSettings> load() async => (await _repository.load()).adaptive;

  Future<NoorIdentity> confirmTopic({
    required String subjectId,
    required String labelAr,
    required String sourceScreen,
  }) async {
    final identity = await _repository.load();
    if (!identity.adaptive.enabled || subjectId.isEmpty) return identity;
    final updated = identity.adaptive.withSignal(
      InteractionSignal(
        id: 'topic-$subjectId',
        kind: InteractionKind.confirmedTopic,
        subjectId: subjectId,
        labelAr: labelAr,
        createdAtUtc: DateTime.now().toUtc(),
        sourceScreen: sourceScreen,
      ),
    );
    final result = identity.copyWith(adaptive: updated);
    await _repository.save(result);
    return result;
  }

  Future<NoorIdentity> confirmEvent({
    required String eventId,
    required String labelAr,
    required String sourceScreen,
  }) async {
    final identity = await _repository.load();
    if (!identity.adaptive.enabled || eventId.isEmpty) return identity;
    final updated = identity.adaptive.withSignal(
      InteractionSignal(
        id: 'event-$eventId',
        kind: InteractionKind.confirmedEvent,
        subjectId: eventId,
        labelAr: labelAr,
        createdAtUtc: DateTime.now().toUtc(),
        sourceScreen: sourceScreen,
      ),
    );
    final result = identity.copyWith(adaptive: updated);
    await _repository.save(result);
    return result;
  }

  Future<NoorIdentity> setEnabled(bool enabled) async {
    final identity = await _repository.load();
    final result = identity.copyWith(
      adaptive: enabled
          ? identity.adaptive.copyWith(enabled: true)
          : const AdaptiveSettings(),
    );
    await _repository.save(result);
    return result;
  }

  /// مسح سجل التفاعل فقط مع الإبقاء على اختيار المستخدم للتخصيص.
  Future<NoorIdentity> clearHistory() async {
    final identity = await _repository.load();
    final result = identity.copyWith(adaptive: identity.adaptive.cleared());
    await _repository.save(result);
    return result;
  }

  Set<String> approvedSubjectIds(NoorIdentity identity) =>
      identity.adaptive.enabled
      ? identity.adaptive.signals.map((s) => s.subjectId).toSet()
      : const <String>{};
}
