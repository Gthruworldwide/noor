/// Dev-time approval gate tests: holdout validation and generated approvals.
library;

import 'dart:convert';
import 'dart:io';

import 'package:maadelat/maadelat.dart';
import 'package:maadelat/src/approved_proposals.dart';
import 'package:maadelat/src/proposal_review.dart';
import 'package:test/test.dart';

FormulaProposal _proposal({
  required String id,
  required double bound,
  required String range,
  List<double> coefficients = kKeplerSeriesCoefficients,
  String kind = 'keplerSeries4',
}) {
  return FormulaProposal(
    id: id,
    kind: kind,
    declaredErrorBound: bound,
    validityRange: range,
    derivation: 'Test proposal',
    coefficients: coefficients,
  );
}

void main() {
  group('proposal review', () {
    test('accepts a proposal whose holdout error is under the bound', () {
      final verdict = reviewProposal(
        _proposal(
          id: 'astronomy.kepler_series_approx',
          bound: 0.005,
          range: 'mean anomaly -pi..pi rad; eccentricity 0..0.3',
        ),
      );
      expect(verdict.accepted, isTrue);
      expect(verdict.maxFitError, lessThan(0.005));
      expect(verdict.maxHoldoutError, lessThan(0.005));
      expect(verdict.referenceCases, greaterThan(1000));
      expect(verdict.maxMeasuredError, lessThanOrEqualTo(0.005));
    });

    test('rejects a proposal whose holdout error exceeds the bound', () {
      final verdict = reviewProposal(
        _proposal(
          id: 'astronomy.rejected',
          bound: 0.001,
          range: 'mean anomaly -pi..pi rad; eccentricity 0..0.3',
        ),
      );
      expect(verdict.accepted, isFalse);
      expect(verdict.maxHoldoutError, greaterThan(0.001));
      expect(verdict.toJson()['status'], 'experimental');
    });

    test('rejects unsupported kinds and malformed domains', () {
      final wrongKind = reviewProposal(
        _proposal(
          id: 'astronomy.other',
          bound: 1,
          range: 'mean anomaly -pi..pi rad; eccentricity 0..0.3',
          kind: 'invented',
        ),
      );
      expect(wrongKind.accepted, isFalse);
      expect(wrongKind.reason, contains('Unsupported'));

      final wrongDomain = reviewProposal(
        _proposal(id: 'astronomy.other', bound: 1, range: 'anything goes'),
      );
      expect(wrongDomain.accepted, isFalse);
      expect(wrongDomain.reason, contains('validityRange'));
    });

    test('parses a dev proposal file and rejects malformed JSON metadata', () {
      final file = File('dev/proposals/kepler_series4.json');
      expect(file.existsSync(), isTrue);
      final parsed = FormulaProposal.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
      expect(parsed.id, 'astronomy.kepler_series_approx');
      expect(parsed.coefficients, kKeplerSeriesCoefficients);
      expect(
        () => FormulaProposal.fromJson(<String, dynamic>{
          'id': 'x',
          'kind': 'keplerSeries4',
          'declaredErrorBound': 0,
          'validityRange': 'r',
          'derivation': 'd',
          'coefficients': <double>[1, 2, 3, 4],
        }),
        throwsFormatException,
      );
    });
  });

  group('generated approvals', () {
    final directory = Directory('dev/proposals');
    final proposals = readProposals(directory);
    final verdicts = <ProposalVerdict>[
      for (final proposal in proposals) reviewProposal(proposal),
    ];

    test('checked-in approvals and report match the dev proposals', () {
      expect(proposals, isNotEmpty);
      final report = File('tool/review_report.json');
      final approvals = File('lib/src/approved_proposals.dart');
      expect(report.existsSync(), isTrue);
      expect(approvals.existsSync(), isTrue);
      expect(report.readAsStringSync(), renderReviewReport(verdicts));
      expect(approvals.readAsStringSync(), renderApprovedProposals(verdicts));
      final rows = jsonDecode(report.readAsStringSync()) as List<dynamic>;
      for (final row in rows) {
        final record = row as Map<String, dynamic>;
        expect(record.containsKey('maxMeasuredError'), isTrue);
        expect(record['reason'], isNotEmpty);
      }
    });

    test('only approved proposals can promote a formula to verified', () {
      for (final verdict in verdicts) {
        final formula = FormulaRegistry.instance.byId(verdict.id);
        expect(formula, isNotNull);
        expect(formula!.status == FormulaStatus.verified, verdict.accepted);
        if (verdict.accepted) {
          expect(formula.measuredError, isNotNull);
          expect(formula.measuredError, lessThanOrEqualTo(formula.errorBound));
          expect(formula.derivation, contains('measured'));
        }
      }
      final experimental = FormulaRegistry.instance.all
          .where((f) => f.status == FormulaStatus.experimental)
          .map((f) => f.id)
          .toList();
      for (final id in experimental) {
        expect(kApprovedProposalIds.contains(id), isFalse);
      }
    });
  });
}
