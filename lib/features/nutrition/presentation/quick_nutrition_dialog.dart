import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/models.dart';
import '../../../core/domain/quick_nutrition_review.dart';
import '../../../l10n/app_localizations.dart';

/// Saves an identity-free nutrition total only after a current limitation
/// acknowledgement. A repository-detected change reopens the review instead
/// of writing with a stale acknowledgement.
Future<bool> saveQuickNutritionEntryWithCurrentReview(
  BuildContext context, {
  required Future<QuickNutritionReview> Function() loadReview,
  required Future<void> Function(QuickNutritionAcknowledgement acknowledgement)
  persist,
}) async {
  var review = await loadReview();
  while (true) {
    if (!context.mounted) return false;
    final acknowledgement = await confirmQuickNutritionReview(context, review);
    if (!context.mounted || acknowledgement == null) return false;

    try {
      await persist(acknowledgement);
      return true;
    } on QuickNutritionReviewRequired catch (required) {
      review = required.review;
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.quickNutritionReviewChanged,
          ),
        ),
      );
    }
  }
}

Future<QuickNutritionAcknowledgement?> confirmQuickNutritionReview(
  BuildContext context,
  QuickNutritionReview review,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => QuickNutritionReviewDialog(review: review),
  );
  return confirmed == true && review.canSave
      ? QuickNutritionAcknowledgement.forReview(review)
      : null;
}

class QuickNutritionReviewDialog extends StatefulWidget {
  const QuickNutritionReviewDialog({required this.review, super.key});

  final QuickNutritionReview review;

  @override
  State<QuickNutritionReviewDialog> createState() =>
      _QuickNutritionReviewDialogState();
}

class _QuickNutritionReviewDialogState
    extends State<QuickNutritionReviewDialog> {
  var _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final review = widget.review;
    return AlertDialog(
      key: const Key('quick-nutrition-review'),
      semanticLabel: l10n.quickNutritionReviewSemanticLabel,
      icon: Icon(
        review.canSave ? Icons.warning_amber_rounded : Icons.sync_problem,
      ),
      title: Text(
        review.canSave
            ? l10n.quickNutritionReviewTitle
            : l10n.quickNutritionProfileUnavailableTitle,
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                review.canSave
                    ? l10n.quickNutritionReviewBoundary
                    : l10n.quickNutritionProfileUnavailableDetail,
              ),
              if (review.canSave) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.quickNutritionPartialDataNotice,
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  key: const Key('quick-nutrition-review-acknowledgement'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _acknowledged,
                  onChanged: (value) =>
                      setState(() => _acknowledged = value ?? false),
                  title: Text(l10n.quickNutritionAcknowledgementTitle),
                  subtitle: Text(l10n.quickNutritionAcknowledgementSubtitle),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('quick-nutrition-review-back'),
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        if (review.requiresExplicitConfirmation)
          FilledButton(
            key: const Key('quick-nutrition-review-save'),
            onPressed: _acknowledged
                ? () => Navigator.pop(context, true)
                : null,
            child: Text(l10n.saveLocally),
          ),
      ],
    );
  }
}

/// Records known energy and macronutrient totals without creating a synthetic
/// food. Empty numeric fields stay unknown rather than becoming zero.
class QuickNutritionDialog extends ConsumerStatefulWidget {
  const QuickNutritionDialog({this.mealToEdit, this.initialEatenAt, super.key});

  /// When present, this must be a persisted non-itemized quick entry.
  final Meal? mealToEdit;

  /// Local date and time used for a new entry opened from diary history.
  final DateTime? initialEatenAt;

  @override
  ConsumerState<QuickNutritionDialog> createState() =>
      _QuickNutritionDialogState();
}

class _QuickNutritionDialogState extends ConsumerState<QuickNutritionDialog> {
  final _label = TextEditingController();
  final _energy = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();

