import 'models.dart';
import 'food_allergen_metadata.dart';
import 'label_completeness.dart';
import 'substance_catalog.dart';
import 'food_safety_vocabulary.dart';
import '../../features/nutrition/domain/live_label_ocr_consensus.dart';

enum ShoppingVerdict { notConfigured, conflict, noListedAllergens, unclear }

class ShoppingAssessment {
  const ShoppingAssessment({
    required this.verdict,
    required this.matchedProfiles,
    required this.matchedTags,
  });

  final ShoppingVerdict verdict;
  final Set<String> matchedProfiles;
  final Set<String> matchedTags;

  bool get isTraceMatch => matchedTags.any((tag) => tag.startsWith('trace:'));
}

class LabelSafetyAssessment {
  LabelSafetyAssessment({
    required this.verdict,
    required Set<String> matchedProfiles,
    required Set<String> matchedTerms,
    Iterable<LabelCompletenessReason> incompletenessReasons = const [],
  }) : matchedProfiles = Set.unmodifiable(matchedProfiles),
       matchedTerms = Set.unmodifiable(matchedTerms),
       incompletenessReasons = Set.unmodifiable(incompletenessReasons);

  final ShoppingVerdict verdict;
  final Set<String> matchedProfiles;
  final Set<String> matchedTerms;
  final Set<LabelCompletenessReason> incompletenessReasons;

  bool get isTraceMatch =>
      matchedTerms.any((term) => term.startsWith('trace:'));
}

/// Screens only against declared product metadata. A green result is never a
/// medical guarantee and unknown metadata remains yellow/fail-closed.
class FoodSafetyScreening {
  const FoodSafetyScreening();

  /// Increment when structured product-data matching semantics change.
  static const productDataMatcherVersion = 1;

  ShoppingAssessment assess(Food food, UserProfile profile) {
    final profileSelection = _activeProfiles(profile);
    final profiles = profileSelection.profiles;
    if (profiles.isEmpty) {
      return ShoppingAssessment(
        verdict: profileSelection.hasUnsupportedAllergy
            ? ShoppingVerdict.unclear
            : ShoppingVerdict.notConfigured,
        matchedProfiles: const {},
        matchedTags: const {},
      );
    }
    final matches = <String>{};
    final matchingProfiles = <String>{};
    for (final profileKey in profiles) {
      for (final tag in food.allergenTags) {
        if (_matchesStructuredTag(tag, profileKey)) {
          matchingProfiles.add(profileKey);
          matches.add(tag);
        }
      }
      for (final tag in food.traceTags) {
        if (_matchesStructuredTag(tag, profileKey)) {
          matchingProfiles.add(profileKey);
          matches.add('trace:$tag');
        }
      }
    }
    return ShoppingAssessment(
      verdict: matches.isNotEmpty
          ? ShoppingVerdict.conflict
          : profileSelection.hasUnsupportedAllergy
          ? ShoppingVerdict.unclear
          : _hasVerifiedCompleteAllergenData(food)
          ? ShoppingVerdict.noListedAllergens
          : ShoppingVerdict.unclear,
      matchedProfiles: matchingProfiles,
      matchedTags: matches,
    );
  }

  /// Screens OCR text conservatively. Static photos intentionally omit
  /// [liveOcrProof], so they can escalate a conflict but never clear a
  /// product. Only an opaque proof issued by the live scanner can support a
  /// label-only no-match result; callers cannot create that capability from
  /// raw OCR text or hand-built completeness counters.
  LabelSafetyAssessment assessLabelText(
    String text,
    UserProfile profile, {
    LiveLabelOcrProof? liveOcrProof,
  }) {
    final profileSelection = _activeProfiles(profile);
    final profiles = profileSelection.profiles;
    if (profiles.isEmpty) {
      return LabelSafetyAssessment(
        verdict: profileSelection.hasUnsupportedAllergy
            ? ShoppingVerdict.unclear
            : ShoppingVerdict.notConfigured,
        matchedProfiles: const {},
        matchedTerms: const {},
      );
    }
    final normalized = SubstanceCatalog.normalizeLoose(text);
    final completeness = liveOcrProof?.assessExactText(text) ??
        const LabelCompletenessEvaluator().assess(text: text);
    if (normalized.isEmpty) {
      return LabelSafetyAssessment(
        verdict: ShoppingVerdict.unclear,
        matchedProfiles: profiles,
        matchedTerms: const {},
        incompletenessReasons: completeness.reasons,
      );
    }
    final vocabularyMatch = FoodSafetyVocabulary.matchLabel(
      text,
      profileKeys: profiles,
    );
    final incompletenessReasons = <LabelCompletenessReason>{
      ...completeness.reasons,
      if (vocabularyMatch.hasOcrAmbiguity)
        LabelCompletenessReason.ambiguousOcrAllergenTerm,
    };
    return LabelSafetyAssessment(
      verdict: vocabularyMatch.matchedTerms.isNotEmpty
          ? ShoppingVerdict.conflict
          : profileSelection.hasUnsupportedAllergy
          ? ShoppingVerdict.unclear
          : incompletenessReasons.isEmpty
          ? ShoppingVerdict.noListedAllergens
          : ShoppingVerdict.unclear,
      matchedProfiles: vocabularyMatch.matchedProfiles,
      matchedTerms: vocabularyMatch.matchedTerms,
      incompletenessReasons: incompletenessReasons,
    );
  }

