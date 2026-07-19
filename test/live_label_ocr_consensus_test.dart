import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const completeLabel =
      'Ingredients: water, salt, sunflower oil\n'
      'Nutrition information: per 100 g';

  test('emits a proof only after clean multi-frame stable label text', () {
    final consensus = LiveLabelOcrConsensus(
      sessionId: 'test-session',
      now: () => DateTime.utc(2026, 7, 19, 12),
    );

    consensus.addFrame(completeLabel);
    final result = consensus.addFrame(completeLabel);
    final proof = result.completenessProof;

    expect(result.text, completeLabel);
    expect(result.stableLineCount, 2);
    expect(result.pendingLineCount, 0);
    expect(result.stableTokenCount, result.totalTokenCount);
    expect(proof, isNotNull);
    expect(result.canReportNoListedAllergens, isTrue);
    expect(proof!.matchesText(completeLabel), isTrue);
    expect(proof.capturedAt, DateTime.utc(2026, 7, 19, 12));
    expect(proof.sessionId, 'test-session');
    expect(
      RegExp(r'^[0-9a-f]{64}$').hasMatch(proof.persistenceFingerprint),
      isTrue,
    );
  });

  test('keeps source lines verbatim and blocks one-off OCR content', () {
    final consensus = LiveLabelOcrConsensus();

    consensus.addFrame('$completeLabel\nrandom blur');
    final result = consensus.addFrame('$completeLabel\nincorrect OCR');

    expect(result.text, completeLabel);
    expect(result.pendingLineCount, 2);
    expect(result.completenessProof, isNull);
    expect(
      result.incompletenessReasons,
      contains(LabelCompletenessReason.insufficientTokenStability),
    );
    expect(result.text, isNot(contains('random blur incorrect OCR')));
  });

  test('can stitch separately repeated source lines without synthesizing text', () {
    final consensus = LiveLabelOcrConsensus();
    const ingredients = 'Ingredients: water, salt';
    const ingredientContinuation = 'Sunflower oil';
    const nutrition = 'Nutrition information: per 100 g';

    consensus.addFrame('$ingredients\n$ingredientContinuation');
    consensus.addFrame('$ingredients\n$ingredientContinuation');
    consensus.addFrame('$ingredients\n$ingredientContinuation\n$nutrition');
    final result = consensus.addFrame(
      '$ingredients\n$ingredientContinuation\n$nutrition',
    );

    expect(result.text, '$ingredients\n$ingredientContinuation\n$nutrition');
    expect(result.completenessProof, isNotNull);
    expect(result.completenessProof!.assessExactText(result.text).reasons, isEmpty);
  });

  test('resets instead of stitching disconnected product frames', () {
    final consensus = LiveLabelOcrConsensus();
    const firstProduct =
        'Ingredients: water, salt, sunflower oil\n'
        'Nutrition information: per 100 g';
    const secondProduct =
        'Ingredients: rice, sugar, cocoa powder\n'
        'Nutrition information: per 100 g';

    consensus.addFrame(firstProduct);
    consensus.addFrame(firstProduct);
    final disconnected = consensus.addFrame(secondProduct);

    expect(disconnected.text, isEmpty);
    expect(disconnected.completenessProof, isNull);
    expect(
      disconnected.incompletenessReasons,
      contains(LabelCompletenessReason.disconnectedOcrFrames),
    );

    final secondProductProof = consensus.addFrame(secondProduct);
    expect(secondProductProof.text, secondProduct);
    expect(secondProductProof.completenessProof, isNotNull);
  });

  test('requires explicit ingredient-list start and end evidence', () {
    final missingEnd = LiveLabelOcrConsensus();
    missingEnd.addFrame('Ingredients: water, salt, sunflower oil');
    final noEnd = missingEnd.addFrame(
      'Ingredients: water, salt, sunflower oil',
    );

    expect(noEnd.completenessProof, isNull);
    expect(
      noEnd.incompletenessReasons,
      contains(LabelCompletenessReason.ingredientListEndNotDetected),
    );

    final missingStart = LiveLabelOcrConsensus();
    missingStart.addFrame('Water, salt, sunflower oil\nNutrition information');
    final noStart = missingStart.addFrame(
      'Water, salt, sunflower oil\nNutrition information',
    );

    expect(noStart.completenessProof, isNull);
    expect(
      noStart.incompletenessReasons,
      contains(LabelCompletenessReason.ingredientListStartNotDetected),
    );
  });

  test('rejected OCR views preserve yellow and start a fresh proof candidate', () {
    final consensus = LiveLabelOcrConsensus();

    final rejected = consensus.addFrame('');
    expect(rejected.completenessProof, isNull);
    expect(
      rejected.incompletenessReasons,
      contains(LabelCompletenessReason.unreadableOcrView),
    );

    consensus.addFrame(completeLabel);
    final recovered = consensus.addFrame(completeLabel);
    expect(recovered.completenessProof, isNotNull);
    expect(recovered.incompletenessReasons, isEmpty);
  });

  test('never turns oversized or line-truncated frames into a proof', () {
    final oversized = LiveLabelOcrConsensus().addFrame(
      'x' * (4001),
    );
    expect(oversized.completenessProof, isNull);
    expect(
      oversized.incompletenessReasons,
      contains(LabelCompletenessReason.oversizedOcrView),
    );

    final tooManyLines = <String>[completeLabel];
    for (var index = 0; index <= 120; index++) {
      tooManyLines.add('noise $index');
    }
    final truncated = LiveLabelOcrConsensus().addFrame(
      tooManyLines.join('\n'),
    );
    expect(truncated.completenessProof, isNull);
    expect(
      truncated.incompletenessReasons,
      contains(LabelCompletenessReason.ocrLineLimitReached),
    );
  });

  test('keeps a deterministic stable-text cap and never proves omitted text', () {
    final consensus = LiveLabelOcrConsensus();
    final firstLine = '${'a' * 3490} anchor one';
    const bridgeOne = 'bridge alpha beta';
    const bridgeTwo = 'bridge gamma delta';
    final secondLine = '${'b' * 600} anchor two';

    consensus.addFrame('$firstLine\n$bridgeOne\n$bridgeTwo');
    consensus.addFrame('$firstLine\n$bridgeOne\n$bridgeTwo');
    consensus.addFrame('$bridgeOne\n$bridgeTwo\n$secondLine');
    final result = consensus.addFrame('$bridgeOne\n$bridgeTwo\n$secondLine');

    expect(result.text, '$firstLine\n$bridgeOne\n$bridgeTwo');
    expect(result.omittedStableLineCount, 1);
    expect(result.completenessProof, isNull);
    expect(
      result.incompletenessReasons,
      contains(LabelCompletenessReason.ocrCharacterLimitReached),
    );
  });

  test('proof accepts only harmless transport normalization and rejects edits', () {
    final consensus = LiveLabelOcrConsensus();
    consensus.addFrame(completeLabel);
    final proof = consensus.addFrame(completeLabel).completenessProof!;

    final transportNormalized = '  $completeLabel\r\n';
    const edited =
        'Ingredients: water, sugar, sunflower oil\n'
        'Nutrition information: per 100 g';
    final assessment = proof.assessExactText(edited);

    expect(proof.matchesText(transportNormalized), isTrue);
    expect(
      proof.assessExactText(transportNormalized).canReportNoListedAllergens,
      isTrue,
    );
    expect(proof.matchesText(edited), isFalse);
    expect(assessment.canReportNoListedAllergens, isFalse);
    expect(
      assessment.reasons,
      contains(LabelCompletenessReason.evidenceTextMismatch),
    );
  });
}
