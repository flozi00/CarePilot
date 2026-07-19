import 'dart:convert';

import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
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
    'only reports no listed allergens when data is explicitly available',
    () {
      final result = const FoodSafetyScreening().assess(food(), profile);

      expect(result.verdict, ShoppingVerdict.noListedAllergens);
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
}
