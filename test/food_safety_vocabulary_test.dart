import 'package:carepilot/core/domain/food_safety_vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FoodSafetyVocabulary', () {
    test('keeps a versioned vocabulary for all 14 EU FIC allergen groups', () {
      expect(FoodSafetyVocabulary.currentVersion, 3);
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

    test(
      'matches regulated allergen names across common EU label languages',
      () {
        const samples = <String, String>{
          'Blé': 'gluten',
          'Crostacei': 'crustaceans',
          'Huevos': 'eggs',
          'Poisson': 'fish',
          'Pinda': 'peanuts',
          'Sojabonen': 'soy',
          'Latte': 'milk',
          'Frutos de cáscara': 'nuts',
          'Céleri': 'celery',
          'Mostaza': 'mustard',
          'Sésamo': 'sesame',
          'Anidride solforosa': 'sulphites',
          'Altramuces': 'lupin',
          'Weekdieren': 'molluscs',
        };

        for (final sample in samples.entries) {
          final match = FoodSafetyVocabulary.matchLabel(
            'Ingredientes: ${sample.key}',
            profileKeys: [sample.value],
          );

          expect(match.matchedProfiles, {sample.value}, reason: sample.key);
        }
      },
    );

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

    test(
      'recognizes English and German trace phrases without clearing them',
      () {
        final english = FoodSafetyVocabulary.matchLabel(
          'May contain traces of peanuts and sesame.',
          profileKeys: const ['peanuts', 'sesame'],
        );
        final german = FoodSafetyVocabulary.matchLabel(
          'Kann Spuren von Erdnüssen enthalten.',
          profileKeys: const ['peanuts'],
        );

        expect(english.hasTracePhrase, isTrue);
        expect(
          english.matchedTerms,
          containsAll(<String>['trace:peanuts', 'trace:sesame']),
        );
        expect(german.hasTracePhrase, isTrue);
        expect(german.matchedTerms, contains('trace:erdnuessen'));
      },
    );

    test('recognizes multilingual trace phrases and negative claims', () {
      final spanishTrace = FoodSafetyVocabulary.matchLabel(
        'Puede contener trazas de cacahuetes.',
        profileKeys: const ['peanuts'],
      );
      final italianClaim = FoodSafetyVocabulary.matchLabel(
        'Senza latte e uova.',
        profileKeys: const ['milk', 'eggs'],
      );
      final frenchClaim = FoodSafetyVocabulary.matchLabel(
        'Sans blé et arachides.',
        profileKeys: const ['gluten', 'peanuts'],
      );

      expect(spanishTrace.matchedTerms, contains('trace:cacahuetes'));
      expect(italianClaim.matchedTerms, isEmpty);
      expect(frenchClaim.matchedTerms, isEmpty);
    });

    test(
      'matches bounded custom terms exactly without manufacturing safety',
      () {
        final declared = FoodSafetyVocabulary.matchLabel(
          'Ingredients: histamine, salt',
          profileKeys: const [],
          customTerms: const ['Histamin', 'histamine'],
        );
        final trace = FoodSafetyVocabulary.matchLabel(
          'Puede contener trazas de histamina.',
          profileKeys: const [],
          customTerms: const ['histamina'],
        );
        final negativeClaim = FoodSafetyVocabulary.matchLabel(
          'Sans histamine. Histaminfrei.',
          profileKeys: const [],
          customTerms: const ['histamine', 'Histamin'],
        );

        expect(declared.matchedTerms, const {'histamine'});
        expect(trace.matchedTerms, const {'trace:histamina'});
        expect(negativeClaim.matchedTerms, isEmpty);
        expect(FoodSafetyVocabulary.canUseCustomTerm('alpha-gal'), isTrue);
        expect(FoodSafetyVocabulary.canUseCustomTerm('x'), isFalse);
      },
    );

    test(
      'does not mark an ordinary ingredient as a trace from another line',
      () {
        final match = FoodSafetyVocabulary.matchLabel(
          'May contain peanuts. Ingredients: milk.',
          profileKeys: const ['peanuts', 'milk'],
        );

        expect(match.matchedTerms, contains('trace:peanuts'));
        expect(match.matchedTerms, contains('milk'));
      },
    );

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
            .map(
              (ambiguity) => (
                ambiguity.profileKey,
                ambiguity.observedToken,
                ambiguity.suggestedTerm,
              ),
            )
            .toSet(),
        containsAll(<(String, String, String)>{
          ('gluten', 'wh3at', 'wheat'),
          ('milk', 'm1lk', 'milk'),
        }),
      );
    });

    test(
      'does not use fuzzy matching for ordinary typos or multiple digits',
      () {
        final match = FoodSafetyVocabulary.matchLabel(
          'Ingredients: wheaf, wh33t, m1lks, e220',
          profileKeys: const ['gluten', 'milk', 'sulphites'],
        );

        expect(match.hasOcrAmbiguity, isFalse);
        expect(match.matchedProfiles, const {'sulphites'});
        expect(match.matchedTerms, contains('e220'));
      },
    );

    test(
      'negative claims never create conflicts but positive terms still win',
      () {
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
      },
    );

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