  _FoodProfileSelection _activeProfiles(UserProfile profile) {
    final result = <String>{};
    result.addAll(_matchingProfiles(profile.diet));
    for (final value in profile.safetyFlags) {
      result.addAll(_matchingProfiles(value));
    }
    var hasUnsupportedAllergy = false;
    for (final allergy in profile.allergies) {
      final matches = _matchingProfiles(allergy);
      if (matches.isEmpty) {
        hasUnsupportedAllergy = true;
      } else {
        result.addAll(matches);
      }
    }
    return _FoodProfileSelection(
      profiles: result,
      hasUnsupportedAllergy: hasUnsupportedAllergy,
    );
  }

  Set<String> _matchingProfiles(String value) {
    final normalized = SubstanceCatalog.normalizeLoose(value);
    if (normalized.isEmpty) return const {};
    final matches = <String>{};
    final profileAlias = _profileValueAliases[normalized];
    if (profileAlias != null) matches.add(profileAlias);
    for (final group in FoodSafetyAllergenGroup.values) {
      if (_activationTermsForProfile(group.profileKey).contains(normalized)) {
        matches.add(group.profileKey);
      }
    }
    return matches;
  }

  bool _hasVerifiedCompleteAllergenData(Food food) =>
      food.allergenDataAvailable &&
      FoodAllergenMetadata.canReportNoListedAllergens(
        source: food.source,
        version: food.allergenDataVersion,
        explicitlyReviewed: food.allergenDataExplicitlyReviewed,
        sourceArraysComplete: food.allergenDataSourceArraysComplete,
        barcode: food.barcode,
        reviewedProductGtin: food.reviewedProductGtin,
        allergenTags: food.allergenTags,
        traceTags: food.traceTags,
      );

  bool _matchesStructuredTag(String tag, String profileKey) {
    final normalized = SubstanceCatalog.normalizeLoose(tag);
    if (normalized.isEmpty) return false;
    final tagTokens = normalized.split(' ');
    final terms = _ingredientTermsForProfile(profileKey);
    final hasExactTerm = terms.any(
      (term) => _containsExactTokenPhrase(tagTokens, term.split(' ')),
    );
    if (!hasExactTerm) return false;
    // Apply the shared negative-claim grammar after the exact vocabulary
    // prefilter. A structured tag such as `en:gluten-free` must not become a
    // conflict merely because it contains the word `gluten`.
    return FoodSafetyVocabulary.matchLabel(
      tag,
      profileKeys: [profileKey],
    ).matchedTerms.isNotEmpty;
  }

  bool _containsExactTokenPhrase(List<String> source, List<String> expected) {
    if (expected.isEmpty || source.length < expected.length) return false;
    for (var start = 0; start <= source.length - expected.length; start++) {
      var matches = true;
      for (var offset = 0; offset < expected.length; offset++) {
        if (source[start + offset] != expected[offset]) {
          matches = false;
          break;
        }
      }
      if (matches) return true;
    }
    return false;
  }
}

class _FoodProfileSelection {
  const _FoodProfileSelection({
    required this.profiles,
    required this.hasUnsupportedAllergy,
  });

  final Set<String> profiles;
  final bool hasUnsupportedAllergy;
}

Set<String> _ingredientTermsForProfile(String profileKey) =>
    FoodSafetyVocabulary.termsForProfileKey(profileKey);

Set<String> _activationTermsForProfile(String profileKey) => {
  ..._ingredientTermsForProfile(profileKey),
  ...(_legacyProfileActivationTerms[profileKey] ?? const <String>{}),
};

/// Legacy condition and diet labels already stored by the profile flow.
///
/// They augment the versioned allergen vocabulary, so older values such as
/// "Glutenfrei" continue to activate the correct supported profile.
const _profileValueAliases = <String, String>{
  'glutenfrei zoeliakie': 'gluten',
  'gluten free celiac disease': 'gluten',
  'gluten free coeliac disease': 'gluten',
  'laktosefrei': 'milk',
  'lactose free': 'milk',
};

const _legacyProfileActivationTerms = <String, Set<String>>{
  'gluten': {
    'gluten',
    'celiac',
    'celiac disease',
    'coeliac',
    'zoliakie',
    'zoeliakie',
    'gluten free',
    'glutenfrei',
    'wheat',
    'weizen',
    'barley',
    'gerste',
    'rye',
    'roggen',
    'spelt',
    'dinkel',
  },
  'milk': {'milk', 'milch', 'lait', 'lactose', 'laktose'},
  'peanuts': {'peanut', 'peanuts', 'erdnuss', 'erdnusse'},
  'nuts': {'nuts', 'nut', 'nusse', 'nuesse', 'nuss'},
  'soy': {'soy', 'soya', 'soybean', 'soybeans', 'soja'},
  'eggs': {'egg', 'eggs', 'ei', 'eier'},
  'fish': {'fish', 'fisch'},
  'crustaceans': {'crustacean', 'crustaceans', 'krebstier', 'krebstiere'},
  'molluscs': {'mollusc', 'molluscs', 'mollusk', 'mollusks'},
  'sesame': {'sesame', 'sesam'},
  'celery': {'celery', 'sellerie'},
  'mustard': {'mustard', 'senf'},
  'lupin': {'lupin', 'lupine'},
  'sulphites': {'sulphite', 'sulphites', 'sulfite', 'sulfites'},
};
