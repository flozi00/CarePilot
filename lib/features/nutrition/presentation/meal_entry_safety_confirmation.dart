import 'package:flutter/material.dart';

import '../../../core/domain/meal_entry_safety_review.dart';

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
        const SnackBar(
          content: Text(
            'Profil- oder Produktangaben haben sich geändert. Bitte die aktuelle Prüfung erneut ansehen.',
          ),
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
      ? MealEntryAcknowledgement.forReview(review)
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
    return AlertDialog(
      key: const Key('meal-entry-safety-review'),
      semanticLabel: 'Prüfung vor dem lokalen Speichern',
      icon: Icon(
        review.canSave ? Icons.warning_amber_rounded : Icons.sync_problem,
      ),
      title: Text(_titleFor(review)),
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
                      ? 'Mindestens ein ausgewähltes Lebensmittel wurde geändert oder ist nicht mehr verfügbar. Der Eintrag wird deshalb nicht gespeichert.'
                      : 'Das Profil ist noch nicht geladen oder nicht verfügbar. Die ausgewählten Lebensmittel werden deshalb nicht gespeichert.',
                ),
                if (review.foods.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Ausgewählt: ${review.foods.map((food) => food.food.name).join(', ')}',
                  ),
                ],
              ] else ...[
                const Text(
                  'Diese Prüfung vergleicht nur gelistete Produkt- und aktuelle Profilangaben. Sie bestätigt nicht, ob ein Lebensmittel für dich geeignet ist.',
                ),
                if (widget.scopeDescription != null) ...[
                  const SizedBox(height: 12),
                  Text(widget.scopeDescription!),
                ],
                const SizedBox(height: 16),
                for (final food in review.foods.where(
                  (food) => food.needsAttention,
                )) ...[
                  Text(
                    food.food.name,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(_detailFor(food)),
                  const SizedBox(height: 12),
                ],
                const Text(
                  'Du kannst zum Bearbeiten zurückkehren. Wenn du fortfährst, wird nur ein lokaler Tagebucheintrag gespeichert; daraus folgt keine Eignungs- oder Sicherheitsentscheidung.',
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
                  title: const Text('Hinweise gelesen'),
                  subtitle: const Text(
                    'Ich möchte den Eintrag nur lokal dokumentieren.',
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
          child: const Text('Zurück zum Bearbeiten'),
        ),
        if (review.requiresExplicitConfirmation)
          FilledButton(
            key: const Key('meal-entry-safety-save'),
            onPressed: _acknowledged
                ? () => Navigator.pop(context, true)
                : null,
            child: const Text('Nur lokal speichern'),
          ),
      ],
    );
  }

  String _titleFor(MealEntrySafetyReview review) {
    if (review.hasUnavailableFood) return 'Lebensmittel nicht verfügbar';
    if (!review.canSave) return 'Profil nicht verfügbar';
    if (review.hasConflicts) return 'Profilhinweise im Eintrag';
    if (review.hasUnclearData) return 'Allergenangaben unvollständig';
    return 'Kein persönlicher Abgleich eingerichtet';
  }

  String _detailFor(MealEntryFoodReview food) => switch (food.status) {
    MealEntrySafetyStatus.foodUnavailable =>
      'Dieses Lebensmittel ist nicht mehr in den aktuellen lokalen Produktdaten verfügbar.',
    MealEntrySafetyStatus.conflict =>
      food.matchedTags.isEmpty
          ? 'In den gelisteten Angaben gibt es einen zu deinem Profil passenden Hinweis.'
          : 'Passende gelistete Angabe: ${_formatTerms(food.matchedTags)}.',
    MealEntrySafetyStatus.unclear =>
      'Allergen- oder Spurenangaben sind für dieses Lebensmittel nicht vollständig verfügbar.',
    MealEntrySafetyStatus.profileNotConfigured =>
      'Für dein Profil sind keine passenden Allergie- oder Sicherheitsangaben hinterlegt. Ein individueller Abgleich ist nicht möglich.',
    MealEntrySafetyStatus.profileUnavailable => 'Profil ist nicht verfügbar.',
    MealEntrySafetyStatus.noListedConflict =>
      'Keine passende gelistete Angabe gefunden.',
  };

  String _formatTerms(Set<String> terms) => terms
      .map((term) {
        final isTrace = term.startsWith('trace:');
        final value = term
            .replaceFirst('trace:', '')
            .replaceFirst(RegExp(r'^[a-z]{2}:'), '')
            .replaceAll('_', ' ');
        return isTrace ? 'Spuren: $value' : value;
      })
      .join(', ');
}
