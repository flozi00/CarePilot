import 'dart:convert';

import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/core/domain/models.dart';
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

  Food food({
    List<String> allergens = const [],
    List<String> traces = const [],
    bool dataAvailable = true,
    String source = FoodAllergenMetadata.reviewedOpenFoodFactsSource,
    int? version,
    String? barcode = '4001234567891',
    String? reviewedProductGtin = '4001234567891',
  }) => Food(
    id: 'food',
    name: 'Test food',
    energyKcal: 100,
    proteinG: 1,
    carbsG: 1,
    fatG: 1,
    fiberG: 1,
    confidence: DataConfidence.manufacturer,
    source: source,
    barcode: barcode,
    allergenTags: allergens,
    traceTags: traces,
    allergenDataAvailable: dataAvailable,
    allergenDataVersion:
        version ?? (dataAvailable ? FoodAllergenMetadata.currentVersion : 0),
    allergenDataExplicitlyReviewed: dataAvailable,
    allergenDataSourceArraysComplete: dataAvailable,
    reviewedProductGtin: reviewedProductGtin,
  );

  test('returns a conflict for a relevant declared allergen', () {
    final result = const FoodSafetyScreening().assess(
      food(allergens: const ['en:gluten']),
      profile,
    );

    expect(result.verdict, ShoppingVerdict.conflict);
    expect(result.matchedProfiles, contains('gluten'));
  });

  test('returns unclear when allergen metadata is unavailable', () {
    final result = const FoodSafetyScreening().assess(
      food(dataAvailable: false),
      profile,
    );

    expect(result.verdict, ShoppingVerdict.unclear);
  });

  test('still reports a declared conflict when metadata is incomplete', () {
    final result = const FoodSafetyScreening().assess(
      food(allergens: const ['en:soybeans'], dataAvailable: false),
      const UserProfile(
        id: 'soy-profile',
        goal: 'wellbeing',
        diet: 'mixed',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
        allergies: ['soy'],
      ),
    );

    expect(result.verdict, ShoppingVerdict.conflict);
    expect(result.matchedProfiles, contains('soy'));
  });

  test(
    'fails closed for malformed persisted source arrays despite current proof',
    () {
      for (final arrays
          in <({List<Object?> allergenTags, List<Object?> traceTags})>[
            (allergenTags: ['en:gluten', false], traceTags: []),
            (allergenTags: [], traceTags: ['en:gluten', false]),
          ]) {
        final stored = Food.fromMap({
          'id': 'stored-food',
          'name': 'Stored food',
          'barcode': '4001234567891',
          'energy_kcal': 100,
          'protein_g': 1,
          'carbs_g': 1,
          'fat_g': 1,
          'fiber_g': 1,
          'micronutrients_json': '{}',
          'metadata_json': jsonEncode({
            'allergenTags': arrays.allergenTags,
            'traceTags': arrays.traceTags,
            'allergenDataAvailable': true,
            'allergenDataVersion': FoodAllergenMetadata.currentVersion,
            'allergenDataExplicitlyReviewed': true,
            'allergenDataSourceArraysComplete': true,
            'reviewedProductGtin': '4001234567891',
          }),
          'confidence': 'manufacturer',
          'source': FoodAllergenMetadata.reviewedOpenFoodFactsSource,
        });

        final result = const FoodSafetyScreening().assess(stored, profile);

        expect(stored.allergenDataAvailable, isFalse);
        expect(result.verdict, ShoppingVerdict.conflict);
        expect(result.matchedProfiles, contains('gluten'));
      }
    },
  );

  test(
    'does not trust a complete public tuple without local repository authority',
    () {
      final result = const FoodSafetyScreening().assess(food(), profile);

      expect(result.verdict, ShoppingVerdict.unclear);
    },
  );

  test('fails closed for stale, mismatched, or malformed review proof', () {
    for (final candidate in [
      food(version: 3),
      food(reviewedProductGtin: '4001234567884'),
      food(reviewedProductGtin: 'not-a-gtin'),
      food(barcode: null),
      food(source: 'Open Food Facts text search (user-reviewed)'),
    ]) {
      expect(
        const FoodSafetyScreening().assess(candidate, profile).verdict,
        ShoppingVerdict.unclear,
      );
    }
  });

  test('retains declared conflicts when the review proof is malformed', () {
    final result = const FoodSafetyScreening().assess(
      food(allergens: const ['en:gluten'], reviewedProductGtin: 'not-a-gtin'),
      profile,
    );

    expect(result.verdict, ShoppingVerdict.conflict);
    expect(result.matchedTags, contains('en:gluten'));
  });

  test(
    'does not trust a publicly constructed green flag without review proof',
    () {
      const forged = Food(
        id: 'forged',
        name: 'Forged food',
        energyKcal: 100,
        proteinG: 1,
        carbsG: 1,
        fatG: 1,
        fiberG: 1,
        confidence: DataConfidence.manufacturer,
        source: 'test',
        allergenDataAvailable: true,
      );

      expect(
        const FoodSafetyScreening().assess(forged, profile).verdict,
        ShoppingVerdict.unclear,
      );
    },
  );

  test(
    'screens every supported allergy group and fails closed for unknown ones',
    () {
      final mustardProfile = const UserProfile(
        id: 'mustard-profile',
        goal: 'wellbeing',
        diet: 'mixed',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
        allergies: ['mustard'],
      );
      final unknownProfile = const UserProfile(
        id: 'unknown-profile',
        goal: 'wellbeing',
        diet: 'mixed',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
        allergies: ['nightshade'],
      );
      final cashewProfile = const UserProfile(
        id: 'cashew-profile',
        goal: 'wellbeing',
        diet: 'mixed',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
        allergies: ['cashew'],
      );

      expect(
        const FoodSafetyScreening()
            .assess(food(allergens: const ['en:mustard']), mustardProfile)
            .verdict,
        ShoppingVerdict.conflict,
      );
      expect(
        const FoodSafetyScreening().assess(food(), unknownProfile).verdict,
        ShoppingVerdict.unclear,
      );
      final cashewConflict = const FoodSafetyScreening().assess(
        food(allergens: const ['en:cashew']),
        cashewProfile,
      );
      expect(cashewConflict.verdict, ShoppingVerdict.conflict);
      expect(cashewConflict.matchedProfiles, contains('nuts'));
      final negativeClaimTag = const FoodSafetyScreening().assess(
        food(allergens: const ['en:gluten-free']),
        profile,
      );
      expect(negativeClaimTag.verdict, ShoppingVerdict.unclear);
      expect(negativeClaimTag.matchedTags, isEmpty);
    },
  );

  test('activates the persisted German and English diet labels', () {
    final screening = const FoodSafetyScreening();
    for (final (diet, allergen) in <(String, String)>[
      ('Glutenfrei / Zöliakie', 'en:gluten'),
      ('Gluten-free / Celiac disease', 'en:gluten'),
      ('Gluten-free / Coeliac disease', 'en:gluten'),
      ('Laktosefrei', 'en:milk'),
      ('Lactose-free', 'en:milk'),
    ]) {
      final result = screening.assess(
        food(allergens: [allergen]),
        UserProfile(
          id: diet,
          goal: 'wellbeing',
          diet: diet,
          activityLevel: 'moderate',
          caloriesVisible: false,
          completed: true,
        ),
      );

      expect(result.verdict, ShoppingVerdict.conflict, reason: diet);
    }
  });

  test(
    'keeps unsupported selected eating profiles unclear instead of unconfigured',
    () {
      const screening = FoodSafetyScreening();
      for (final diet in <String>[
        'Vegetarisch',
        'Vegan',
        'Tyraminarm',
        'Vitamin-K-konstant',
        'Andere',
        '植物性',
      ]) {
        final unsupportedProfile = UserProfile(
          id: diet,
          goal: 'wellbeing',
          diet: diet,
          activityLevel: 'moderate',
          caloriesVisible: false,
          completed: true,
        );

        final product = screening.assess(food(), unsupportedProfile);
        final label = screening.assessLabelText(
          'Ingredients: water, salt',
          unsupportedProfile,
        );

        expect(product.verdict, ShoppingVerdict.unclear, reason: diet);
        expect(product.hasUnsupportedEatingProfile, isTrue, reason: diet);
        expect(label.verdict, ShoppingVerdict.unclear, reason: diet);
        expect(label.hasUnsupportedEatingProfile, isTrue, reason: diet);
      }
    },
  );

  test('preserves supported allergen conflicts beside an unsupported diet', () {
    const profileWithBoth = UserProfile(
      id: 'vegan-gluten',
      goal: 'wellbeing',
      diet: 'Vegan',
      activityLevel: 'moderate',
      caloriesVisible: false,
      completed: true,
      allergies: ['gluten'],
    );
    final product = const FoodSafetyScreening().assess(
      food(allergens: const ['en:gluten']),
      profileWithBoth,
    );
    final label = const FoodSafetyScreening().assessLabelText(
      'Ingredients: wheat flour',
      profileWithBoth,
    );

    expect(product.verdict, ShoppingVerdict.conflict);
    expect(product.hasUnsupportedEatingProfile, isTrue);
    expect(product.matchedTags, contains('en:gluten'));
    expect(label.verdict, ShoppingVerdict.conflict);
    expect(label.hasUnsupportedEatingProfile, isTrue);
    expect(label.matchedTerms, contains('wheat'));
  });

  test('does not allow a forged unsupported-profile result to be green', () {
    final product = ShoppingAssessment(
      verdict: ShoppingVerdict.noListedAllergens,
      matchedProfiles: const {},
      matchedTags: const {},
      hasUnsupportedEatingProfile: true,
    );
    final label = LabelSafetyAssessment(
      verdict: ShoppingVerdict.noListedAllergens,
      matchedProfiles: const {},
      matchedTerms: const {},
      hasUnsupportedEatingProfile: true,
    );
    const unconfigured = ShoppingAssessment(
      verdict: ShoppingVerdict.notConfigured,
      matchedProfiles: <String>{},
      matchedTags: <String>{},
      hasUnsupportedEatingProfile: true,
    );

    expect(product.verdict, ShoppingVerdict.unclear);
    expect(label.verdict, ShoppingVerdict.unclear);
    expect(unconfigured.verdict, ShoppingVerdict.unclear);
  });

  test(
    'keeps blank and baseline diets as unconfigured rather than unsupported',
    () {
      const screening = FoodSafetyScreening();
      for (final diet in <String>[
        '',
        'Mischkost',
        'mixed',
        'balanced',
        'Omnivore',
        'Keine Angabe',
      ]) {
        final result = screening.assess(
          food(),
          UserProfile(
            id: diet,
            goal: 'wellbeing',
            diet: diet,
            activityLevel: 'moderate',
            caloriesVisible: false,
            completed: true,
          ),
        );

        expect(result.verdict, ShoppingVerdict.notConfigured, reason: diet);
        expect(result.hasUnsupportedEatingProfile, isFalse, reason: diet);
      }
    },
  );

  test(
    'OCR label screening escalates a trace warning but never clears a label',
    () {
      final screening = const FoodSafetyScreening();
      final trace = screening.assessLabelText(
        'Kann Spuren von Erdnuss enthalten.',
        const UserProfile(
          id: 'peanut',
          goal: 'wellbeing',
          diet: 'mixed',
          activityLevel: 'moderate',
          caloriesVisible: false,
          completed: true,
          allergies: ['Erdnuss'],
        ),
      );
      final noMatch = screening.assessLabelText(
        'Zutaten: Wasser, Salz',
        profile,
      );

      expect(trace.verdict, ShoppingVerdict.conflict);
      expect(trace.isTraceMatch, isTrue);
      expect(noMatch.verdict, ShoppingVerdict.unclear);
    },
  );

  test('label claims do not mask or fabricate gluten conflicts', () {
    final screening = const FoodSafetyScreening();
    final claimOnly = screening.assessLabelText(
      'Gluten-free. Glutenfrei.',
      profile,
    );
    final declared = screening.assessLabelText(
      'Ingredients: seitan, water.',
      profile,
    );
    final trace = screening.assessLabelText(
      'Gluten-free. May contain malt.',
      profile,
    );

    expect(claimOnly.verdict, ShoppingVerdict.unclear);
    expect(claimOnly.matchedTerms, isEmpty);
    expect(declared.verdict, ShoppingVerdict.conflict);
    expect(declared.matchedTerms, contains('seitan'));
    expect(trace.verdict, ShoppingVerdict.conflict);
    expect(trace.matchedTerms, contains('trace:malt'));
  });

  test('custom multilingual label alarms turn red only on a printed match', () {
    const customProfile = UserProfile(
      id: 'custom-label-alarms',
      goal: 'wellbeing',
      diet: 'mixed',
      activityLevel: 'moderate',
      caloriesVisible: false,
      completed: true,
      allergies: ['Histamin', 'histamine', 'histamina'],
    );
    const screening = FoodSafetyScreening();

    final declared = screening.assessLabelText(
      'Ingredients: water, histamine, salt',
      customProfile,
    );
    final translatedTrace = screening.assessLabelText(
      'Puede contener trazas de histamina.',
      customProfile,
    );
    final absent = screening.assessLabelText(
      'Ingredients: water, salt',
      customProfile,
    );

    expect(declared.verdict, ShoppingVerdict.conflict);
    expect(declared.matchedTerms, contains('histamine'));
    expect(translatedTrace.verdict, ShoppingVerdict.conflict);
    expect(translatedTrace.matchedTerms, contains('trace:histamina'));
    expect(absent.verdict, ShoppingVerdict.unclear);
  });

  test('resolves configured chips and legacy multilingual profile values', () {
    const screening = FoodSafetyScreening();

    expect(screening.profileKeysForSelection('nuts'), const {'nuts'});
    expect(screening.profileKeysForSelection('Almendras'), const {'nuts'});
    expect(screening.profileKeysForSelection('Blé'), const {'gluten'});
    expect(screening.profileKeysForSelection('Histamin'), isEmpty);
  });

  test('OCR lookalikes keep a verified no-match label yellow', () {
    const ambiguousLabel =
        'Ingredients: wh3at flour, water, salt\n'
        'Nutrition information: per 100 g';
    const declaredConflictLabel =
        'Ingredients: wh3at flour, seitan, water, salt\n'
        'Nutrition information: per 100 g';
    final screening = const FoodSafetyScreening();
    final ambiguous = screening.assessLabelText(ambiguousLabel, profile);
    final declaredConflict = screening.assessLabelText(
      declaredConflictLabel,
      profile,
    );

    expect(ambiguous.verdict, ShoppingVerdict.unclear);
    expect(ambiguous.matchedTerms, isEmpty);
    expect(
      ambiguous.incompletenessReasons,
      contains(LabelCompletenessReason.ambiguousOcrAllergenTerm),
    );
    expect(declaredConflict.verdict, ShoppingVerdict.conflict);
    expect(declaredConflict.matchedTerms, contains('seitan'));
    expect(
      declaredConflict.incompletenessReasons,
      contains(LabelCompletenessReason.ambiguousOcrAllergenTerm),
    );
  });
}
