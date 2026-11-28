/// Dev-time validation of model-proposed approximations.
///
/// A proposal is plain data: a fixed set of coefficients for the documented
/// Kepler eccentricity series. The reviewer compares it with the high-accuracy
/// pure-Dart root solver on a fit grid and a disjoint holdout grid. Runtime
/// code never reads proposal files; only the generated approval constants in
/// `approved_proposals.dart` can promote a formula to `verified`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'numerics/kepler.dart';
import 'numerics/kepler_series.dart';

/// One parsed dev-time proposal file.
class FormulaProposal {
  /// Creates a proposal.
  const FormulaProposal({
    required this.id,
    required this.kind,
    required this.declaredErrorBound,
    required this.validityRange,
    required this.derivation,
    required this.coefficients,
  });

  /// Target formula id, which must already exist in the registry.
  final String id;

  /// Proposal kind; only `keplerSeries4` is currently supported.
  final String kind;

  /// Maximum absolute error claimed by the proposer.
  final double declaredErrorBound;

  /// Domain on which the claim is made.
  final String validityRange;

  /// Plain-language derivation recorded in generated documentation.
  final String derivation;

  /// Series coefficients.
  final List<double> coefficients;

  /// Parses a proposal from decoded JSON.
  factory FormulaProposal.fromJson(Map<String, dynamic> json) {
    final rawCoefficients = json['coefficients'];
    if (rawCoefficients is! List || rawCoefficients.length != 4) {
      throw FormatException('Proposal needs four coefficients');
    }
    final bound = json['declaredErrorBound'];
    if (bound is! num || bound <= 0) {
      throw FormatException('Proposal needs a positive declaredErrorBound');
    }
    return FormulaProposal(
      id: _string(json, 'id'),
      kind: _string(json, 'kind'),
      declaredErrorBound: bound.toDouble(),
      validityRange: _string(json, 'validityRange'),
      derivation: _string(json, 'derivation'),
      coefficients: <double>[
        for (final value in rawCoefficients)
          value is num
              ? value.toDouble()
              : throw const FormatException('Bad coefficient'),
      ],
    );
  }

  static String _string(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Proposal field $key must be a non-empty string');
    }
    return value;
  }
}

/// Result of comparing a proposal with the high-accuracy reference.
class ProposalVerdict {
  /// Creates a verdict.
  const ProposalVerdict({
    required this.id,
    required this.accepted,
    required this.maxFitError,
    required this.maxHoldoutError,
    required this.referenceCases,
    required this.reason,
  });

  /// Proposal id.
  final String id;

  /// Whether the measured error is below the declared bound.
  final bool accepted;

  /// Largest error on the fit grid.
  final double maxFitError;

  /// Largest error on the disjoint holdout grid.
  final double maxHoldoutError;

  /// Total reference evaluations.
  final int referenceCases;

  /// Human-readable decision reason.
  final String reason;

  /// Maximum measured error across both grids.
  double get maxMeasuredError =>
      maxFitError > maxHoldoutError ? maxFitError : maxHoldoutError;

  /// Plain-data representation for `tool/review_report.json`.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'status': accepted ? 'verified' : 'experimental',
    'maxFitError': maxFitError,
    'maxHoldoutError': maxHoldoutError,
    'maxMeasuredError': maxMeasuredError,
    'referenceCases': referenceCases,
    'reason': reason,
  };
}

