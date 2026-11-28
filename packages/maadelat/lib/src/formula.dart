/// Data model for the unified, machine-readable formula catalogue.
///
/// Every [Formula] carries a published reference, its expected accuracy and a
/// deterministic Dart implementation. The [evaluate] callback is deliberately
/// excluded from [Formula.toJson] so the exported catalogue is plain data that
/// can be consumed by a Cloudflare Worker without executing Dart code.
library;

/// Evidence level of a catalogue entry.
///
/// `verified` entries must have an error bound, a validity range, a measured
/// error and at least one reference test whose source text contains the exact
/// formula id. `experimental` entries are documented models whose result is an
/// estimate; they are never exposed as Worker tools.
enum FormulaStatus {
  /// A reference case exercises this formula in `test/`.
  verified,

  /// A documented model with no single authoritative numerical reference.
  experimental,
}

/// How a catalogue result is obtained.
enum FormulaMethod {
  /// Closed-form algebra or geometry evaluated directly.
  analytic,

  /// Iterative numerical solve or integration from the pure-Dart core.
  numeric,

  /// Fitted or truncated approximation with a declared error bound.
  approximate,
}

/// Whether an entry is pure mathematics or an empirical model.
enum FormulaKind {
  /// Exact or numerically controlled mathematics; no atmospheric/social model.
  math,

  /// A model fitted to or justified by observations, with inherent uncertainty.
  empirical,
}

/// One documented input of a [Formula].
class FormulaInput {
  /// Creates an input description.
  const FormulaInput({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.unit,
    required this.range,
  });

  /// Machine-readable key used in [Formula.evaluate] input maps.
  final String id;

  /// Arabic label shown in generated documentation.
  final String nameAr;

  /// English label shown in generated documentation.
  final String nameEn;

  /// Unit of the input, or `dimensionless`.
  final String unit;

  /// Human-readable admissible range.
  final String range;

  /// JSON representation for `formulas.json`.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'unit': unit,
    'range': range,
  };
}

/// One documented output of a [Formula].
class FormulaOutput {
  /// Creates an output description.
  const FormulaOutput({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.unit,
  });

  /// Machine-readable key used in [Formula.evaluate] result maps.
  final String id;

  /// Arabic label shown in generated documentation.
  final String nameAr;

  /// English label shown in generated documentation.
  final String nameEn;

  /// Unit of the output, or `dimensionless`.
  final String unit;

  /// JSON representation for `formulas.json`.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'unit': unit,
  };
}

/// Deterministic implementation of a formula.
///
/// Implementations must not read the clock, the network or any mutable global
/// state; the same input map always returns the same output map.
typedef FormulaEvaluate = Map<String, num> Function(Map<String, num> inputs);

/// A catalogue entry that is both documented and executable.
class Formula {
  /// Creates a formula entry.
  Formula({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.field,
    required this.equation,
    required this.inputs,
    required this.outputs,
    required this.reference,
    required this.expectedAccuracy,
    required this.status,
    required this.errorBound,
    required this.errorBoundUnit,
    required this.validityRange,
    required this.method,
    required this.kind,
    required this.evaluate,
    this.measuredError,
    this.derivation = '',
  });

  /// Stable identifier, for example `islamic.qibla_bearing`.
  final String id;

  /// Arabic display name.
  final String nameAr;

  /// English display name.
  final String nameEn;

  /// One of `astronomy`, `egypt` or `islamic`.
  final String field;

  /// The equation as plain text, using ASCII mathematical notation.
  final String equation;

  /// Documented inputs with units and ranges.
  final List<FormulaInput> inputs;

  /// Documented outputs with units.
  final List<FormulaOutput> outputs;

  /// Published book, chapter or source URL.
  final String reference;

  /// Expected numerical accuracy in words.
  final String expectedAccuracy;

  /// Evidence level; see [FormulaStatus].
  final FormulaStatus status;

  /// Declared maximum absolute error in [errorBoundUnit].
  final double errorBound;

  /// Unit of [errorBound] and [measuredError].
  final String errorBoundUnit;

  /// Largest absolute error measured in a reference test, when available.
  final double? measuredError;

  /// Human-readable admissible domain of the whole formula.
  final String validityRange;

  /// How the result is obtained.
  final FormulaMethod method;

  /// Whether the result is mathematical or empirical.
  final FormulaKind kind;

  /// Short derivation note written to generated documentation.
  final String derivation;

  /// Deterministic implementation used by [FormulaRegistry.evaluate].
  final FormulaEvaluate evaluate;

  /// Returns a copy with an updated status or measured error.
  Formula copyWith({
    FormulaStatus? status,
    double? measuredError,
    String? derivation,
  }) => Formula(
    id: id,
    nameAr: nameAr,
    nameEn: nameEn,
    field: field,
    equation: equation,
    inputs: inputs,
    outputs: outputs,
    reference: reference,
    expectedAccuracy: expectedAccuracy,
    status: status ?? this.status,
    errorBound: errorBound,
    errorBoundUnit: errorBoundUnit,
    measuredError: measuredError ?? this.measuredError,
    validityRange: validityRange,
    method: method,
    kind: kind,
    derivation: derivation ?? this.derivation,
    evaluate: evaluate,
  );

  /// Plain-data JSON representation, excluding the executable callback.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'field': field,
    'equation': equation,
    'inputs': <dynamic>[for (final input in inputs) input.toJson()],
    'outputs': <dynamic>[for (final output in outputs) output.toJson()],
    'reference': reference,
    'expectedAccuracy': expectedAccuracy,
    'status': status.name,
    'errorBound': errorBound,
    'errorBoundUnit': errorBoundUnit,
    'measuredError': measuredError,
    'validityRange': validityRange,
    'method': method.name,
    'kind': kind.name,
    'derivation': derivation,
  };
}