  late final bool _hasValidEditTarget;
  late MealSlot? _slot;
  late DateTime _eatenAt;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final meal = widget.mealToEdit;
    final quick = meal?.quickNutrition;
    _hasValidEditTarget = meal == null || quick != null;
    final now = DateTime.now();
    final requestedEatenAt = meal?.eatenAt ?? widget.initialEatenAt;
    _eatenAt = requestedEatenAt != null && !requestedEatenAt.isAfter(now)
        ? requestedEatenAt.toLocal()
        : now;
    _slot = meal == null ? _defaultSlot(_eatenAt) : meal.slot;
    _label.text = meal?.label ?? '';
    if (quick != null) {
      _energy.text = _inputValue(quick.energyKcal);
      _protein.text = _inputValue(quick.proteinG);
      _carbs.text = _inputValue(quick.carbsG);
      _fat.text = _inputValue(quick.fatG);
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _energy.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (!_hasValidEditTarget) {
      return AlertDialog(
        semanticLabel: l10n.quickNutritionDialogSemanticLabel,
        title: Text(l10n.quickNutritionEditTitle),
        content: Text(l10n.quickNutritionInvalidEditTarget),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
        ],
      );
    }

    final validationMessage = _validationMessage(l10n);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        semanticLabel: l10n.quickNutritionDialogSemanticLabel,
        title: Text(
          widget.mealToEdit == null
              ? l10n.quickNutritionAddTitle
              : l10n.quickNutritionEditTitle,
        ),
        content: IgnorePointer(
          key: const Key('quick-nutrition-dialog-content'),
          ignoring: _saving,
          child: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.quickNutritionIntro,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Tooltip(
                        message:
                            '${l10n.quickNutritionIntro}\n\n'
                            '${l10n.quickNutritionAdditiveNotice}\n\n'
                            '${l10n.quickNutritionUnknownDataNotice}',
                        child: const Icon(Icons.info_outline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildValueField(
                    key: const Key('quick-nutrition-energy'),
                    controller: _energy,
                    label: l10n.quickNutritionEnergyLabel,
                  ),
                  const SizedBox(height: 10),
                  _buildValueField(
                    key: const Key('quick-nutrition-protein'),
                    controller: _protein,
                    label: l10n.quickNutritionProteinLabel,
                  ),
                  const SizedBox(height: 10),
                  _buildValueField(
                    key: const Key('quick-nutrition-carbs'),
                    controller: _carbs,
                    label: l10n.quickNutritionCarbsLabel,
                  ),
                  const SizedBox(height: 10),
                  _buildValueField(
                    key: const Key('quick-nutrition-fat'),
                    controller: _fat,
                    label: l10n.quickNutritionFatLabel,
                  ),
                  if (validationMessage != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        validationMessage,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('quick-nutrition-label'),
                    controller: _label,
                    maxLength: 200,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.mealLabelOptional,
                    ),
                  ),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<MealSlot>(
                    key: const Key('quick-nutrition-slot'),
                    initialValue: _slot,
                    isExpanded: true,
                    hint: Text(l10n.nutritionMealSlotUnassigned),
                    decoration: InputDecoration(labelText: l10n.mealSlotLabel),
                    items: MealSlot.values
                        .map(
                          (slot) => DropdownMenuItem(
                            value: slot,
                            child: Text(
                              _slotLabel(l10n, slot),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (slot) => setState(() => _slot = slot),
                  ),
                  if (_slot != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('quick-nutrition-slot-clear'),
                        onPressed: () => setState(() => _slot = null),
                        child: Text(l10n.nutritionMealSlotUnassigned),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.mealRecordedAtLabel,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    key: const Key('quick-nutrition-recorded-at'),
                    onPressed: _pickEatenAt,
                    icon: const Icon(Icons.schedule_outlined),
                    label: Text(_recordedAtLabel(context)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.mealRecordedAtHelp,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('quick-nutrition-save'),
            onPressed: _saving || _entry == null ? null : _save,
            child: Text(
              widget.mealToEdit == null
                  ? l10n.saveLocally
                  : l10n.mealSaveChanges,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValueField({
    required Key key,
    required TextEditingController controller,
    required String label,
  }) => TextField(
    key: key,
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(labelText: label),
  );

  String? _validationMessage(AppLocalizations l10n) {
    if (_hasInvalidNumericInput) return l10n.quickNutritionValueInvalid;
    if (_entry == null) return l10n.quickNutritionValuesRequired;
    return null;
  }

  bool get _hasInvalidNumericInput =>
      _isInvalidValue(_energy, QuickNutritionEntry.maximumEnergyKcal) ||
      _isInvalidValue(
        _protein,
        QuickNutritionEntry.maximumMacronutrientGrams,
      ) ||
      _isInvalidValue(_carbs, QuickNutritionEntry.maximumMacronutrientGrams) ||
      _isInvalidValue(_fat, QuickNutritionEntry.maximumMacronutrientGrams);

  bool _isInvalidValue(TextEditingController controller, double maximum) {
    final text = controller.text.trim();
    if (text.isEmpty) return false;
    final value = _parseOptionalValue(text);
    return value == null || !value.isFinite || value < 0 || value > maximum;
  }

  QuickNutritionEntry? get _entry {
    if (_hasInvalidNumericInput) return null;
    try {
      return QuickNutritionEntry(
        energyKcal: _parseOptionalValue(_energy.text),
        proteinG: _parseOptionalValue(_protein.text),
        carbsG: _parseOptionalValue(_carbs.text),
        fatG: _parseOptionalValue(_fat.text),
      );
    } on ArgumentError {
      return null;
    }
  }

  double? _parseOptionalValue(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed.replaceAll(',', '.'));
  }

  Future<void> _save() async {
    final entry = _entry;
    if (_saving || entry == null) return;
    FocusScope.of(context).unfocus();
    final label = _normalizedLabel;
    final slot = _slot;
    final eatenAt = _eatenAt;
    final mealId = widget.mealToEdit?.id;

    setState(() => _saving = true);
    try {
      final controller = ref.read(carePilotControllerProvider.notifier);
      final saved = await saveQuickNutritionEntryWithCurrentReview(
        context,
        loadReview: () => controller.reviewQuickNutritionEntry(
          entry,
          eatenAt: eatenAt,
          label: label,
          slot: slot,
        ),
        persist: (acknowledgement) => mealId == null
            ? controller.addQuickNutritionEntry(
                entry,
                eatenAt: eatenAt,
                label: label,
                slot: slot,
                acknowledgement: acknowledgement,
              )
            : controller.updateQuickNutritionEntry(
                mealId,
                entry: entry,
                eatenAt: eatenAt,
                label: label,
                slot: slot,
                acknowledgement: acknowledgement,
              ),
      );
      if (saved && mounted) Navigator.pop(context);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.quickNutritionSaveFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? get _normalizedLabel {
    final value = _label.text.trim();
    return value.isEmpty ? null : value;
  }

  String _recordedAtLabel(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    return '${material.formatMediumDate(_eatenAt)} · '
        '${material.formatTimeOfDay(TimeOfDay.fromDateTime(_eatenAt))}';
  }

  Future<void> _pickEatenAt() async {
    if (_saving) return;
    final now = DateTime.now();
    final firstDate = DateTime(2000);
    final lastDate = DateTime(now.year, now.month, now.day);
    final initialDate = _eatenAt.isBefore(firstDate)
        ? firstDate
        : _eatenAt.isAfter(lastDate)
        ? lastDate
        : _eatenAt;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_eatenAt),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (selected.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.mealRecordedAtFutureError,
          ),
        ),
      );
      return;
    }
    setState(() => _eatenAt = selected);
  }

  MealSlot _defaultSlot(DateTime time) => switch (time.hour) {
    < 11 => MealSlot.breakfast,
    < 15 => MealSlot.lunch,
    < 20 => MealSlot.dinner,
    _ => MealSlot.snacks,
  };

  String _slotLabel(AppLocalizations l10n, MealSlot slot) => switch (slot) {
    MealSlot.breakfast => l10n.mealSlotBreakfast,
    MealSlot.lunch => l10n.mealSlotLunch,
    MealSlot.dinner => l10n.mealSlotDinner,
    MealSlot.snacks => l10n.mealSlotSnacks,
    MealSlot.other => l10n.mealSlotOther,
  };

  String _inputValue(double? value) => value?.toString() ?? '';
}
