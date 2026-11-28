/// Dev-time approval gate for model-proposed approximations.
///
/// Reads `dev/proposals/*.json`, validates each proposal against the pure-Dart
/// high-accuracy reference on fit and disjoint holdout grids, then rewrites
/// `tool/review_report.json` and `lib/src/approved_proposals.dart`.
///
/// Runtime code never reads proposal files: it only imports the generated
/// approval constants. With `--check` the gate verifies that both generated
/// files are current without changing them.
library;

import 'dart:io';

import 'package:maadelat/src/proposal_review.dart';

void main(List<String> arguments) {
  final packageRoot = File.fromUri(Platform.script).parent.parent;
  final separator = Platform.pathSeparator;
  final proposals = readProposals(
    Directory('${packageRoot.path}${separator}dev${separator}proposals'),
  );
  final verdicts = <ProposalVerdict>[
    for (final proposal in proposals) reviewProposal(proposal),
  ];
  final report = File(
    '${packageRoot.path}${separator}tool${separator}review_report.json',
  );
  final approvals = File(
    '${packageRoot.path}${separator}lib${separator}src${separator}approved_proposals.dart',
  );

  if (arguments.contains('--check')) {
    if (!report.existsSync() ||
        !approvals.existsSync() ||
        report.readAsStringSync() != renderReviewReport(verdicts) ||
        approvals.readAsStringSync() != renderApprovedProposals(verdicts)) {
      stderr.writeln('Proposal review artefacts are missing or out of date.');
      exitCode = 3;
      return;
    }
    stdout.writeln('Proposal review artefacts are current.');
    return;
  }

  report.parent.createSync(recursive: true);
  report.writeAsStringSync(renderReviewReport(verdicts));
  approvals.writeAsStringSync(renderApprovedProposals(verdicts));
  for (final verdict in verdicts) {
    stdout.writeln(
      '${verdict.id}: ${verdict.accepted ? 'verified' : 'experimental'} '
      '(fit ${verdict.maxFitError} rad, holdout ${verdict.maxHoldoutError} rad)',
    );
  }
}
