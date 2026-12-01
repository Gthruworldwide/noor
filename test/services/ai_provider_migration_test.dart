import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:noor/core/api.dart';
import 'package:noor/core/constants.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/firebase_options.dart';
import 'package:noor/services/ai/ai_content_guard.dart';
import 'package:noor/services/ai/ai_prompts.dart';
import 'package:noor/services/ai/ai_provider.dart';
import 'package:noor/services/ai/worker_ai_provider.dart';
import 'package:noor/services/ai_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAiProvider implements AiProvider {
  _FakeAiProvider({this.configured = true});

  final bool configured;
  final List<String> questions = [];
  int askCount = 0;
  int refsCount = 0;

  @override
  String get id => 'fake';

  @override
  Future<bool> isConfigured() async => configured;

  @override
  Future<String> ask(String question) async {
    askCount++;
    questions.add(question);
    return 'إجابة عامة.';
  }

  @override
  Future<List<Map<String, dynamic>>> meaningRefs(String description) async {
    refsCount++;
    return const [
      {'type': 'ayah', 'value': '2:62'},
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('حارس محتوى الذكاء الاصطناعي', () {
    test('يطبّع السؤال بنفس نافذة Worker', () {
      expect(normalizeAiQuestion('  ما   حكم  الصوم؟ \n'), 'ما حكم الصوم؟');
      expect(() => normalizeAiQuestion('قصير'), throwsA(isA<MessageFailure>()));
      expect(
        () => normalizeAiQuestion('سؤال\u0000مسيء'),
        throwsA(isA<MessageFailure>()),
      );
    });

    test('يرفض إجابة تدّعي نصًا دينيًا أو مصدرًا', () {
      expect(
        () => validateAiAnswer('قال تعالى: إن الله مع الصابرين'),
        throwsA(isA<AiUnavailableFailure>()),
      );
      expect(
        () => validateAiAnswer('رواه البخاري عن أبي هريرة'),
        throwsA(isA<AiUnavailableFailure>()),
      );
      expect(
        validateAiAnswer('  معلومات عامة عن الصبر.  '),
        'معلومات عامة عن الصبر.',
      );
    });

    test('يقبل المراجع الصحيحة فقط بعد التحقق المحلي', () {
      final refs = sanitizeAiRefs({
        'refs': [
          {'type': 'ayah', 'value': '2:62'},
          {'type': 'ayah', 'value': '115:1'},
          {'type': 'ayah', 'value': '2:287'},
          {'type': 'hadith', 'book': 'bukhari', 'number': 1},
          {'type': 'hadith', 'book': 'unknown', 'number': 1},
          {'type': 'hadith', 'book': 'muslim', 'number': 0},
          {'type': 'other', 'value': '2:1'},
        ],
      });
      expect(refs, [
        {'type': 'ayah', 'value': '2:62'},
        {'type': 'hadith', 'book': 'bukhari', 'number': 1},
      ]);
    });

    test('يرفض JSON غير صالح أو غلافًا بلا refs', () {
      expect(
        () => parseAiRefs('not json'),
        throwsA(isA<AiUnavailableFailure>()),
      );
      expect(
        () => parseAiRefs('{"items":[]}'),
        throwsA(isA<AiUnavailableFailure>()),
      );
      expect(parseAiRefs('{"refs":[]}'), isEmpty);
    });

    test('مخطط refs يطابق حدود Worker', () {
      final properties =
          kRefsResponseJsonSchema['properties']! as Map<String, Object?>;
      final refs = properties['refs']! as Map<String, Object?>;
      expect(refs['maxItems'], kAiMaxRefs);
      expect(kRefsResponseJsonSchema['required'], ['refs']);
      // Gemini لا يقبل كل كلمات JSON Schema؛ Worker يحذف هذا الحقل أيضًا.
      expect(
        kRefsResponseJsonSchema.containsKey('additionalProperties'),
        isFalse,
      );
    });
  });

  group('prompts', () {
    test('تحتوي على قواعد منع تأليف النص الديني والفتوى الشخصية', () {
      expect(kAskSystemPrompt, contains('لا تخترع آية أو حديثًا'));
      expect(kAskSystemPrompt, contains('ليست فتوى'));
      expect(kAskSystemPrompt, contains('دار الإفتاء المصرية'));
      expect(kRefsSystemPrompt, contains('JSON فقط'));
      expect(kRefsSystemPrompt, contains('{"refs":[]}'));
    });

    test('تُلحق قائمة الأسماء العلمية كما في Worker', () {
      final prompt = buildAiSystemPrompt(kAskSystemPrompt);
      expect(prompt, contains(kAiProperNameRule));
      expect(prompt, contains('Al-Baqarah'));
    });
  });

  group('اختيار المزوّد والمهلة المحلية', () {
    test('الافتراضي هو Worker وFirebase غير مفعّل', () {
      expect(AppConstants.aiProvider, 'worker');
      expect(AppConstants.useFirebaseAi, isFalse);
    });

    test('يمنع الطلب المتكرر قبل انتهاء 3 ثوانٍ', () async {
      var now = DateTime(2026, 12, 1, 12);
      final fake = _FakeAiProvider();
      final service = AiService(
        provider: fake,
        clock: () => now,
        cooldown: const Duration(seconds: 3),
      );

      expect(await service.ask('ما حكم الصوم؟'), 'إجابة عامة.');
      expect(
        () => service.ask('ما حكم الصلاة؟'),
        throwsA(isA<MessageFailure>()),
      );
      now = now.add(const Duration(seconds: 3));
      expect(await service.ask('ما حكم الصلاة؟'), 'إجابة عامة.');
      expect(fake.askCount, 2);
    });

    test('الفلك يظل على Worker حتى مع مزوّد نصي مختلف', () async {
      final fake = _FakeAiProvider(configured: false);
      var requested = 0;
      final client = MockClient((request) async {
        requested++;
        return http.Response(
          jsonEncode(<String, Object?>{
            'mode': 'astronomy',
            'results': <Object?>[],
            'explanation': 'شرح تعليمي.',
            'toolCallCount': 0,
            'disclaimer': AppConstants.astronomyDisclaimer,
          }),
          200,
          headers: const {'content-type': 'application/json'},
        );
      });
      SharedPreferences.setMockInitialValues({
        'ai_endpoint': 'https://example.test/ask',
      });
      final service = AiService(
        api: ApiClient(client: client),
        provider: fake,
        cooldown: Duration.zero,
      );

      final result = await service.askAstronomy('ما معنى الاقتران؟');
      expect(result.explanation, 'شرح تعليمي.');
      expect(requested, 1);
      expect(fake.askCount, 0);
    });
  });

  group('إعداد Firebase', () {
    test('لا يُعدّ مضبوطًا دون قيم --dart-define', () {
      // لا قيم Firebase في بيئة الاختبار؛ يجب ألا يُفعَّل المسار تلقائيًا.
      expect(DefaultFirebaseOptions.isConfigured, isFalse);
    });

    test('الخدمة الافتراضية تستخدم Worker وليس Firebase', () {
      expect(AiService().providerId, 'worker');
    });
  });

  group('Worker provider', () {
    test('يرفض إجابة النموذج التي تدّعي مصدرًا دينيًا', () async {
      SharedPreferences.setMockInitialValues({
        'ai_endpoint': 'https://example.test/ask',
      });
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'answer': 'قال رسول الله: من قال لا إله إلا الله دخل الجنة',
          }),
          200,
          headers: const {'content-type': 'application/json'},
        ),
      );
      final provider = WorkerAiProvider(api: ApiClient(client: client));

      expect(
        () => provider.ask('ما فضل التوحيد؟'),
        throwsA(isA<AiUnavailableFailure>()),
      );
    });

    test('يصفي refs القادمة من Worker قبل إرجاعها', () async {
      SharedPreferences.setMockInitialValues({
        'ai_endpoint': 'https://example.test/ask',
      });
      String? sentQuestion;
      final client = MockClient((request) async {
        sentQuestion =
            (jsonDecode(request.body) as Map<String, dynamic>)['question']
                as String?;
        return http.Response(
          jsonEncode({
            'refs': [
              {'type': 'ayah', 'value': '2:62'},
              {'type': 'hadith', 'book': 'bukhari', 'number': 1},
              {'type': 'ayah', 'value': '999:1'},
            ],
          }),
          200,
          headers: const {'content-type': 'application/json'},
        );
      });
      final service = AiService(
        api: ApiClient(client: client),
        provider: WorkerAiProvider(api: ApiClient(client: client)),
        cooldown: Duration.zero,
      );

      // الخدمة لا تكرر بادئة البحث داخل الطلب المرسل إلى Worker.
      expect(await service.meaningRefs('الذين آمنوا'), [
        {'type': 'ayah', 'value': '2:62'},
        {'type': 'hadith', 'book': 'bukhari', 'number': 1},
      ]);
      expect(sentQuestion, 'ابحث عن: الذين آمنوا');
    });
  });
}
