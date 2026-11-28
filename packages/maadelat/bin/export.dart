/// Console entry point for `dart run maadelat:export`.
///
/// With `--check`, verifies that the checked-in generated files are current
/// without modifying them; this is used by the package tests.
library;

import 'dart:io';

import 'package:maadelat/src/formula_export.dart';

void main(List<String> arguments) {
  final packageRoot = File.fromUri(Platform.script).parent.parent;
  final markdown = File(
    '${packageRoot.path}${Platform.pathSeparator}FORMULAS.md',
  );
  final json = File(
    '${packageRoot.path}${Platform.pathSeparator}formulas.json',
  );

  if (arguments.contains('--check')) {
    if (!markdown.existsSync() ||
        !json.existsSync() ||
        markdown.readAsStringSync() != renderFormulasMarkdown() ||
        json.readAsStringSync() != renderFormulasJson()) {
      stderr.writeln('Generated formula files are missing or out of date.');
      exitCode = 3;
      return;
    }
    stdout.writeln('FORMULAS.md and formulas.json are current.');
    return;
  }

  for (final path in writeFormulaFiles(packageRoot)) {
    stdout.writeln('Wrote $path');
  }
}
