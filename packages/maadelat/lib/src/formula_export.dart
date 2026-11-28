/// Deterministic generators for `FORMULAS.md` and `formulas.json`.
///
/// These functions are the only source of the two generated files; the files
/// are never edited by hand. The console entry point is
/// `dart run maadelat:export`.
library;

import 'dart:convert';
import 'dart:io';

import 'formula.dart';
import 'registry.dart';

const String _generatedNotice =
    '> ملف مولّد آليًا بواسطة `dart run maadelat:export`؛ لا تُحرّره يدويًا.\n';

/// Renders the catalogue as stable, indented JSON ending in a newline.
String renderFormulasJson([FormulaRegistry? registry]) {
  final rows = (registry ?? FormulaRegistry.instance).toJson();
  return '${const JsonEncoder.withIndent('  ').convert(rows)}\n';
}

/// Renders the catalogue as Arabic-first Markdown grouped by field.
String renderFormulasMarkdown([FormulaRegistry? registry]) {
  final formulas = (registry ?? FormulaRegistry.instance).all;
  final fields = <String>{
    for (final formula in formulas) formula.field,
  }.toList()..sort();
  final buffer = StringBuffer()
    ..writeln('# سجل المعادلات — Maadelat')
    ..writeln()
    ..write(_generatedNotice)
    ..writeln()
    ..writeln('كل صف هنا ينفّذ دالة حتمية في `lib/`. المعادلات ذات الحالة')
    ..writeln('`experimental` نماذج موثّقة وليست حقائق رصدية.')
    ..writeln();

  for (final field in fields) {
    buffer
      ..writeln('## $field')
      ..writeln();
    final rows = formulas.where((formula) => formula.field == field).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    for (final formula in rows) {
      buffer
        ..writeln('### `${formula.id}`')
        ..writeln()
        ..writeln('| البند | القيمة |')
        ..writeln('|---|---|')
        ..writeln('| الاسم | ${formula.nameAr} / ${formula.nameEn} |')
        ..writeln('| المعادلة | `${formula.equation}` |')
        ..writeln(
          '| المدخلات | ${formula.inputs.map(_formatInput).join('؛ ')} |',
        )
        ..writeln(
          '| المخرجات | ${formula.outputs.map(_formatOutput).join('؛ ')} |',
        )
        ..writeln('| المرجع | ${formula.reference} |')
        ..writeln('| الدقة | ${formula.expectedAccuracy} |')
        ..writeln('| هامش الخطأ المعلن | ${_formatErrorBound(formula)} |')
        ..writeln('| المدى الصالح | ${formula.validityRange} |')
        ..writeln('| الطريقة | ${formula.method.name} / ${formula.kind.name} |')
        ..writeln('| الحالة | ${formula.status.name} |')
        ..writeln('| الاشتقاق | ${formula.derivation} |')
        ..writeln();
    }
  }
  // The per-formula spacer must not leave a blank line at end of file.
  return '${buffer.toString().trimRight()}\n';
}

/// Writes both generated files into [packageRoot] and returns their paths.
List<String> writeFormulaFiles(Directory packageRoot) {
  final markdown = File(
    '${packageRoot.path}${Platform.pathSeparator}FORMULAS.md',
  );
  final json = File(
    '${packageRoot.path}${Platform.pathSeparator}formulas.json',
  );
  markdown.writeAsStringSync(renderFormulasMarkdown());
  json.writeAsStringSync(renderFormulasJson());
  return <String>[markdown.path, json.path];
}

String _formatInput(FormulaInput input) =>
    '${input.nameAr}/${input.nameEn} (${input.unit}, ${input.range})';

String _formatOutput(FormulaOutput output) =>
    '${output.nameAr}/${output.nameEn} (${output.unit})';

/// Empirical rows always carry an explicit error margin, measured when known.
String _formatErrorBound(Formula formula) {
  final bound = '±${formula.errorBound} ${formula.errorBoundUnit}';
  final measured = formula.measuredError;
  if (formula.kind == FormulaKind.empirical) {
    return measured == null
        ? '$bound (نموذج تجريبي؛ قياس مستقل غير متاح)'
        : '$bound (المقيس $measured ${formula.errorBoundUnit})';
  }
  return measured == null
      ? bound
      : '$bound (المقيس $measured ${formula.errorBoundUnit})';
}
