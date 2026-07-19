import 'dart:convert';

import 'food_safety_screening.dart';
import 'models.dart';

bool isPlausibleMealEntryQuantity(double grams) =>
    grams.isFinite && grams > 0 && grams <= 5000;

/// A conservative, local-only review for food diary entries.
///
/// This intentionally reports the limits of the available product and profile
/// data. It is not a suitability decision and never marks a food as safe.
enum MealEntrySafetyStatus {
  foodUnavailable,
  profileUnavailable,
  profileNotConfigured,
  conflict,
  unclear,
  noListedConflict,
}

/// A local acknowledgement tied to the exact profile and product data that was
/// shown before a diary entry is persisted.
///
/// It is deliberately not a safety decision. Its sole purpose is to prevent a
/// confirmation for stale data from being reused after the profile or a food
/// record has changed.
class MealEntryAcknowledgement {
  const MealEntryAcknowledgement(
    this.confirmationFingerprint, {
    this.acknowledgedUnsupportedEatingProfile = false,
  });

  factory MealEntryAcknowledgement.forReview(
    MealEntrySafetyReview review, {
    bool acknowledgedUnsupportedEatingProfile = false,
  }) => MealEntryAcknowledgement(
    review.confirmationFingerprint,
    acknowledgedUnsupportedEatingProfile:
        acknowledgedUnsupportedEatingProfile,
  );

  final String confirmationFingerprint;

  /// Keeps an unsupported eating-profile acknowledgement intentional at the
  /// durable-write boundary, rather than treating the generic review token as
  /// sufficient by itself.
  final bool acknowledgedUnsupportedEatingProfile;
}

/// Returned when a caller must show the current local review before saving.
class MealEntryReviewRequired implements Exception {
  const MealEntryReviewRequired(this.review);

  final MealEntrySafetyReview review;

  @override
  String toString() =>
      'MealEntryReviewRequired(${review.confirmationFingerprint})';
}

/// The persistence boundary shared by every way a meal can be logged.
///
/// UI code may render a review, but only this gate decides whether the current
/// review is sufficient to write a diary entry.
class MealEntryPersistenceGate {
  const MealEntryPersistenceGate._();

  static void validateItems(List<MealItem> items) {
    if (items.isEmpty) {
      throw ArgumentError.value(items, 'items', 'cannot be empty');
    }
    if (items.any((item) => item.hasUnconfirmedPhotoAmount)) {
      throw ArgumentError.value(
        items,
        'items',
        'photo fallback amounts must be confirmed in the meal form',
      );
    }
    if (items.any((item) => !isPlausibleMealEntryQuantity(item.grams))) {
      throw ArgumentError.value(
        items,
        'items',
        'every quantity must be finite and between 0 and 5000',
      );
    }
  }

  static void requireCurrentAcknowledgement(
    MealEntrySafetyReview review,
    MealEntryAcknowledgement? acknowledgement,
  ) {
    if (!review.canSave ||
        (review.requiresExplicitConfirmation &&
            acknowledgement?.confirmationFingerprint !=
                review.confirmationFingerprint) ||
        (review.hasUnsupportedEatingProfile &&
            acknowledgement?.acknowledgedUnsupportedEatingProfile != true)) {
      throw MealEntryReviewRequired(review);
    }
  }
}

class MealEntryFoodReview {
  const MealEntryFoodReview({
    required this.food,
    required this.status,
    required this.totalGrams,
    this.matchedProfiles = const {},
    this.matchedTags = const {},
    this.hasUnsupportedEatingProfile = false,
  });

  final Food food;
  final MealEntrySafetyStatus status;
  final double totalGrams;
  final Set<String> matchedProfiles;
  final Set<String> matchedTags;

  /// The selected eating profile cannot be screened from the current local
  /// product data. A declared allergen conflict remains separately reported
  /// through [status] and [matchedTags].
  final bool hasUnsupportedEatingProfile;

  bool get needsAttention => status != MealEntrySafetyStatus.noListedConflict;
}

class MealEntrySafetyReview {
  const MealEntrySafetyReview({
    required this.profileAvailable,
    required this.profileFingerprint,
    required this.foods,
  });

  /// A missing/loading profile prevents saving because no current review can
  /// be made against it.
  final bool profileAvailable;
  final String profileFingerprint;
  final List<MealEntryFoodReview> foods;

  bool get hasUnavailableFood =>
      foods.any((food) => food.status == MealEntrySafetyStatus.foodUnavailable);

  bool get canSave => profileAvailable && !hasUnavailableFood;

  bool get hasUnsupportedEatingProfile =>
      foods.any((food) => food.hasUnsupportedEatingProfile);

  bool get needsReview =>
      !canSave ||
      hasUnsupportedEatingProfile ||
      foods.any((food) => food.needsAttention);

  bool get requiresExplicitConfirmation =>
      canSave &&
      (hasUnsupportedEatingProfile ||
          foods.any((food) => food.needsAttention));

  bool get hasConflicts =>
      foods.any((food) => food.status == MealEntrySafetyStatus.conflict);

  bool get hasUnclearData =>
      foods.any((food) => food.status == MealEntrySafetyStatus.unclear);

  bool get hasProfileWithoutCriteria => foods.any(
    (food) => food.status == MealEntrySafetyStatus.profileNotConfigured,
  );

