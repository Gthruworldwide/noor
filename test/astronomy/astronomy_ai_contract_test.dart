/// عقد السؤال الفلكي: الأرقام من جدول الأدوات فقط، والتنبيه من التطبيق.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:noor/astronomy/data/astronomy_ai_result.dart';
import 'package:noor/astronomy/data/astronomy_ai_sanitizer.dart';
import 'package:noor/core/constants.dart';
import 'package:noor/core/api.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/services/ai_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _row({
  required String id,
  required Map<String, dynamic> raw,
  Map<String, dynamic> params = const <String, dynamic>{},
}) => <String, dynamic>{
  'callId': id,
  'tool': 'angular_separation',
  'params': params,
  'raw': raw,
  'reference': <String, dynamic>{
    'topic': 'angular-separation',
    'title': 'البعد الزاوي',
    'source': 'Astronomy Engine',
    'url': 'https://github.com/cosinekitty/astronomy#readme',
  },
};

Map<String, dynamic> _response({
  required String explanation,
  required List<Map<String, dynamic>> rows,
}) => <String, dynamic>{
  'mode': 'astronomy',
  'results': rows,
  'explanation': explanation,
  'toolCallCount': rows.length,
  'disclaimer': 'يجب ألا يُقرأ هذا الحقل من الخادم',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('قائمة الأدوات المقبولة تغطي كل معادلة مولّدة في maadelat', () {
    final catalog = File('packages/maadelat/formulas.json');
    expect(
      catalog.existsSync(),
      isTrue,
      reason: 'generated formula catalogue must be readable from the repo root',
    );
    final rows = jsonDecode(catalog.readAsStringSync()) as List<dynamic>;
    final verified = rows
        .map((row) => row as Map<String, dynamic>)
        .where((row) => row['status'] == 'verified')
        .map((row) => row['id'] as String)
        .map((id) => 'formula_${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}')
        .toSet();
    final experimental = rows
        .map((row) => row as Map<String, dynamic>)
        .where((row) => row['status'] == 'experimental')
        .map((row) => row['id'] as String)
        .map((id) => 'formula_${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}')
        .toSet();
    expect(verified, hasLength(10));
    expect(experimental, hasLength(3));
    expect(kAstronomyToolNames, containsAll(verified));
    for (final tool in experimental) {
      expect(kAstronomyToolNames, isNot(contains(tool)));
    }
    expect(kAstronomyToolNames, hasLength(25));
  });

  group('sanitizeAstronomyExplanation', () {
    test('يبقي الجمل المطابقة للأرقام والتواريخ ويحذف ما عداها', () {
      final result = sanitizeAstronomyExplanation(
        'البعد ٩٠° في 2027-03-10. القيمة 45 درجة. لا أرقام هنا.',
        [
          _row(
            id: 'a',
            raw: <String, dynamic>{
              'separationDeg': 90.0,
              'utc': '2027-03-10T00:00:00Z',
            },
          ),
        ],
      );
      expect(result.text, contains('البعد 90° في 2027-03-10.'));
      expect(result.text, contains('لا أرقام هنا.'));
      expect(result.text, isNot(contains('45')));
      expect(result.removedSentences, 1);
      expect(result.wasModified, isTrue);
      expect(kAstroSanitizerWarning, contains('حذف'));
    });

    test('لا يجيز رقمًا جاء من المعاملات أو من نص المرجع', () {
      final fromParams = sanitizeAstronomyExplanation('الزاوية 90 درجة.', [
        _row(
          id: 'a',
          raw: <String, dynamic>{'utc': '2027-03-10T00:00:00Z'},
          params: <String, dynamic>{'target': 90},
        ),
      ]);
      expect(fromParams.text, isEmpty);
      expect(fromParams.removedSentences, 1);

      final fromReferenceText = sanitizeAstronomyExplanation(
        'الزاوية 90 درجة.',
        [
          _row(id: 'b', raw: <String, dynamic>{'text': 'المعادلة 90 درجة'}),
        ],
      );
      expect(fromReferenceText.text, isEmpty);
    });
  });

  group('AstronomyAiResult.fromJson', () {
    test('يقبل الأعمدة المعروفة ويرفض الأرقام غير المطابقة', () {
      final result = AstronomyAiResult.fromJson(
        _response(
          explanation: 'البعد 90 درجة. الرقم 12 مختلق.',
          rows: [
            _row(
              id: 'a',
              raw: <String, dynamic>{
                'separationDeg': 90.0,
                'utc': '2027-03-10T00:00:00Z',
              },
            ),
          ],
        ),
      );
      expect(result.rows, hasLength(1));
      expect(result.rows.single.tool, 'angular_separation');
      expect(result.safeExplanation, contains('البعد 90 درجة.'));
      expect(result.safeExplanation, isNot(contains('12')));
      expect(result.hadUnverifiedNumbers, isTrue);
      expect(result.disclaimerAr, AppConstants.astronomyDisclaimer);
      expect(result.disclaimerAr, 'معلومات فلكية تعليمية، وليست تنبؤًا');
    });

    test('يرفض الأداة غير المسموحة والتكرار وأكثر من 8 صفوف', () {
      expect(
        () => AstronomyAiResult.fromJson(
          _response(
            explanation: '',
            rows: [
              _row(id: 'a', raw: const <String, dynamic>{})
                ..['tool'] = 'unknown_tool',
            ],
          ),
        ),
        throwsA(isA<ParseFailure>()),
      );
      expect(
        () => AstronomyAiResult.fromJson(
          _response(
            explanation: '',
            rows: [
              _row(id: 'a', raw: const <String, dynamic>{}),
              _row(id: 'a', raw: const <String, dynamic>{}),
            ],
          ),
        ),
        throwsA(isA<ParseFailure>()),
      );
      expect(
        () => AstronomyAiResult.fromJson(
          _response(
            explanation: '',
            rows: [
              for (var i = 0; i < 9; i++)
                _row(id: 'c$i', raw: const <String, dynamic>{}),
            ],
          ),
        ),
        throwsA(isA<ParseFailure>()),
      );
    });

    test('يرفض رابط مصدر غير HTTPS', () {
      final row = _row(id: 'a', raw: const <String, dynamic>{});
      (row['reference'] as Map<String, dynamic>)['url'] = 'http://example.com';
      expect(
        () =>
            AstronomyAiResult.fromJson(_response(explanation: '', rows: [row])),
        throwsA(isA<ParseFailure>()),
      );
    });

    test('يقرأ هامش الخطأ التجريبي من بيانات المرجع', () {
      final row = _row(id: 'a', raw: const <String, dynamic>{});
      (row['reference'] as Map<String, dynamic>)['errorMargin'] = '±2 day';
      final result = AstronomyAiResult.fromJson(
        _response(explanation: '', rows: [row]),
      );
      expect(result.rows.single.reference.errorMargin, '±2 day');
      expect(result.rows.single.toJson()['reference']['errorMargin'], '±2 day');
    });
  });

  group('AiService astronomy request', () {
    test('يرسل mode=astronomy ويبني النتيجة من جدول الأدوات', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'ai_endpoint': 'https://example.test/ask',
      });
      String? sentBody;
      final client = MockClient((request) async {
        sentBody = request.body;
        return http.Response(
          jsonEncode(
            _response(
              explanation: 'الاقتران عند 0 درجة. الرقم 77 غير موثق.',
              rows: [
                _row(
                  id: 'a',
                  raw: const <String, dynamic>{'signedDifferenceDeg': 0.0},
                ),
              ],
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final result = await AiService(api: ApiClient(client: client))
          .askAstronomy('ما المعنى الفيزيائي للاقتران؟');
      final sent = jsonDecode(sentBody!) as Map<String, dynamic>;
      expect(sent['mode'], 'astronomy');
      expect(result.rows.single.raw['signedDifferenceDeg'], 0.0);
      expect(result.safeExplanation, contains('الاقتران عند 0 درجة.'));
      expect(result.safeExplanation, isNot(contains('77')));
      expect(result.disclaimerAr, AppConstants.astronomyDisclaimer);
    });
  });
}
