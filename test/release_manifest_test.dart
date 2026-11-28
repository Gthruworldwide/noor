import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('main Android manifest declares required network permissions', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml');
    expect(manifest.existsSync(), isTrue, reason: 'main manifest is required');
    final text = manifest.readAsStringSync();
    expect(text, contains('android.permission.INTERNET'));
    expect(text, contains('android.permission.ACCESS_NETWORK_STATE'));
    expect(text.contains('usesCleartextTraffic="true"'), isFalse);
  });

  test('no runtime Dart source uses plain HTTP URLs', () {
    final offenders = <String>[];
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      if (RegExp(r'''['"]http://''').hasMatch(file.readAsStringSync())) {
        offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty);
  });
}
