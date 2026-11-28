/// عقد عميل الذكاء الاصطناعي: رسائل ثابتة، معرّف عشوائي، بلا أسرار في التطبيق.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:noor/core/api.dart';
import 'package:noor/core/constants.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/core/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const endpoint = 'https://example.test/ask';

  Future<AppFailure> failureFor(http.Response response) async {
    final client = ApiClient(client: MockClient((_) async => response));
    try {
      await client.aiRequest(endpoint: endpoint, question: 'ما حكم الصوم؟');
      throw StateError('Expected a failure');
    } on AppFailure catch (failure) {
      return failure;
    }
  }

  test('503 AI_UNAVAILABLE shows the exact fixed message', () async {
    final failure = await failureFor(
      http.Response(
        jsonEncode(<String, String>{'code': 'AI_UNAVAILABLE'}),
        503,
        headers: <String, String>{'content-type': 'application/json'},
      ),
    );
    expect(failure, isA<AiUnavailableFailure>());
    expect(
      failure.message,
      'ميزة الذكاء الاصطناعي غير متاحة الآن، حاول لاحقًا',
    );
  });

  test('503 AI_NOT_CONFIGURED maps to the server-side setup failure', () async {
    final failure = await failureFor(
      http.Response(
        jsonEncode(<String, String>{'code': 'AI_NOT_CONFIGURED'}),
        503,
        headers: <String, String>{'content-type': 'application/json'},
      ),
    );
    expect(failure, isA<AiNotConfiguredFailure>());
  });

  test('a generic 503 keeps the local endpoint setup hint', () async {
    final failure = await failureFor(http.Response('', 503));
    expect(failure, isA<MissingEndpointFailure>());
  });

  test(
    'a random local device id is accepted, persisted and sent only as a header',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final id = await AppPrefs.aiDeviceId();
      expect(RegExp(r'^[A-Za-z0-9_-]{16,64}$').hasMatch(id), isTrue);
      expect(await AppPrefs.aiDeviceId(), id);

      String? sentId;
      final client = ApiClient(
        client: MockClient((request) async {
          sentId = request.headers['X-Device-ID'];
          return http.Response(
            jsonEncode(<String, String>{'answer': 'إجابة عامة.'}),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }),
      );
      final data = await client.aiRequest(
        endpoint: endpoint,
        question: 'ما حكم الصوم؟',
        deviceId: id,
      );
      expect(data['answer'], 'إجابة عامة.');
      expect(sentId, id);
    },
  );

  test('the privacy notice and pinned model are documented in the app', () {
    expect(
      AppConstants.aiPrivacyNotice,
      'أسئلتك في ميزة الذكاء الاصطناعي تُرسل إلى مزوّد خارجي (Google أو Cloudflare) لمعالجتها',
    );
    expect(AppConstants.aiModel, 'gemini-3.5-flash-lite');
  });
}
