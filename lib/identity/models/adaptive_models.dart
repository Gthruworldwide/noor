/// إشارات التخصيص التكيّفي. لا تُسجَّل إلا بعد أن يضغط المستخدم صراحةً على
/// «اعتماد»، ولا تُستخدم أبدًا لاستنتاج تدين أو صحة أو شخصية أو حظ أو قدر.
library;

enum InteractionKind { confirmedTopic, confirmedEvent }

String interactionKindAr(InteractionKind kind) => switch (kind) {
  InteractionKind.confirmedTopic => 'موضوع اعتمده المستخدم',
  InteractionKind.confirmedEvent => 'حدث اعتمده المستخدم',
};

class InteractionSignal {
  const InteractionSignal({
    required this.id,
    required this.kind,
    required this.subjectId,
    required this.labelAr,
    required this.createdAtUtc,
    required this.sourceScreen,
  });

  final String id;
  final InteractionKind kind;
  final String subjectId;
  final String labelAr;
  final DateTime createdAtUtc;
  final String sourceScreen;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'subject_id': subjectId,
    'label_ar': labelAr,
    'created_at_utc': createdAtUtc.toIso8601String(),
    'source_screen': sourceScreen,
  };

  factory InteractionSignal.fromJson(Map<String, Object?> json) {
    final kind = InteractionKind.values.firstWhere(
      (value) => value.name == json['kind'],
      orElse: () => InteractionKind.confirmedTopic,
    );
    return InteractionSignal(
      id: json['id'] as String? ?? '',
      kind: kind,
      subjectId: json['subject_id'] as String? ?? '',
      labelAr: json['label_ar'] as String? ?? '',
      createdAtUtc:
          DateTime.tryParse(json['created_at_utc'] as String? ?? '')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      sourceScreen: json['source_screen'] as String? ?? '',
    );
  }
}

/// التخصيص التكيّفي مغلق افتراضيًا؛ المستخدم وحده يفعّله ويمسح سجله.
class AdaptiveSettings {
  const AdaptiveSettings({this.enabled = false, this.signals = const []});

  final bool enabled;
  final List<InteractionSignal> signals;

  AdaptiveSettings copyWith({
    bool? enabled,
    List<InteractionSignal>? signals,
  }) => AdaptiveSettings(
    enabled: enabled ?? this.enabled,
    signals: signals ?? this.signals,
  );

  AdaptiveSettings withSignal(InteractionSignal signal) => AdaptiveSettings(
    enabled: enabled,
    signals: [...signals.where((s) => s.subjectId != signal.subjectId), signal],
  );

  AdaptiveSettings cleared() =>
      AdaptiveSettings(enabled: enabled, signals: const []);

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'signals': signals.map((signal) => signal.toJson()).toList(),
  };

  factory AdaptiveSettings.fromJson(Map<String, Object?> json) {
    final raw = json['signals'];
    final signals = raw is List
        ? raw
              .whereType<Map>()
              .map(
                (map) =>
                    InteractionSignal.fromJson(map.cast<String, Object?>()),
              )
              .where((signal) => signal.subjectId.isNotEmpty)
              .toList(growable: false)
        : const <InteractionSignal>[];
    return AdaptiveSettings(enabled: json['enabled'] == true, signals: signals);
  }
}
