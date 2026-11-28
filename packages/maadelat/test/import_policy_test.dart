/// Guards the public-only astronomia import contract in `lib/`.
library;

import 'dart:io';

import 'package:test/test.dart';

final RegExp _astronomiaImport = RegExp(
  r'package:astronomia/([A-Za-z0-9_./]+)\.dart',
);

/// Scans package sources for forbidden private astronomia imports.
void main() {
  test('lib never imports astronomia/src or a private entry point', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      if (source.contains('package:astronomia/src/')) {
        offenders.add('${entity.path}: private src import');
      }
      for (final match in _astronomiaImport.allMatches(source)) {
        final module = match.group(1)!;
        if (module.contains('/')) {
          offenders.add('${entity.path}: nested module $module');
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
