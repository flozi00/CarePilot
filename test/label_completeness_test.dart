import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const profile = UserProfile(
    id: 'profile',
    goal: 'wellbeing',
    diet: 'Glutenfrei',
    activityLevel: 'moderate',
    caloriesVisible: false,
    completed: true,
  );

  const completeLabel =
      'Ingredients: water, salt\nNutrition information: per 100 g';

  LabelCompletenessEvidence completeEvidence({
    String text = completeLabel,
    Iterable<LabelCompletenessReason> consensusLossReasons = const [],
    bool wasManuallyEdited = false,
  }) => LabelCompletenessEvidence(
    text: text,
    ingredientListStartDetected: true,
    ingredientListEndDetected: true,
    acceptedViewCount: LabelCompletenessEvaluator.minimumAcceptedViews,
    totalTokenCount: LabelCompletenessEvaluator.minimumStableTokens,
    stableTokenCount: LabelCompletenessEvaluator.minimumStableTokens,
    consensusLossReasons: consensusLossReasons,
    wasManuallyEdited: wasManuallyEdited,
  );

  LiveLabelOcrProof completeLiveProof({String? text}) {
    final label = text ?? completeLabel;
    final consensus = LiveLabelOcrConsensus(sessionId: 'label-test');
    consensus.addFrame(label);
    return consensus.addFrame(label).completenessProof!;
  }

  test(
    'requires explicit evidence before a label-only no-match can be green',
    () {
      final assessment = const LabelCompletenessEvaluator().assess(
        text: completeLabel,
      );

      expect(assessment.canReportNoListedAllergens, isFalse);
      expect(
        assessment.reasons,
        contains(LabelCompletenessReason.noCompletenessEvidence),
      );
    },
  );

  test('requires readable, complete, stable, unedited consensus evidence', () {
    final evaluator = const LabelCompletenessEvaluator();
    final complete = evaluator.assess(
      text: completeLabel,
      evidence: completeEvidence(),
    );
    final incomplete = evaluator.assess(
      text: '',
      evidence: LabelCompletenessEvidence(
        text: completeLabel,
        ingredientListStartDetected: false,
        ingredientListEndDetected: false,
        acceptedViewCount: 1,
        totalTokenCount: 10,
        stableTokenCount: 5,
        wasManuallyEdited: true,
      ),
    );

    expect(complete.canReportNoListedAllergens, isTrue);
    expect(incomplete.canReportNoListedAllergens, isFalse);
    expect(
      incomplete.reasons,
      containsAll(<LabelCompletenessReason>[
        LabelCompletenessReason.noReadableText,
        LabelCompletenessReason.ingredientListStartNotDetected,
        LabelCompletenessReason.ingredientListEndNotDetected,
        LabelCompletenessReason.insufficientConsensusViews,
        LabelCompletenessReason.insufficientStableTokens,
        LabelCompletenessReason.manuallyEditedText,
      ]),
    );
  });

  test('consensus loss always downgrades otherwise complete evidence', () {
    final assessment = const LabelCompletenessEvaluator().assess(
      text: completeLabel,
      evidence: completeEvidence(
        consensusLossReasons: const [
          LabelCompletenessReason.ocrCharacterLimitReached,
        ],
      ),
    );

    expect(assessment.canReportNoListedAllergens, isFalse);
    expect(
      assessment.reasons,
      contains(LabelCompletenessReason.ocrCharacterLimitReached),
    );
  });

  test('rejects malformed evidence counts and non-consensus reasons', () {
    expect(
      () => LabelCompletenessEvidence(
        text: completeLabel,
        ingredientListStartDetected: true,
        ingredientListEndDetected: true,
        acceptedViewCount: 2,
        totalTokenCount: 2,
        stableTokenCount: 3,
      ),
      throwsArgumentError,
    );
    expect(
      () => completeEvidence(
        consensusLossReasons: const [
          LabelCompletenessReason.noCompletenessEvidence,
        ],
      ),
      throwsArgumentError,
    );
  });

  test(
    'static label OCR remains red or yellow unless it has an opaque live proof',
    () {
      final screening = const FoodSafetyScreening();
      final noMatch = screening.assessLabelText(completeLabel, profile);
      final conflict = screening.assessLabelText(
        'Ingredients: wheat flour',
        profile,
      );
      final verifiedNoMatch = screening.assessLabelText(
        completeLabel,
        profile,
        liveOcrProof: completeLiveProof(),
      );

      expect(noMatch.verdict, ShoppingVerdict.unclear);
      expect(
        noMatch.incompletenessReasons,
        contains(LabelCompletenessReason.noCompletenessEvidence),
      );
      expect(conflict.verdict, ShoppingVerdict.conflict);
      expect(verifiedNoMatch.verdict, ShoppingVerdict.noListedAllergens);
    },
  );

  test(
    'does not trust evidence whose ingredient-list boundaries are absent',
    () {
      final assessment = const LabelCompletenessEvaluator().assess(
        text: 'Water and salt',
        evidence: completeEvidence(),
      );

      expect(assessment.canReportNoListedAllergens, isFalse);
      expect(
        assessment.reasons,
        containsAll(<LabelCompletenessReason>[
          LabelCompletenessReason.ingredientListStartNotDetected,
          LabelCompletenessReason.ingredientListEndNotDetected,
        ]),
      );
    },
  );

  test('requires the explicit end boundary to follow the ingredient start', () {
    const text =
        'Nutrition information: per 100 g\n'
        'Ingredients: water, salt, sunflower oil';
    final boundaries = LabelCompletenessEvaluator.detectIngredientListBoundaries(
      text,
    );
    final assessment = const LabelCompletenessEvaluator().assess(
      text: text,
      evidence: completeEvidence(text: text),
    );

    expect(boundaries.startDetected, isTrue);
    expect(boundaries.endDetected, isFalse);
    expect(assessment.canReportNoListedAllergens, isFalse);
    expect(
      assessment.reasons,
      contains(LabelCompletenessReason.ingredientListEndNotDetected),
    );
  });

  test('rejects a live proof reused with a different complete-looking label', () {
    const differentLabel =
        'Ingredients: rice, salt\nNutrition information: per 100 g';
    final proof = completeLiveProof();
    final assessment = proof.assessExactText(differentLabel);
    final screened = const FoodSafetyScreening().assessLabelText(
      differentLabel,
      profile,
      liveOcrProof: proof,
    );

    expect(assessment.canReportNoListedAllergens, isFalse);
    expect(
      assessment.reasons,
      contains(LabelCompletenessReason.evidenceTextMismatch),
    );
    expect(screened.verdict, ShoppingVerdict.unclear);
    expect(
      screened.incompletenessReasons,
      contains(LabelCompletenessReason.evidenceTextMismatch),
    );
  });

  test(
    'does not clear a label when the profile contains an unknown allergy',
    () {
      final assessment = const FoodSafetyScreening().assessLabelText(
        completeLabel,
        const UserProfile(
          id: 'mixed-profile',
          goal: 'wellbeing',
          diet: 'Glutenfrei',
          activityLevel: 'moderate',
          caloriesVisible: false,
          completed: true,
          allergies: ['nightshade'],
        ),
        liveOcrProof: completeLiveProof(),
      );

      expect(assessment.verdict, ShoppingVerdict.unclear);
    },
  );
}
