import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const completeLabel =
      'Ingredients: water, salt, sunflower oil\n'
      'Nutrition information: per 100 g';

  test('public consensus cannot mint a green-capable live proof', () {
    final consensus = LiveLabelOcrConsensus(
      sessionId: 'non-authoritative-analysis',
      now: () => DateTime.utc(2026, 7, 19, 12),
    );

    consensus.addFrame(completeLabel);
    final result = consensus.addFrame(completeLabel);

    expect(result.text, completeLabel);
    expect(result.completenessProof, isNull);
    expect(result.canReportNoListedAllergens, isFalse);
    expect(
      result.incompletenessReasons,
      contains(LabelCompletenessReason.noCompletenessEvidence),
    );
  });

  test(
    'public consensus keeps clean multi-frame stable text analysis-only',
    () {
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
      expect(proof, isNull);
      expect(result.canReportNoListedAllergens, isFalse);
      expect(
        result.incompletenessReasons,
        contains(LabelCompletenessReason.noCompletenessEvidence),
      );
    },
  );

  test(
    'drops malformed capture barcode context without creating authority',
    () {
      final consensus = LiveLabelOcrConsensus(
        captureContextBarcode: 'not a barcode',
      );

      consensus.addFrame(completeLabel);
      final result = consensus.addFrame(completeLabel);

      expect(result.completenessProof, isNull);
      expect(result.canReportNoListedAllergens, isFalse);
    },
  );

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

  test('uses 70 percent character voting to repair small OCR mismatches', () {
    final consensus = LiveLabelOcrConsensus();
    const incorrectLabel =
        'Ingredlents: water, salt, sunflower oil\n'
        'Nutrition information: per 100 g';

    consensus.addFrame(completeLabel);
    consensus.addFrame(incorrectLabel);
    consensus.addFrame(completeLabel);
    final result = consensus.addFrame(completeLabel);

    expect(result.text, completeLabel);
    expect(result.pendingLineCount, 0);
    expect(result.stableTokenCount, result.totalTokenCount);
  });

  test('repairs a dropped character when 70 percent of frames contain it', () {
    final consensus = LiveLabelOcrConsensus();
    const droppedCharacterLabel =
        'Ingredients: water, salt, sunfower oil\n'
        'Nutrition information: per 100 g';

    consensus.addFrame(completeLabel);
    consensus.addFrame(droppedCharacterLabel);
    consensus.addFrame(completeLabel);
    final result = consensus.addFrame(completeLabel);

    expect(result.text, completeLabel);
    expect(result.pendingLineCount, 0);
  });

  test('keeps a split character vote pending below 70 percent', () {
    final consensus = LiveLabelOcrConsensus();
    const incorrectLabel =
        'Ingredlents: water, salt, sunflower oil\n'
        'Nutrition information: per 100 g';

    consensus.addFrame(completeLabel);
    consensus.addFrame(incorrectLabel);
    final result = consensus.addFrame(completeLabel);

    expect(result.text, 'Nutrition information: per 100 g');
    expect(result.pendingLineCount, 1);
    expect(
      result.incompletenessReasons,
      contains(LabelCompletenessReason.insufficientTokenStability),
    );
  });

  test('expires one-off OCR noise instead of poisoning the session', () {
    final consensus = LiveLabelOcrConsensus();

    consensus.addFrame('$completeLabel\nrandom blur artifact');
    consensus.addFrame('$completeLabel\nunrelated reflection');
    for (var frame = 0; frame < 5; frame++) {
      consensus.addFrame(completeLabel);
    }
    final result = consensus.result;

    expect(result.text, completeLabel);
    expect(result.pendingLineCount, 0);
    expect(result.stableTokenCount, result.totalTokenCount);
  });

  test('keeps stable text visible across a transient unreadable frame', () {
    final consensus = LiveLabelOcrConsensus();
    consensus.addFrame(completeLabel);
    consensus.addFrame(completeLabel);

    final unreadable = consensus.recordUnreadableFrame();
    expect(unreadable.text, completeLabel);
    expect(
      unreadable.incompletenessReasons,
      contains(LabelCompletenessReason.unreadableOcrView),
    );

    final recovered = consensus.addFrame(completeLabel);
    expect(recovered.text, completeLabel);
    expect(
      recovered.incompletenessReasons,
      isNot(contains(LabelCompletenessReason.unreadableOcrView)),
    );
  });

  test(
    'can stitch separately repeated source lines without synthesizing text',
    () {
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
      expect(result.completenessProof, isNull);
      expect(
        result.incompletenessReasons,
        contains(LabelCompletenessReason.noCompletenessEvidence),
      );
    },
  );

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
    expect(secondProductProof.completenessProof, isNull);
    expect(
      secondProductProof.incompletenessReasons,
      contains(LabelCompletenessReason.noCompletenessEvidence),
    );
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

  test(
    'rejected OCR views preserve yellow and start a fresh proof candidate',
    () {
      final consensus = LiveLabelOcrConsensus();

      final rejected = consensus.addFrame('');
      expect(rejected.completenessProof, isNull);
      expect(
        rejected.incompletenessReasons,
        contains(LabelCompletenessReason.unreadableOcrView),
      );

      consensus.addFrame(completeLabel);
      final recovered = consensus.addFrame(completeLabel);
      expect(recovered.completenessProof, isNull);
      expect(
        recovered.incompletenessReasons,
        contains(LabelCompletenessReason.noCompletenessEvidence),
      );
    },
  );

  test('never turns oversized or line-truncated frames into a proof', () {
    final oversized = LiveLabelOcrConsensus().addFrame('x' * (4001));
    expect(oversized.completenessProof, isNull);
    expect(
      oversized.incompletenessReasons,
      contains(LabelCompletenessReason.oversizedOcrView),
    );

    final tooManyLines = <String>[completeLabel];
    for (var index = 0; index <= 120; index++) {
      tooManyLines.add('noise $index');
    }
    final truncated = LiveLabelOcrConsensus().addFrame(tooManyLines.join('\n'));
    expect(truncated.completenessProof, isNull);
    expect(
      truncated.incompletenessReasons,
      contains(LabelCompletenessReason.ocrLineLimitReached),
    );
  });

  test(
    'keeps a deterministic stable-text cap and never proves omitted text',
    () {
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
    },
  );

  test(
    'proof accepts only harmless transport normalization and rejects edits',
    () {
      final consensus = LiveLabelOcrConsensus();
      consensus.addFrame(completeLabel);
      final result = consensus.addFrame(completeLabel);

      expect(result.completenessProof, isNull);
      expect(
        result.incompletenessReasons,
        contains(LabelCompletenessReason.noCompletenessEvidence),
      );
    },
  );
}
