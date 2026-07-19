import 'package:flutter/material.dart';

import '../../../core/domain/meal_entry_safety_review.dart';
import '../../../l10n/app_localizations.dart';
import 'food_display_name.dart';

/// Runs one local confirmation flow for any route that writes a meal.
///
/// The persistence action remains responsible for repeating the durable review
/// immediately before it writes. If that review changes while the dialog is
/// open, [MealEntryReviewRequired] returns the new review and this helper opens
/// the same sheet again instead of saving against stale information.
Future<bool> saveMealEntryWithCurrentReview(
  BuildContext context, {
  required Future<MealEntrySafetyReview?> Function() loadReview,
  required Future<void> Function(MealEntryAcknowledgement? acknowledgement)
  persist,
  String? reviewScopeDescription,
}) async {
  var review = await loadReview();
  while (context.mounted) {
    MealEntryAcknowledgement? acknowledgement;
    if (review != null && review.needsReview) {
      if (!context.mounted) return false;
      acknowledgement = await confirmMealEntrySafetyReview(
        context,
        review,
        scopeDescription: reviewScopeDescription,
      );
      if (!context.mounted ||
          !review.canSave ||
          (review.requiresExplicitConfirmation && acknowledgement == null)) {
        return false;
      }
    }

    try {
      await persist(acknowledgement);
      return true;
    } on MealEntryReviewRequired catch (required) {
      review = required.review;
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.mealEntryReviewChanged),
        ),
      );
    }
  }
  return false;
}

Future<MealEntryAcknowledgement?> confirmMealEntrySafetyReview(
  BuildContext context,
  MealEntrySafetyReview review, {
  String? scopeDescription,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => MealEntrySafetyReviewDialog(
      review: review,
      scopeDescription: scopeDescription,
    ),
  );
  return confirmed == true && review.canSave
      ? MealEntryAcknowledgement.forReview(
          review,
          acknowledgedUnsupportedEatingProfile:
              review.hasUnsupportedEatingProfile,
        )
      : null;
}

class MealEntrySafetyReviewDialog extends StatefulWidget {
  const MealEntrySafetyReviewDialog({
    required this.review,
    this.scopeDescription,
    super.key,
  });

  final MealEntrySafetyReview review;
  final String? scopeDescription;

  @override
  State<MealEntrySafetyReviewDialog> createState() =>
      _MealEntrySafetyReviewDialogState();
}

class _MealEntrySafetyReviewDialogState
    extends State<MealEntrySafetyReviewDialog> {
  var _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      key: const Key('meal-entry-safety-review'),
      semanticLabel: l10n.mealEntryReviewSemanticLabel,
      icon: Icon(
        review.canSave ? Icons.warning_amber_rounded : Icons.sync_problem,
      ),
      title: Text(_titleFor(review, l10n)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!review.canSave) ...[
                Text(
                  review.hasUnavailableFood
                      ? l10n.mealEntryUnavailableFoodMessage
                      : l10n.mealEntryUnavailableProfileMessage,
                ),
                if (review.foods.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.mealEntrySelectedFoods(
                      review.foods
                          .map((food) => localizedFoodName(context, food.food))
                          .join(', '),
                    ),
                  ),
                ],
              ] else ...[
                Text(l10n.mealEntrySafetyBoundary),
                if (review.hasUnsupportedEatingProfile) ...[
                  const SizedBox(height: 12),
                  Text(l10n.mealEntryUnsupportedEatingProfileDetail),
                ],
                if (widget.scopeDescription != null) ...[
                  const SizedBox(height: 12),
                  Text(widget.scopeDescription!),
                ],
                const SizedBox(height: 16),
                for (final food in review.foods.where(
                  (food) => food.needsAttention,
                )) ...[
                  Text(
                    localizedFoodName(context, food.food),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(_detailFor(food, l10n)),
                  const SizedBox(height: 12),
                ],
                Text(
                  l10n.mealEntryLocalOnlyBoundary,
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  key: const Key('meal-entry-safety-acknowledgement'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _acknowledged,
                  onChanged: (value) =>
                      setState(() => _acknowledged = value ?? false),
                  title: Text(
                    review.hasUnsupportedEatingProfile
                        ? l10n.mealEntryUnsupportedEatingProfileAcknowledgementTitle
                        : l10n.mealEntryAcknowledgementTitle,
                  ),
                  subtitle: Text(
                    review.hasUnsupportedEatingProfile
                        ? l10n.mealEntryUnsupportedEatingProfileAcknowledgementSubtitle
                        : l10n.mealEntryAcknowledgementSubtitle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('meal-entry-safety-back'),
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.mealEntryBackToEditing),
        ),
        if (review.requiresExplicitConfirmation)
          FilledButton(
            key: const Key('meal-entry-safety-save'),
            onPressed: _acknowledged
                ? () => Navigator.pop(context, true)
                : null,
            child: Text(l10n.saveLocally),
          ),
      ],
    );
  }

  String _titleFor(MealEntrySafetyReview review, AppLocalizations l10n) {
    if (review.hasUnavailableFood) return l10n.mealEntryFoodUnavailableTitle;
    if (!review.canSave) return l10n.mealEntryProfileUnavailableTitle;
    if (review.hasUnsupportedEatingProfile) {
      return l10n.mealEntryUnsupportedEatingProfileTitle;
    }
    if (review.hasConflicts) return l10n.mealEntryConflictsTitle;
    if (review.hasUnclearData) return l10n.mealEntryUnclearDataTitle;
    return l10n.mealEntryProfileNotConfiguredTitle;
  }

  String _detailFor(MealEntryFoodReview food, AppLocalizations l10n) {
    if (food.hasUnsupportedEatingProfile &&
        food.status != MealEntrySafetyStatus.conflict) {
      return l10n.mealEntryUnsupportedEatingProfileDetail;
    }
    return switch (food.status) {
        MealEntrySafetyStatus.foodUnavailable =>
          l10n.mealEntryFoodUnavailableDetail,
        MealEntrySafetyStatus.conflict =>
          food.matchedTags.isEmpty
              ? l10n.mealEntryConflictDetailNoTags
              : l10n.mealEntryConflictDetailTags(
                  _formatTerms(food.matchedTags, l10n),
                ),
        MealEntrySafetyStatus.unclear => l10n.mealEntryUnclearDetail,
        MealEntrySafetyStatus.profileNotConfigured =>
          l10n.mealEntryProfileNotConfiguredDetail,
        MealEntrySafetyStatus.profileUnavailable =>
          l10n.mealEntryProfileUnavailableDetail,
        MealEntrySafetyStatus.noListedConflict =>
          l10n.mealEntryNoListedConflictDetail,
      };
  }

  String _formatTerms(Set<String> terms, AppLocalizations l10n) => terms
      .map((term) {
        final isTrace = term.startsWith('trace:');
        final value = term
            .replaceFirst('trace:', '')
            .replaceFirst(RegExp(r'^[a-z]{2}:'), '')
            .replaceAll('_', ' ');
        return isTrace ? l10n.mealEntryTraceLabel(value) : value;
      })
      .join(', ');
}
