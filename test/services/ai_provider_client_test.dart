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
import 'package:noor/services/ai_service.dart';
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

  test(
    'a generic 503 is a server availability issue, not a missing endpoint',
    () async {
      final failure = await failureFor(http.Response('', 503));
      expect(failure, isA<AiServiceUnavailableFailure>());
      expect(failure, isNot(isA<MissingEndpointFailure>()));
    },
  );

  test(
    '503 rate-limit infrastructure failures are classified separately',
    () async {
      final failure = await failureFor(
        http.Response(
          jsonEncode(<String, String>{'code': 'AI_RATE_LIMIT_UNAVAILABLE'}),
          503,
          headers: <String, String>{'content-type': 'application/json'},
        ),
      );
      expect(failure, isA<AiRateLimitServiceFailure>());
    },
  );

  test(
    '503 unavailable astronomical references have their own failure',
    () async {
      final failure = await failureFor(
        http.Response(
          jsonEncode(<String, String>{'code': 'AI_REFERENCES_NOT_CONFIGURED'}),
          503,
          headers: <String, String>{'content-type': 'application/json'},
        ),
      );
      expect(failure, isA<AiReferencesNotConfiguredFailure>());
    },
  );

  test('404 identifies a wrong Worker route', () async {
    final failure = await failureFor(http.Response('', 404));
    expect(failure, isA<AiEndpointNotFoundFailure>());
  });

  test('405 identifies an outdated Worker without the health method', () async {
    final failure = await failureFor(http.Response('', 405));
    expect(failure, isA<AiEndpointNotFoundFailure>());
  });

  test('403 identifies a Worker access policy failure', () async {
    final failure = await failureFor(http.Response('', 403));
    expect(failure, isA<AiAccessDeniedFailure>());
  });

  test('429 identifies a rate limit response', () async {
    final failure = await failureFor(http.Response('', 429));
    expect(failure, isA<AiRateLimitedFailure>());
  });

  test('502 identifies an upstream gateway failure', () async {
    final failure = await failureFor(
      http.Response(
        jsonEncode(<String, String>{'code': 'AI_GATEWAY_ERROR'}),
        502,
        headers: <String, String>{'content-type': 'application/json'},
      ),
    );
    expect(failure, isA<AiGatewayFailure>());
  });

  test(
    'empty endpoint is the only case reported as missing endpoint',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = AiService();
      await expectLater(
        service.ask('ما حكم الصوم؟'),
        throwsA(isA<MissingEndpointFailure>()),
      );
    },
  );

  test('non-HTTPS endpoint is rejected before a request is sent', () async {
    final client = ApiClient(
      client: MockClient((_) async {
        fail('No network request should be sent for an invalid endpoint');
      }),
    );
    await expectLater(
      client.aiRequest(
        endpoint: 'http://example.test/ask',
        question: 'ما حكم الصوم؟',
      ),
      throwsA(isA<InvalidAiEndpointFailure>()),
    );
  });

  test(
    'health check replaces the ask path with health and sends GET',
    () async {
      final client = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/health');
          return http.Response(
            jsonEncode(<String, String>{'status': 'ready'}),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }),
      );
      await client.aiHealthCheck(endpoint: 'https://example.test/api/ask');
    },
  );

  test(
    'health check distinguishes a deployed Worker without a provider',
    () async {
      final client = ApiClient(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(<String, String>{'code': 'AI_NOT_CONFIGURED'}),
            503,
            headers: <String, String>{'content-type': 'application/json'},
          ),
        ),
      );
      await expectLater(
        client.aiHealthCheck(endpoint: endpoint),
        throwsA(isA<AiNotConfiguredFailure>()),
      );
    },
  );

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
