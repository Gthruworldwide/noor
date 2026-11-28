/// Verifies that the checked-in formula artefacts are generated and current.
library;

import 'dart:convert';
import 'dart:io';

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

File _artifact(String name) =>
    File('${Directory.current.path}${Platform.pathSeparator}$name');

/// Checks both generated files against the renderers in `lib/`.
void main() {
  test('FORMULAS.md and formulas.json match the renderers exactly', () {
    final markdown = _artifact('FORMULAS.md');
    final json = _artifact('formulas.json');
    expect(markdown.existsSync(), isTrue);
    expect(json.existsSync(), isTrue);
    expect(markdown.readAsStringSync(), renderFormulasMarkdown());
    expect(json.readAsStringSync(), renderFormulasJson());
    expect(
      jsonDecode(json.readAsStringSync()),
      FormulaRegistry.instance.toJson(),
    );
  });

  test('markdown is grouped by field with one table per formula', () {
    final markdown = _artifact('FORMULAS.md').readAsStringSync();
    expect(
      markdown,
      contains(
        '> ملف مولّد آليًا بواسطة `dart run maadelat:export`؛ لا تُحرّره يدويًا.',
      ),
    );
    for (final field in <String>['astronomy', 'egypt', 'islamic']) {
      expect(markdown, contains('## $field'));
    }
    for (final formula in FormulaRegistry.instance.all) {
      expect(markdown, contains('### `${formula.id}`'));
      expect(markdown, contains('| المعادلة | `${formula.equation}` |'));
    }
  });
}
