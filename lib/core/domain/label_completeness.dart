/// Reasons a label OCR result cannot support a "no listed allergens" result.
///
/// These values are deliberately data, rather than display text, so a future
/// live scanner can explain an unclear result in the active language without
/// changing the safety decision.
enum LabelCompletenessReason {
  noCompletenessEvidence,
  evidenceTextMismatch,
  /// A cross-check needs an explicit person-confirmed link between the
  /// barcode scan and the package whose label was captured. Barcode context
  /// alone is not physical package identity evidence.
  samePackageNotConfirmed,
  /// A historic imported confirmation cannot recreate the live, proof-bound
  /// capability required for a current combined all-clear.
  nonPortableCaptureAttestation,
  noReadableText,
  ingredientListStartNotDetected,
  ingredientListEndNotDetected,
  insufficientConsensusViews,
  insufficientStableTokens,
  insufficientTokenStability,
  disconnectedOcrFrames,
  /// A stable OCR token may be a one-digit lookalike of an active allergen.
  /// It cannot establish a declared conflict, but it must block a green result.
  ambiguousOcrAllergenTerm,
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
    LabelCompletenessReason.ocrCharacterLimitReached ||
    LabelCompletenessReason.disconnectedOcrFrames => true,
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
/// cannot clear arbitrary or subsequently edited text on its own. This is a
/// low-level evaluator input only: the food-safety screening service accepts
/// the opaque live proof instead, so application callers cannot mint a green
/// capability by constructing this value themselves.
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

  /// Whether this evidence is still bound to the exact visible label text.
  ///
  /// A live scanner may return its text through a text field, so callers must
  /// check this before reusing the evidence after any interaction. Canonical
  /// line endings and surrounding whitespace are deliberately accepted as
  /// transport noise; all other changes invalidate the proof.
  bool matchesText(String text) => canonicalText == canonicalizeText(text);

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

  /// Finds the two explicit boundaries needed to make a claim about an
  /// ingredient list. This is shared with the live OCR consensus builder so
  /// a proof cannot use one interpretation while the safety evaluator uses
  /// another.
  static LabelIngredientListBoundaries detectIngredientListBoundaries(
    String text,
  ) {
    final canonicalText = LabelCompletenessEvidence.canonicalizeText(text);
    final startMarker = _ingredientListStart.firstMatch(canonicalText);
    RegExpMatch? endMarker;
    if (startMarker != null) {
      for (final candidate in _ingredientListEnd.allMatches(canonicalText)) {
        if (candidate.start >= startMarker.end) {
          endMarker = candidate;
          break;
        }
      }
    }
    return LabelIngredientListBoundaries(
      startDetected: startMarker != null,
      endDetected: endMarker != null,
    );
  }

  /// Counts visible words and numbers used by the live scanner's token
  /// stability check. It intentionally does not try to correct OCR output or
  /// infer words from punctuation.
  static int countVisibleTokens(String text) =>
      _visibleToken.allMatches(text).length;

  LabelCompletenessAssessment assess({
    required String text,
    LabelCompletenessEvidence? evidence,
  }) {
    final reasons = <LabelCompletenessReason>{};
    final normalizedText = LabelCompletenessEvidence.canonicalizeText(text);
    final boundaries = detectIngredientListBoundaries(normalizedText);
    final hasReadableText = normalizedText.trim().isNotEmpty;
    if (!hasReadableText) reasons.add(LabelCompletenessReason.noReadableText);
    if (evidence == null) {
      reasons.add(LabelCompletenessReason.noCompletenessEvidence);
      return LabelCompletenessAssessment(reasons);
    }
    if (!evidence.matchesText(normalizedText)) {
      reasons.add(LabelCompletenessReason.evidenceTextMismatch);
    }
    if (!evidence.ingredientListStartDetected || !boundaries.startDetected) {
      reasons.add(LabelCompletenessReason.ingredientListStartNotDetected);
    }
    if (!evidence.ingredientListEndDetected ||
        !boundaries.endDetected) {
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

  static final _visibleToken = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ0-9]+');
}

/// Explicit ingredient-list boundaries visible in a single canonical OCR
/// text. A detected end is always after the detected start.
class LabelIngredientListBoundaries {
  const LabelIngredientListBoundaries({
    required this.startDetected,
    required this.endDetected,
  });

  final bool startDetected;
  final bool endDetected;

  bool get isComplete => startDetected && endDetected;
}
