/// Fails when a `verified` formula has no test source referencing its id.
library;

import 'dart:io';

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

/// Reads every Dart test except this guard, so the guard cannot certify itself.
String _testSources() {
  final self = File.fromUri(Platform.script).path;
  final buffer = StringBuffer();
  for (final entity in Directory('test').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (entity.path == self) continue;
    buffer.writeln(entity.readAsStringSync());
  }
  return buffer.toString();
}

/// Enforces the verified-formula test-coverage contract.
void main() {
  test('every verified formula id appears in an independent test', () {
    final sources = _testSources();
    final missing = FormulaRegistry.instance.all
        .where(
          (formula) =>
              formula.status == FormulaStatus.verified &&
              !sources.contains(formula.id),
        )
        .map((formula) => formula.id)
        .toList();
    expect(
      missing,
      isEmpty,
      reason: 'Verified formulas without a test reference: $missing',
    );
  });

  test('verified formulas declare an error bound and a measured reference', () {
    final incomplete = FormulaRegistry.instance.all
        .where(
          (formula) =>
              formula.status == FormulaStatus.verified &&
              (formula.errorBound.isNaN ||
                  formula.errorBound.isInfinite ||
                  formula.errorBound < 0 ||
                  formula.validityRange.trim().isEmpty ||
                  formula.derivation.trim().isEmpty ||
                  formula.measuredError == null ||
                  formula.measuredError! > formula.errorBound),
        )
        .map(
          (formula) =>
              '${formula.id}: bound=${formula.errorBound}, '
              'measured=${formula.measuredError}',
        )
        .toList();
    expect(
      incomplete,
      isEmpty,
      reason: 'Verified formulas without complete error evidence: $incomplete',
    );
  });
}