/// Reviews one proposal against the deterministic Kepler reference solver.
ProposalVerdict reviewProposal(FormulaProposal proposal) {
  if (proposal.kind != 'keplerSeries4') {
    return ProposalVerdict(
      id: proposal.id,
      accepted: false,
      maxFitError: double.infinity,
      maxHoldoutError: double.infinity,
      referenceCases: 0,
      reason: 'Unsupported proposal kind: ${proposal.kind}',
    );
  }

  final domain = RegExp(r'eccentricity\s+0(?:\.0+)?\.\.([0-9]+(?:\.[0-9]+)?)')
      .firstMatch(proposal.validityRange);
  if (domain == null) {
    return ProposalVerdict(
      id: proposal.id,
      accepted: false,
      maxFitError: double.infinity,
      maxHoldoutError: double.infinity,
      referenceCases: 0,
      reason: 'validityRange must state eccentricity 0..max',
    );
  }
  final maxE = double.tryParse(domain.group(1)!);
  if (maxE == null || maxE <= 0 || maxE > 0.6) {
    return ProposalVerdict(
      id: proposal.id,
      accepted: false,
      maxFitError: double.infinity,
      maxHoldoutError: double.infinity,
      referenceCases: 0,
      reason: 'Declared eccentricity domain is outside 0..0.6',
    );
  }

  ({double maxError, int cases}) maximum({required bool holdout}) {
    var maxError = 0.0;
    var cases = 0;
    for (var ei = 0; ei < 19; ei++) {
      final e = holdout ? (ei + 0.5) * maxE / 19 : ei * maxE / 19;
      for (var mi = 0; mi < 40; mi++) {
        final mean =
            -math.pi +
            (holdout ? 0.5 : 0.0) * (2 * math.pi / 40) +
            mi * (2 * math.pi / 40);
        if (mean > math.pi) continue;
        final reference = keplerEccentricAnomaly(
          meanAnomalyRad: mean,
          eccentricity: e,
        );
        final estimate = keplerSeriesEstimate(
          meanAnomalyRad: mean,
          eccentricity: e,
          coefficients: proposal.coefficients,
        );
        final error = (estimate - reference.eccentricAnomalyRad).abs();
        if (error > maxError) maxError = error;
        cases++;
      }
    }
    return (maxError: maxError, cases: cases);
  }

  final fit = maximum(holdout: false);
  final holdout = maximum(holdout: true);
  final worst = fit.maxError > holdout.maxError
      ? fit.maxError
      : holdout.maxError;
  final accepted = worst <= proposal.declaredErrorBound;
  return ProposalVerdict(
    id: proposal.id,
    accepted: accepted,
    maxFitError: fit.maxError,
    maxHoldoutError: holdout.maxError,
    referenceCases: fit.cases + holdout.cases,
    reason: accepted
        ? 'Holdout+fit maximum $worst rad <= declared ${proposal.declaredErrorBound} rad.'
        : 'Holdout+fit maximum $worst rad exceeds declared ${proposal.declaredErrorBound} rad.',
  );
}

/// Renders the deterministic review report.
String renderReviewReport(List<ProposalVerdict> verdicts) {
  final rows = <Map<String, dynamic>>[
    for (final verdict in verdicts) verdict.toJson(),
  ];
  return '${const JsonEncoder.withIndent('  ').convert(rows)}\n';
}

/// Renders the generated approval constants consumed by [FormulaRegistry].
String renderApprovedProposals(List<ProposalVerdict> verdicts) {
  final approved = verdicts.where((verdict) => verdict.accepted).toList();
  final buffer = StringBuffer()
    ..writeln(
      '// Generated by `dart run maadelat:review_proposals`; do not edit.',
    )
    ..writeln('// Dev-only approval gate: never written by app or Worker code.')
    ..writeln()
    ..writeln('/// Ids whose proposals passed fit and holdout review.')
    ..writeln('const Set<String> kApprovedProposalIds = <String>{')
    ..writeln(approved.map((v) => "  '${v.id}',").join('\n'))
    ..writeln('};')
    ..writeln()
    ..writeln(
      '/// Measured maximum error in radians for each approved proposal.',
    )
    ..writeln(
      'const Map<String, double> kApprovedProposalMeasuredErrors = '
      '<String, double>{',
    )
    ..writeln(
      approved.map((v) => "  '${v.id}': ${v.maxMeasuredError},").join('\n'),
    )
    ..writeln('};');
  return buffer.toString();
}

/// Reads and parses every proposal JSON file in [directory].
List<FormulaProposal> readProposals(Directory directory) {
  if (!directory.existsSync()) return <FormulaProposal>[];
  final files =
      directory
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return <FormulaProposal>[
    for (final file in files)
      FormulaProposal.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      ),
  ];
}
