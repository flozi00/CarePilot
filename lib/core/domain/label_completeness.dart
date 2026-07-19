/// Reasons a label OCR result cannot support a "no listed allergens" result.
///
/// These values are deliberately data, rather than display text, so a future
/// live scanner can explain an unclear result in the active language without
/// changing the safety decision.
enum LabelCompletenessReason {
  noCompletenessEvidence,
  evidenceTextMismatch,
  noReadableText,
  ingredientListStartNotDetected,
  ingredientListEndNotDetected,
  insufficientConsensusViews,
  insufficientStableTokens,
  insufficientTokenStability,
  manuallyEditedText,
  unreadableOcrView,
  oversizedOcrView,
  ignoredExcessOcrView,
  ocrLineLimitReached,
  ocrCharacterLimitReached,
}

extension LabelCompletenessReasonKind on LabelCompletenessReason {
  bool get isOcrConsensusLoss => switch (this) {
    LabelCompletenessReason.unreadableOcrView ||
    LabelCompletenessReason.oversizedOcrView ||
    LabelCompletenessReason.ignoredExcessOcrView ||
    LabelCompletenessReason.ocrLineLimitReached ||
    LabelCompletenessReason.ocrCharacterLimitReached => true,
    _ => false,
  };
}

/// Explicit evidence from a future live label scanner.
///
/// A static photo flow must leave this absent. It does not have token-level
/// stability or complete ingredient-list coverage, and therefore cannot
/// produce a green label result merely because no matching term was found.
/// The evaluator independently corroborates the boundary flags against the
/// visible label text and binds this evidence to its canonical OCR text, so it
/// cannot clear arbitrary or subsequently edited text on its own.
class LabelCompletenessEvidence {
  LabelCompletenessEvidence({
    required String text,
    required this.ingredientListStartDetected,
    required this.ingredientListEndDetected,
    required this.acceptedViewCount,
    required this.totalTokenCount,
    required this.stableTokenCount,
    this.wasManuallyEdited = false,
    Iterable<LabelCompletenessReason> consensusLossReasons = const [],
  }) : canonicalText = canonicalizeText(text),
       consensusLossReasons = Set.unmodifiable(consensusLossReasons) {
    if (canonicalText.isEmpty ||
        acceptedViewCount < 0 ||
        totalTokenCount < 0 ||
        stableTokenCount < 0 ||
        stableTokenCount > totalTokenCount) {
      throw ArgumentError('Label completeness counts are inconsistent.');
    }
    if (this.consensusLossReasons.any((reason) => !reason.isOcrConsensusLoss)) {
      throw ArgumentError.value(
        consensusLossReasons,
        'consensusLossReasons',
        'must contain only OCR consensus-loss reasons',
      );
    }
  }

  /// Line endings and surrounding whitespace are transport noise, not edits.
  static String canonicalizeText(String text) =>
      text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();

  final String canonicalText;
  final bool ingredientListStartDetected;
  final bool ingredientListEndDetected;
  final int acceptedViewCount;
  final int totalTokenCount;
  final int stableTokenCount;
  final bool wasManuallyEdited;
  final Set<LabelCompletenessReason> consensusLossReasons;
}

/// A deterministic, fail-closed assessment of whether OCR can describe an
/// ingredient list as complete enough for a label-only no-match result.
class LabelCompletenessAssessment {
  LabelCompletenessAssessment(Iterable<LabelCompletenessReason> reasons)
    : reasons = Set.unmodifiable(reasons);

  final Set<LabelCompletenessReason> reasons;

  bool get canReportNoListedAllergens => reasons.isEmpty;
}

class LabelCompletenessEvaluator {
  const LabelCompletenessEvaluator();

  static const minimumAcceptedViews = 2;
  static const minimumStableTokens = 6;
  static const minimumStableTokenRatio = 0.9;

  LabelCompletenessAssessment assess({
    required String text,
    LabelCompletenessEvidence? evidence,
  }) {
    final reasons = <LabelCompletenessReason>{};
    final normalizedText = LabelCompletenessEvidence.canonicalizeText(text);
    final startMarker = _ingredientListStart.firstMatch(normalizedText);
    final hasReadableText = normalizedText.trim().isNotEmpty;
    if (!hasReadableText) reasons.add(LabelCompletenessReason.noReadableText);
    if (evidence == null) {
      reasons.add(LabelCompletenessReason.noCompletenessEvidence);
      return LabelCompletenessAssessment(reasons);
    }
    if (evidence.canonicalText != normalizedText) {
      reasons.add(LabelCompletenessReason.evidenceTextMismatch);
    }
    if (!evidence.ingredientListStartDetected || startMarker == null) {
      reasons.add(LabelCompletenessReason.ingredientListStartNotDetected);
    }
    if (!evidence.ingredientListEndDetected ||
        startMarker == null ||
        !_hasIngredientListEndAfter(normalizedText, startMarker.end)) {
      reasons.add(LabelCompletenessReason.ingredientListEndNotDetected);
    }
    if (evidence.acceptedViewCount < minimumAcceptedViews) {
      reasons.add(LabelCompletenessReason.insufficientConsensusViews);
    }
    if (evidence.stableTokenCount < minimumStableTokens) {
      reasons.add(LabelCompletenessReason.insufficientStableTokens);
    } else if (evidence.totalTokenCount == 0 ||
        evidence.stableTokenCount / evidence.totalTokenCount <
            minimumStableTokenRatio) {
      reasons.add(LabelCompletenessReason.insufficientTokenStability);
    }
    if (evidence.wasManuallyEdited) {
      reasons.add(LabelCompletenessReason.manuallyEditedText);
    }
    reasons.addAll(evidence.consensusLossReasons);
    return LabelCompletenessAssessment(reasons);
  }

  static bool _hasIngredientListEndAfter(String text, int start) =>
      _ingredientListEnd.allMatches(text).any((match) => match.start >= start);

  static final _ingredientListStart = RegExp(
    r'(^|\n)\s*(?:ingredients?|zutaten)\s*[:\-]',
    caseSensitive: false,
    multiLine: true,
  );

  static final _ingredientListEnd = RegExp(
    r'(^|\n)\s*(?:nutrition(?:al)?(?:\s+(?:information|facts))?|nährwert(?:angaben)?|allergens?|allergene|storage|aufbewahrung|net(?:\s+weight)?|füllmenge|best before|mindestens haltbar)\b',
    caseSensitive: false,
    multiLine: true,
  );
}
