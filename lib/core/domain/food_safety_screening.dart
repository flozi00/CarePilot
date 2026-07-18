import 'models.dart';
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
  const LabelSafetyAssessment({
    required this.verdict,
    required this.matchedProfiles,
    required this.matchedTerms,
  });

  final ShoppingVerdict verdict;
  final Set<String> matchedProfiles;
  final Set<String> matchedTerms;

  bool get isTraceMatch =>
      matchedTerms.any((term) => term.startsWith('trace:'));
}

/// Screens only against declared product metadata. A green result is never a
/// medical guarantee and unknown metadata remains yellow/fail-closed.
class FoodSafetyScreening {
  const FoodSafetyScreening();

  ShoppingAssessment assess(Food food, UserProfile profile) {
    final profiles = _activeProfiles(profile);
    if (profiles.isEmpty) {
      return const ShoppingAssessment(
        verdict: ShoppingVerdict.notConfigured,
        matchedProfiles: {},
        matchedTags: {},
      );
    }
    if (!food.allergenDataAvailable) {
      return ShoppingAssessment(
        verdict: ShoppingVerdict.unclear,
        matchedProfiles: profiles,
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
      verdict: matches.isEmpty
          ? ShoppingVerdict.noListedAllergens
          : ShoppingVerdict.conflict,
      matchedProfiles: matchingProfiles,
      matchedTags: matches,
    );
  }

  /// OCR is an incomplete view of a physical label, so it can escalate a
  /// concern but can never produce the green product-data verdict.
  LabelSafetyAssessment assessLabelText(String text, UserProfile profile) {
    final profiles = _activeProfiles(profile);
    if (profiles.isEmpty) {
      return const LabelSafetyAssessment(
        verdict: ShoppingVerdict.notConfigured,
        matchedProfiles: {},
        matchedTerms: {},
      );
    }
    final normalized = SubstanceCatalog.normalizeLoose(text);
    if (normalized.isEmpty) {
      return LabelSafetyAssessment(
        verdict: ShoppingVerdict.unclear,
        matchedProfiles: profiles,
        matchedTerms: const {},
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
      verdict: matchedTerms.isEmpty
          ? ShoppingVerdict.unclear
          : ShoppingVerdict.conflict,
      matchedProfiles: matchedProfiles,
      matchedTerms: matchedTerms,
    );
  }

  Set<String> _activeProfiles(UserProfile profile) {
    final values = <String>{
      profile.diet,
      ...profile.allergies,
      ...profile.safetyFlags,
    };
    final result = <String>{};
    for (final value in values) {
      final normalized = SubstanceCatalog.normalizeLoose(value);
      final profileAlias = _profileValueAliases[normalized];
      if (profileAlias != null) result.add(profileAlias);
      for (final entry in _profileTerms.entries) {
        if (entry.value.contains(normalized) || entry.key == normalized) {
          result.add(entry.key);
        }
      }
    }
    return result;
  }

  bool _matches(String tag, Set<String> terms) {
    final normalized = SubstanceCatalog.normalizeLoose(tag);
    return terms.any(
      (term) => normalized == term || normalized.split(' ').contains(term),
    );
  }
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
  'milk': {'milk', 'milch', 'lactose', 'laktose'},
  'peanuts': {'peanut', 'peanuts', 'erdnuss', 'erdnusse'},
  'nuts': {'nuts', 'nut', 'nusse', 'nuesse', 'nuss'},
  'soy': {'soy', 'soja'},
  'eggs': {'egg', 'eggs', 'ei', 'eier'},
  'fish': {'fish', 'fisch'},
  'crustaceans': {'crustacean', 'crustaceans', 'krebstier', 'krebstiere'},
  'sesame': {'sesame', 'sesam'},
};
