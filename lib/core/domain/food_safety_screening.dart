import 'models.dart';
import 'food_allergen_metadata.dart';
import 'label_completeness.dart';
import 'substance_catalog.dart';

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
      final terms = _profileTerms[profileKey] ?? {profileKey};
      for (final tag in food.allergenTags) {
        if (_matches(tag, terms)) {
          matchingProfiles.add(profileKey);
          matches.add(tag);
        }
      }
      for (final tag in food.traceTags) {
        if (_matches(tag, terms)) {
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
  /// [completenessEvidence], so they can escalate a conflict but never clear a
  /// product. Only a future live scanner may supply explicit token-level
  /// evidence for a label-only no-match result.
  LabelSafetyAssessment assessLabelText(
    String text,
    UserProfile profile, {
    LabelCompletenessEvidence? completenessEvidence,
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
    final completeness = const LabelCompletenessEvaluator().assess(
      text: text,
      evidence: completenessEvidence,
    );
    if (normalized.isEmpty) {
      return LabelSafetyAssessment(
        verdict: ShoppingVerdict.unclear,
        matchedProfiles: profiles,
        matchedTerms: const {},
        incompletenessReasons: completeness.reasons,
      );
    }
    final tokens = normalized.split(' ').toSet();
    final traceText = _tracePhrases.any(normalized.contains);
    final matchedProfiles = <String>{};
    final matchedTerms = <String>{};
    for (final profileKey in profiles) {
      for (final term in _profileTerms[profileKey] ?? {profileKey}) {
        final matches = term.contains(' ')
            ? normalized.contains(term)
            : tokens.contains(term);
        if (!matches) continue;
        matchedProfiles.add(profileKey);
        matchedTerms.add(traceText ? 'trace:$term' : term);
      }
    }
    return LabelSafetyAssessment(
      verdict: matchedTerms.isNotEmpty
          ? ShoppingVerdict.conflict
          : profileSelection.hasUnsupportedAllergy
          ? ShoppingVerdict.unclear
          : completeness.canReportNoListedAllergens
          ? ShoppingVerdict.noListedAllergens
          : ShoppingVerdict.unclear,
      matchedProfiles: matchedProfiles,
      matchedTerms: matchedTerms,
      incompletenessReasons: completeness.reasons,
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
    for (final entry in _profileTerms.entries) {
      if (entry.value.contains(normalized) || entry.key == normalized) {
        matches.add(entry.key);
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

  bool _matches(String tag, Set<String> terms) {
    final normalized = SubstanceCatalog.normalizeLoose(tag);
    return terms.any(
      (term) => normalized == term || normalized.split(' ').contains(term),
    );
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

const _tracePhrases = <String>{
  'may contain',
  'may contain traces',
  'kann spuren',
  'spuren von',
  'hergestellt in einer anlage',
};

/// Stable aliases for the diet labels already stored by the profile flow.
///
/// These are intentionally exact normalized labels rather than broad text
/// matching: a shopping profile must only become active from a choice the
/// person made, or from an explicitly entered allergen/condition below.
const _profileValueAliases = <String, String>{
  'glutenfrei zoeliakie': 'gluten',
  'gluten free celiac disease': 'gluten',
  'gluten free coeliac disease': 'gluten',
  'laktosefrei': 'milk',
  'lactose free': 'milk',
};

const _profileTerms = <String, Set<String>>{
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
