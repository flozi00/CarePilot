import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/meal_entry_safety_review.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const glutenProfile = UserProfile(
    id: 'profile',
    goal: 'wellbeing',
    diet: 'Glutenfrei',
    activityLevel: 'moderate',
    caloriesVisible: false,
    completed: true,
  );

  Food food({
    String id = 'food',
    List<String> allergens = const [],
    List<String> traces = const [],
    bool dataAvailable = true,
    String? reviewedProductGtin,
  }) => Food(
    id: id,
    name: 'Test food $id',
    energyKcal: 100,
    proteinG: 1,
    carbsG: 1,
    fatG: 1,
    fiberG: 1,
    confidence: DataConfidence.manufacturer,
    source: FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
    barcode: '4001234567891',
    allergenTags: allergens,
    traceTags: traces,
    allergenDataAvailable: dataAvailable,
    allergenDataVersion: dataAvailable
        ? FoodAllergenMetadata.currentVersion
        : 0,
    allergenDataExplicitlyReviewed: dataAvailable,
    allergenDataSourceArraysComplete: dataAvailable,
    reviewedProductGtin:
        reviewedProductGtin ?? (dataAvailable ? '4001234567891' : null),
  );

  test('requires confirmation for a declared profile conflict', () {
    final review = const MealEntrySafetyReviewService().assess(
      items: [
        MealItem(food: food(allergens: const ['en:gluten']), grams: 100),
      ],
      profile: glutenProfile,
    );

    expect(review.canSave, isTrue);
    expect(review.needsReview, isTrue);
    expect(review.requiresExplicitConfirmation, isTrue);
    expect(review.hasConflicts, isTrue);
    expect(review.foods.single.status, MealEntrySafetyStatus.conflict);
    expect(review.foods.single.matchedTags, contains('en:gluten'));
  });

  test('keeps missing allergen data unresolved', () {
    final review = const MealEntrySafetyReviewService().assess(
      items: [MealItem(food: food(dataAvailable: false), grams: 100)],
      profile: glutenProfile,
    );

    expect(review.canSave, isTrue);
    expect(review.hasUnclearData, isTrue);
    expect(review.requiresExplicitConfirmation, isTrue);
    expect(review.foods.single.status, MealEntrySafetyStatus.unclear);
  });

  test('does not save when the active profile is unavailable', () {
    final review = const MealEntrySafetyReviewService().assess(
      items: [MealItem(food: food(), grams: 100)],
      profile: null,
    );

    expect(review.profileAvailable, isFalse);
    expect(review.canSave, isFalse);
    expect(review.needsReview, isTrue);
    expect(review.requiresExplicitConfirmation, isFalse);
    expect(
      review.foods.single.status,
      MealEntrySafetyStatus.profileUnavailable,
    );
  });

  test('reviews duplicate foods once without hiding their concern', () {
    final duplicate = food(id: 'same-food', allergens: const ['en:gluten']);
    final review = const MealEntrySafetyReviewService().assess(
      items: [
        MealItem(food: duplicate, grams: 100),
        MealItem(food: duplicate, grams: 50),
      ],
      profile: glutenProfile,
    );

    expect(review.foods, hasLength(1));
    expect(review.foods.single.status, MealEntrySafetyStatus.conflict);
    expect(review.confirmationFingerprint, contains('"same-food"'));
    expect(review.foods.single.totalGrams, 150);
  });

  test('keeps the most cautious result for malformed duplicate IDs', () {
    final review = const MealEntrySafetyReviewService().assess(
      items: [
        MealItem(food: food(id: 'same-food'), grams: 100),
        MealItem(
          food: food(id: 'same-food', allergens: const ['en:gluten']),
          grams: 50,
        ),
      ],
      profile: glutenProfile,
    );

    expect(review.foods, hasLength(1));
    expect(review.foods.single.status, MealEntrySafetyStatus.conflict);
  });

  test('keeps a public complete no-match tuple unresolved without authority', () {
    final review = const MealEntrySafetyReviewService().assess(
      items: [MealItem(food: food(), grams: 100)],
      profile: glutenProfile,
    );

    expect(review.needsReview, isTrue);
    expect(review.foods.single.status, MealEntrySafetyStatus.unclear);
  });

  test('rejects non-finite and implausible meal quantities', () {
    expect(isPlausibleMealEntryQuantity(0), isFalse);
    expect(isPlausibleMealEntryQuantity(-1), isFalse);
    expect(isPlausibleMealEntryQuantity(5000.1), isFalse);
    expect(isPlausibleMealEntryQuantity(double.nan), isFalse);
    expect(isPlausibleMealEntryQuantity(double.infinity), isFalse);
    expect(isPlausibleMealEntryQuantity(100), isTrue);
  });

  test('persistence gate rejects unacknowledged and stale concerns', () {
    final initial = const MealEntrySafetyReviewService().assess(
      items: [
        MealItem(food: food(allergens: const ['en:gluten']), grams: 100),
      ],
      profile: glutenProfile,
    );
    final acknowledgement = MealEntryAcknowledgement.forReview(initial);

    expect(
      () =>
          MealEntryPersistenceGate.requireCurrentAcknowledgement(initial, null),
      throwsA(isA<MealEntryReviewRequired>()),
    );
    expect(
      () => MealEntryPersistenceGate.requireCurrentAcknowledgement(
        initial,
        acknowledgement,
      ),
      returnsNormally,
    );

    final changed = const MealEntrySafetyReviewService().assess(
      items: [
        MealItem(
          food: food(
            allergens: const ['en:gluten'],
            reviewedProductGtin: '4001234567884',
          ),
          grams: 100,
        ),
      ],
      profile: glutenProfile,
    );
    expect(
      () => MealEntryPersistenceGate.requireCurrentAcknowledgement(
        changed,
        acknowledgement,
      ),
      throwsA(isA<MealEntryReviewRequired>()),
    );
  });

  test('profile-without-criteria still needs a matching acknowledgement', () {
    const profileWithoutCriteria = UserProfile(
      id: 'profile',
      goal: 'wellbeing',
      diet: 'balanced',
      activityLevel: 'moderate',
      caloriesVisible: false,
      completed: true,
    );
    final review = const MealEntrySafetyReviewService().assess(
      items: [MealItem(food: food(), grams: 100)],
      profile: profileWithoutCriteria,
    );

    expect(review.hasProfileWithoutCriteria, isTrue);
    expect(review.requiresExplicitConfirmation, isTrue);
    expect(
      () =>
          MealEntryPersistenceGate.requireCurrentAcknowledgement(review, null),
      throwsA(isA<MealEntryReviewRequired>()),
    );
  });

  test(
    'requires a current acknowledgement for an unsupported eating profile',
    () {
      const unsupportedDietProfile = UserProfile(
        id: 'profile',
        goal: 'wellbeing',
        diet: 'Vegan',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      );
      final review = const MealEntrySafetyReviewService().assess(
        items: [MealItem(food: food(), grams: 100)],
        profile: unsupportedDietProfile,
      );

      expect(review.canSave, isTrue);
      expect(review.hasUnsupportedEatingProfile, isTrue);
      expect(review.hasProfileWithoutCriteria, isFalse);
      expect(review.hasUnclearData, isTrue);
      expect(review.requiresExplicitConfirmation, isTrue);
      expect(review.foods.single.hasUnsupportedEatingProfile, isTrue);
      expect(review.foods.single.status, MealEntrySafetyStatus.unclear);
      expect(
        () =>
            MealEntryPersistenceGate.requireCurrentAcknowledgement(review, null),
        throwsA(isA<MealEntryReviewRequired>()),
      );
      expect(
        () => MealEntryPersistenceGate.requireCurrentAcknowledgement(
          review,
          MealEntryAcknowledgement.forReview(review),
        ),
        throwsA(isA<MealEntryReviewRequired>()),
      );
      expect(
        () => MealEntryPersistenceGate.requireCurrentAcknowledgement(
          review,
          MealEntryAcknowledgement.forReview(
            review,
            acknowledgedUnsupportedEatingProfile: true,
          ),
        ),
        returnsNormally,
      );
    },
  );

  test(
    'unavailable products fail closed and quantities are checked centrally',
    () {
      final items = [MealItem(food: food(id: 'removed'), grams: 100)];
      final review = const MealEntrySafetyReviewService().assess(
        items: items,
        profile: glutenProfile,
        unavailableFoodIds: const {'removed'},
      );

      expect(review.hasUnavailableFood, isTrue);
      expect(review.canSave, isFalse);
      expect(
        () => MealEntryPersistenceGate.requireCurrentAcknowledgement(
          review,
          MealEntryAcknowledgement.forReview(review),
        ),
        throwsA(isA<MealEntryReviewRequired>()),
      );
      expect(
        () => MealEntryPersistenceGate.validateItems([
          MealItem(food: food(), grams: double.nan),
        ]),
        throwsArgumentError,
      );
      expect(
        () => MealEntryPersistenceGate.validateItems([
          MealItem(food: food(), grams: double.infinity),
        ]),
        throwsArgumentError,
      );
      expect(
        () => MealEntryPersistenceGate.validateItems([
          MealItem(
            food: food(),
            grams: 100,
            hasUnconfirmedPhotoAmount: true,
          ),
        ]),
        throwsArgumentError,
      );
    },
  );
}
