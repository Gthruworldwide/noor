/// Read-only access to the unified formula catalogue.
///
/// The registry is pure data plus deterministic dispatch; it never reads the
/// clock, the filesystem or the network.
///
/// Example:
/// ```dart
/// final registry = FormulaRegistry.instance;
/// print(registry.byField('islamic').length);
/// print(registry.search('قبلة').single.id);
/// ```
library;

import 'formula.dart';
import 'formulas.dart';

/// Immutable, queryable view of [kFormulaCatalog].
class FormulaRegistry {
  /// Creates a registry; the default constructor uses [kFormulaCatalog].
  FormulaRegistry([List<Formula>? formulas])
    : _formulas = List<Formula>.unmodifiable(
        (formulas ?? kFormulaCatalog).toList()..sort((a, b) {
          final fieldOrder = a.field.compareTo(b.field);
          return fieldOrder != 0 ? fieldOrder : a.id.compareTo(b.id);
        }),
      );

  /// Shared instance used by the application and the export script.
  static final FormulaRegistry instance = FormulaRegistry();

  final List<Formula> _formulas;

  /// All registered formulas, sorted by field then id.
  List<Formula> get all => _formulas;

  /// Formulas whose [Formula.field] equals [field].
  List<Formula> byField(String field) => List<Formula>.unmodifiable(
    _formulas.where((formula) => formula.field == field),
  );

  /// The formula with [id], or `null` when no such id is registered.
  Formula? byId(String id) {
    for (final formula in _formulas) {
      if (formula.id == id) return formula;
    }
    return null;
  }

  /// Case-insensitive Arabic/English substring search.
  ///
  /// Arabic alef variants and diacritics are normalized, so `القبلة`, `قبلة`
  /// and `qibla` all find the qibla formulas. An empty query returns all rows.
  List<Formula> search(String query) {
    final needle = _normalize(query);
    if (needle.isEmpty) return all;
    return List<Formula>.unmodifiable(
      _formulas.where(
        (formula) => <String>[
          formula.id,
          formula.nameAr,
          formula.nameEn,
          formula.field,
          formula.reference,
          formula.equation,
        ].any((value) => _normalize(value).contains(needle)),
      ),
    );
  }

  /// Plain-data JSON representation of all formulas.
  List<Map<String, dynamic>> toJson() => <Map<String, dynamic>>[
    for (final formula in _formulas) formula.toJson(),
  ];

  /// Executes a registered formula with validated numeric [inputs].
  ///
  /// Throws [ArgumentError] for an unknown id; individual formulas validate
  /// their own domain ranges.
  Map<String, num> evaluate(String id, Map<String, num> inputs) {
    final formula = byId(id);
    if (formula == null) {
      throw ArgumentError.value(id, 'id', 'Unknown formula id');
    }
    return formula.evaluate(inputs);
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll(RegExp(r'[\u0622\u0623\u0625\u0671]'), '\u0627')
      .replaceAll('\u0649', '\u064a')
      .trim();
}