  /// Detects a profile/data refresh while the confirmation sheet was open.
  /// A changed review must be shown again rather than silently saved.
  String get confirmationFingerprint => jsonEncode({
    'version': 5,
    'profileAvailable': profileAvailable,
    'profile': profileFingerprint,
    'hasUnsupportedEatingProfile': hasUnsupportedEatingProfile,
    'foods': [
      for (final food in foods)
        {
          'food': _foodFingerprint(food.food),
          'status': food.status.name,
          'grams': food.totalGrams,
          'profiles': food.matchedProfiles.toList()..sort(),
          'tags': food.matchedTags.toList()..sort(),
          'hasUnsupportedEatingProfile': food.hasUnsupportedEatingProfile,
        },
    ],
  });

  static Object _foodFingerprint(Food food) => {
    'id': food.id,
    'name': food.name,
    'allergenDataAvailable': food.allergenDataAvailable,
    'hasLocalAllergenReviewAuthority':
        food.hasLocalAllergenReviewAuthority,
    'allergenTags': food.allergenTags.toList()..sort(),
    'traceTags': food.traceTags.toList()..sort(),
    'ingredientAnalysisTags': food.ingredientAnalysisTags.toList()..sort(),
    'safetyCategories': food.safetyCategories.toList()..sort(),
    'confidence': food.confidence.name,
    'source': food.source,
    'barcode': food.barcode,
    'allergenDataVersion': food.allergenDataVersion,
    'allergenDataExplicitlyReviewed': food.allergenDataExplicitlyReviewed,
    'allergenDataSourceArraysComplete': food.allergenDataSourceArraysComplete,
    'reviewedProductGtin': food.reviewedProductGtin,
  };
}

class MealEntrySafetyReviewService {
  const MealEntrySafetyReviewService([
    this._screening = const FoodSafetyScreening(),
  ]);

  final FoodSafetyScreening _screening;

  MealEntrySafetyReview assess({
    required Iterable<MealItem> items,
    required UserProfile? profile,
    Set<String> unavailableFoodIds = const {},
  }) {
    final entryItems = items.toList(growable: false);
    MealEntryPersistenceGate.validateItems(entryItems);
    final foodGroups = _foodGroups(entryItems);
    if (profile == null) {
      return MealEntrySafetyReview(
        profileAvailable: false,
        profileFingerprint: _profileFingerprint(null),
        foods: foodGroups.values
            .map(
              (items) => MealEntryFoodReview(
                food: items.first.food,
                status: MealEntrySafetyStatus.profileUnavailable,
                totalGrams: _totalGrams(items),
              ),
            )
            .toList(growable: false),
      );
    }

    return MealEntrySafetyReview(
      profileAvailable: true,
      profileFingerprint: _profileFingerprint(profile),
      foods: foodGroups.values
          .map(
            (items) => unavailableFoodIds.contains(items.first.food.id)
                ? MealEntryFoodReview(
                    food: items.first.food,
                    status: MealEntrySafetyStatus.foodUnavailable,
                    totalGrams: _totalGrams(items),
                  )
                : _assessFoodGroup(items, profile),
          )
          .toList(growable: false),
    );
  }

  MealEntryFoodReview _assessFoodGroup(
    List<MealItem> items,
    UserProfile profile,
  ) {
    final reviews = items
        .map((item) {
          final assessment = _screening.assess(item.food, profile);
          return MealEntryFoodReview(
            food: item.food,
            status: switch (assessment.verdict) {
              ShoppingVerdict.notConfigured =>
                MealEntrySafetyStatus.profileNotConfigured,
              ShoppingVerdict.conflict => MealEntrySafetyStatus.conflict,
              ShoppingVerdict.unclear => MealEntrySafetyStatus.unclear,
              ShoppingVerdict.noListedAllergens =>
                MealEntrySafetyStatus.noListedConflict,
            },
            totalGrams: item.grams,
            matchedProfiles: assessment.matchedProfiles,
            matchedTags: assessment.matchedTags,
            hasUnsupportedEatingProfile:
                assessment.hasUnsupportedEatingProfile,
          );
        })
        .toList(growable: false);
    final mostCautious = reviews.reduce(
      (current, candidate) =>
          _priority(candidate.status) > _priority(current.status)
          ? candidate
          : current,
    );
    return MealEntryFoodReview(
      food: items.first.food,
      status: mostCautious.status,
      totalGrams: _totalGrams(items),
      matchedProfiles: {
        for (final review in reviews) ...review.matchedProfiles,
      },
      matchedTags: {for (final review in reviews) ...review.matchedTags},
      hasUnsupportedEatingProfile:
          reviews.any((review) => review.hasUnsupportedEatingProfile),
    );
  }

  double _totalGrams(Iterable<MealItem> items) =>
      items.fold(0, (total, item) => total + item.grams);

  Map<String, List<MealItem>> _foodGroups(Iterable<MealItem> items) {
    final foodsByKey = <String, List<MealItem>>{};
    var unnamedIndex = 0;
    for (final item in items) {
      final id = item.food.id.trim();
      final key = id.isEmpty ? 'unnamed-${unnamedIndex++}' : id;
      foodsByKey.putIfAbsent(key, () => []).add(item);
    }
    return foodsByKey;
  }

  String _profileFingerprint(UserProfile? profile) => jsonEncode(
    profile == null
        ? null
        : {
            'id': profile.id,
            'diet': profile.diet,
            'allergies': profile.allergies.toList()..sort(),
            'safetyFlags': profile.safetyFlags.toList()..sort(),
            'completed': profile.completed,
          },
  );

  int _priority(MealEntrySafetyStatus status) => switch (status) {
    MealEntrySafetyStatus.foodUnavailable => 5,
    MealEntrySafetyStatus.profileUnavailable => 4,
    MealEntrySafetyStatus.conflict => 3,
    MealEntrySafetyStatus.unclear => 2,
    MealEntrySafetyStatus.profileNotConfigured => 1,
    MealEntrySafetyStatus.noListedConflict => 0,
  };
}
