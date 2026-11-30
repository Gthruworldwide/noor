/// عقد تثبيت نموذج Gemini: لا ينحرف الاسم بين التطبيق والخادم الوسيط.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/constants.dart';

void main() {
  const pinned = 'gemini-3.5-flash-lite';

  test(
    'the app, Worker source and Worker config pin the same Gemini model',
    () {
      expect(AppConstants.aiModel, pinned);

      final env = File('server/cloudflare-worker/src/env.ts')
          .readAsStringSync();
      expect(
        env,
        contains("export const GEMINI_MODEL = '$pinned';"),
        reason: 'src/env.ts must pin the same model documented in the app.',
      );

      final wrangler = File('server/cloudflare-worker/wrangler.toml')
          .readAsStringSync();
      expect(
        wrangler,
        contains('GEMINI_MODEL = "$pinned"'),
        reason: 'wrangler.toml must not override the pin with an older model.',
      );
    },
  );
}
