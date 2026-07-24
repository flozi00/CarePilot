import 'dart:convert';

import 'models.dart';

/// A local acknowledgement for a nutrition-total entry with no food identity.
///
/// Unlike a normal meal acknowledgement, this deliberately never represents
/// an allergen, ingredient, or medication-food review. It only proves that the
/// person saw the current limitation notice for these exact totals and profile.
class QuickNutritionAcknowledgement {
  const QuickNutritionAcknowledgement(this.confirmationFingerprint);

  factory QuickNutritionAcknowledgement.forReview(
    QuickNutritionReview review,
  ) => QuickNutritionAcknowledgement(review.confirmationFingerprint);

  final String confirmationFingerprint;
}

/// Thrown when a quick nutrition write needs a fresh local acknowledgement.
class QuickNutritionReviewRequired implements Exception {
  const QuickNutritionReviewRequired(this.review);

  final QuickNutritionReview review;

  @override
  String toString() =>
      'QuickNutritionReviewRequired(${review.confirmationFingerprint})';
}

/// The deliberate safety boundary for identity-free nutrition totals.
///
/// A quick entry can contribute only the values a person explicitly provides.
/// It can never establish ingredients, allergens, food categories, fibre,
/// micronutrients, or medication-food compatibility.
class QuickNutritionReview {
  const QuickNutritionReview({
    required this.entry,
    required this.profileAvailable,
    required this.profileFingerprint,
    required this.eatenAt,
    required this.slot,
    this.label,
  });

  final QuickNutritionEntry entry;
  final bool profileAvailable;
  final String profileFingerprint;
  final DateTime eatenAt;
  final MealSlot? slot;
  final String? label;

  bool get canSave => profileAvailable;

  /// Even a configured profile cannot make an identity-free total safe to
  /// screen. Always require a conscious acknowledgement before saving.
  bool get requiresExplicitConfirmation => canSave;

  bool get needsReview => true;

  /// Detects a profile or value change while the acknowledgement was open.
  String get confirmationFingerprint => jsonEncode({
    'version': 1,
    'profileAvailable': profileAvailable,
    'profile': profileFingerprint,
    // Keep this acknowledgement tied to every persisted detail. A record
    // moved to another day or meal slot changes its medication-food context,
    // even though it remains unable to identify foods.
    'eatenAt': eatenAt.toUtc().toIso8601String(),
    'slot': slot?.name,
    'label': label,
    'entry': {
      'energyKcal': entry.energyKcal,
      'proteinG': entry.proteinG,
      'carbsG': entry.carbsG,
      'fatG': entry.fatG,
    },
  });
}

/// Shared durable-write gate for quick nutrition entries.
class QuickNutritionPersistenceGate {
  const QuickNutritionPersistenceGate._();

  static void requireCurrentAcknowledgement(
    QuickNutritionReview review,
    QuickNutritionAcknowledgement? acknowledgement,
  ) {
    if (!review.canSave ||
        acknowledgement?.confirmationFingerprint !=
            review.confirmationFingerprint) {
      throw QuickNutritionReviewRequired(review);
    }
  }
}

class QuickNutritionReviewService {
  const QuickNutritionReviewService();

  QuickNutritionReview assess({
    required QuickNutritionEntry entry,
    required UserProfile? profile,
    required DateTime eatenAt,
    required MealSlot? slot,
    String? label,
  }) => QuickNutritionReview(
    entry: entry,
    profileAvailable: profile != null,
    profileFingerprint: _profileFingerprint(profile),
    eatenAt: eatenAt,
    slot: slot,
    label: label,
  );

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
}
