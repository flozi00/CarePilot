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

  Set<String> _activeProfiles(UserProfile profile) {
    final values = <String>{
      profile.diet,
      ...profile.allergies,
      ...profile.safetyFlags,
    };
    final result = <String>{};
    for (final value in values) {
      final normalized = SubstanceCatalog.normalizeLoose(value);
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
