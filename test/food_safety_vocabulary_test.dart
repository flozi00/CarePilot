import 'package:carepilot/core/domain/food_safety_vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FoodSafetyVocabulary', () {
    test('keeps a versioned vocabulary for all 14 EU FIC allergen groups', () {
      expect(FoodSafetyVocabulary.currentVersion, 2);
      expect(FoodSafetyAllergenGroup.values, hasLength(14));
      expect(
        FoodSafetyAllergenGroup.values.map((group) => group.profileKey),
        containsAll(<String>[
          'gluten',
          'crustaceans',
          'eggs',
          'fish',
          'peanuts',
          'soy',
          'milk',
          'nuts',
          'celery',
          'mustard',
          'sesame',
          'sulphites',
          'lupin',
          'molluscs',
        ]),
      );
    });

    test('matches exact common English and German aliases for every group', () {
      const samples = <String, String>{
        'Weizenmalz': 'gluten',
        'Garnelen': 'crustaceans',
        'Eigelb': 'eggs',
        'Thunfisch': 'fish',
        'Erdnüsse': 'peanuts',
        'Sojalecithin': 'soy',
        'Milchpulver': 'milk',
        'Haselnüsse': 'nuts',
        'Knollensellerie': 'celery',
        'Senfsamen': 'mustard',
        'Sesamsamen': 'sesame',
        'Schwefeldioxid': 'sulphites',
        'Lupinenmehl': 'lupin',
        'Muscheln': 'molluscs',
      };

      for (final sample in samples.entries) {
        final match = FoodSafetyVocabulary.matchLabel(
          'Zutaten: ${sample.key}',
          profileKeys: [sample.value],
        );

        expect(match.matchedProfiles, {sample.value}, reason: sample.key);
        expect(match.hasTraceMatch, isFalse, reason: sample.key);
      }
    });

    test('recognizes gluten cereal and derivative aliases exactly', () {
      for (final term in [
        'malt extract',
        'Malzextrakt',
        'seitan',
        'spelt',
        'Dinkel',
        'kamut',
        'Khorasan',
        'bulgur',
      ]) {
        final match = FoodSafetyVocabulary.matchLabel(
          'Ingredients: $term',
          profileKeys: const ['gluten'],
        );

        expect(match.matchedProfiles, const {'gluten'}, reason: term);
      }
    });

    test('recognizes English and German trace phrases without clearing them', () {
      final english = FoodSafetyVocabulary.matchLabel(
        'May contain traces of peanuts and sesame.',
        profileKeys: const ['peanuts', 'sesame'],
      );
      final german = FoodSafetyVocabulary.matchLabel(
        'Kann Spuren von Erdnüssen enthalten.',
        profileKeys: const ['peanuts'],
      );

      expect(english.hasTracePhrase, isTrue);
      expect(english.matchedTerms, containsAll(<String>[
        'trace:peanuts',
        'trace:sesame',
      ]));
      expect(german.hasTracePhrase, isTrue);
      expect(german.matchedTerms, contains('trace:erdnuessen'));
    });

    test('does not mark an ordinary ingredient as a trace from another line', () {
      final match = FoodSafetyVocabulary.matchLabel(
        'May contain peanuts. Ingredients: milk.',
        profileKeys: const ['peanuts', 'milk'],
      );

      expect(match.matchedTerms, contains('trace:peanuts'));
      expect(match.matchedTerms, contains('milk'));
    });

    test('reports single-digit OCR lookalikes separately from conflicts', () {
      final match = FoodSafetyVocabulary.matchLabel(
        'Ingredients: wh3at, m1lk',
        profileKeys: const ['gluten', 'milk'],
      );

      expect(match.matchedProfiles, isEmpty);
      expect(match.matchedTerms, isEmpty);
      expect(match.hasOcrAmbiguity, isTrue);
      expect(
        match.ocrAmbiguities
            .map((ambiguity) => (
                  ambiguity.profileKey,
                  ambiguity.observedToken,
                  ambiguity.suggestedTerm,
                ))
            .toSet(),
        containsAll(<(String, String, String)>{
          ('gluten', 'wh3at', 'wheat'),
          ('milk', 'm1lk', 'milk'),
        }),
      );
    });

    test('does not use fuzzy matching for ordinary typos or multiple digits', () {
      final match = FoodSafetyVocabulary.matchLabel(
        'Ingredients: wheaf, wh33t, m1lks, e220',
        profileKeys: const ['gluten', 'milk', 'sulphites'],
      );

      expect(match.hasOcrAmbiguity, isFalse);
      expect(match.matchedProfiles, const {'sulphites'});
      expect(match.matchedTerms, contains('e220'));
    });

    test('negative claims never create conflicts but positive terms still win', () {
      final claimsOnly = FoodSafetyVocabulary.matchLabel(
        'Gluten-free. Frei von Milch. Lactose free. Free from gluten and wheat.',
        profileKeys: const ['gluten', 'milk'],
      );
      final contradiction = FoodSafetyVocabulary.matchLabel(
        'Glutenfrei. Ingredients: wheat flour. May contain malt.',
        profileKeys: const ['gluten'],
      );
      final negatedClaim = FoodSafetyVocabulary.matchLabel(
        'Not gluten-free.',
        profileKeys: const ['gluten'],
      );

      expect(claimsOnly.matchedProfiles, isEmpty);
      expect(claimsOnly.matchedTerms, isEmpty);
      expect(contradiction.matchedProfiles, const {'gluten'});
      expect(contradiction.matchedTerms, contains('wheat'));
      expect(contradiction.matchedTerms, contains('trace:malt'));
      expect(negatedClaim.matchedTerms, contains('gluten'));
    });

    test('uses token boundaries and ignores unsupported profile keys', () {
      final substring = FoodSafetyVocabulary.matchLabel(
        'Ingredients: peanutbutterflavour',
        profileKeys: const ['peanuts'],
      );
      final unsupported = FoodSafetyVocabulary.matchLabel(
        'Ingredients: peanut',
        profileKeys: const ['not-a-profile'],
      );

      expect(substring.matchedProfiles, isEmpty);
      expect(unsupported.matchedProfiles, isEmpty);
      expect(FoodSafetyVocabulary.supportsProfileKey('peanuts'), isTrue);
      expect(FoodSafetyVocabulary.supportsProfileKey('cashew'), isFalse);
    });
  });
}
