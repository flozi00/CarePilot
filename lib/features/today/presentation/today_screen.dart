import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/fasting_plan.dart';
import '../../../core/domain/logging_consistency.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';
import '../../../l10n/app_localizations.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncSnapshotView(
      builder: (context, snapshot) => RefreshIndicator(
        onRefresh: () =>
            ref.read(carePilotControllerProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              AppLocalizations.of(context)!.todayQuestionTitle,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context)!.todayQuestionSubtitle,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            if (snapshot.recommendations.isNotEmpty)
              _RecommendationCard(
                recommendation: snapshot.recommendations.first,
              ),
            const SizedBox(height: 16),
            _NutritionCard(snapshot: snapshot),
            const SizedBox(height: 12),
            _WaterCard(snapshot: snapshot),
            const SizedBox(height: 12),
            if (snapshot.fastingPlan case final plan?) ...[
              _FastingCard(plan: plan, medications: snapshot.medications),
              const SizedBox(height: 12),
            ],
            if (snapshot.loggingConsistency case final consistency?) ...[
              _ConsistencyCard(consistency: consistency),
              const SizedBox(height: 12),
            ],
            _MedicationCard(snapshot: snapshot),
            const SizedBox(height: 12),
            _RecoveryCard(snapshot: snapshot),
            if (snapshot.recommendations.length > 1) ...[
              const SizedBox(height: 20),
              Text(
                AppLocalizations.of(context)!.todayMoreOptions,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              ...snapshot.recommendations
                  .skip(1)
                  .map(
                    (recommendation) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _RecommendationCard(
                        recommendation: recommendation,
                        compact: true,
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatTodayNumber(AppLocalizations l10n, num value) {
  final formatter = NumberFormat.decimalPattern(l10n.localeName)
    ..maximumFractionDigits = 12;
  return formatter.format(value);
}

String _formatTodayOneDecimal(AppLocalizations l10n, num value) =>
    NumberFormat('0.0', l10n.localeName).format(value);

class _LocalizedRecommendation {
  const _LocalizedRecommendation({
    required this.title,
    required this.explanation,
    required this.action,
    required this.sources,
    required this.limitations,
  });

  final String title;
  final String explanation;
  final String action;
  final List<String> sources;
  final List<String> limitations;
}

_LocalizedRecommendation _localizeRecommendation(
  AppLocalizations l10n,
  Recommendation recommendation,
) {
  final id = recommendation.id;
  if (id.startsWith('medication-')) {
    final count = _dueMedicationCount(recommendation.explanation);
    return _localizedRecommendation(
      l10n,
      recommendation,
      title: l10n.recommendationMedicationTitle,
      explanation: count == null
          ? recommendation.explanation
          : l10n.recommendationMedicationDue(count),
      action: l10n.recommendationMedicationAction,
    );
  }
  if (id.startsWith('quality-')) {
    return _localizedRecommendation(
      l10n,
      recommendation,
      title: l10n.recommendationQualityTitle,
      explanation: l10n.recommendationQualityExplanation,
      action: l10n.recommendationQualityAction,
    );
  }
  if (id.startsWith('nutrition-')) {
    final nutrients = _nutritionNutrients(l10n, recommendation.title);
    if (nutrients != null) {
      return _localizedRecommendation(
        l10n,
        recommendation,
        title: l10n.recommendationNutritionTitle(nutrients),
        explanation: l10n.recommendationNutritionExplanation(nutrients),
        action: l10n.recommendationNutritionAction,
      );
    }
  }
  if (id.startsWith('recovery-')) {
    return _localizedRecommendation(
      l10n,
      recommendation,
      title: l10n.recommendationRecoveryTitle,
      explanation: l10n.recommendationRecoveryExplanation,
      action: l10n.recommendationRecoveryAction,
    );
  }
  if (id.startsWith('training-load-')) {
    final counts = _trainingLoadCounts(recommendation.explanation);
    return _localizedRecommendation(
      l10n,
      recommendation,
      title: l10n.recommendationTrainingTitle,
      explanation: counts == null
          ? recommendation.explanation
          : l10n.recommendationTrainingExplanation(counts.$1, counts.$2),
      action: l10n.recommendationTrainingAction,
    );
  }
  if (id.startsWith('activity-')) {
    return _localizedRecommendation(
      l10n,
      recommendation,
      title: l10n.recommendationActivityTitle,
      explanation: l10n.recommendationActivityExplanation,
      action: l10n.recommendationActivityAction,
    );
  }
  if (id.startsWith('workout-')) {
    return _localizedRecommendation(
      l10n,
      recommendation,
      title: l10n.recommendationWorkoutTitle,
      explanation: l10n.recommendationWorkoutExplanation,
      action: l10n.recommendationWorkoutAction,
    );
  }

  // Safety-rule wording is evidence data, so it remains verbatim rather than
  // being transformed in the presentation layer.
  return _localizedRecommendation(l10n, recommendation);
}

_LocalizedRecommendation _localizedRecommendation(
  AppLocalizations l10n,
  Recommendation recommendation, {
  String? title,
  String? explanation,
  String? action,
}) => _LocalizedRecommendation(
  title: title ?? recommendation.title,
  explanation: explanation ?? recommendation.explanation,
  action: action ?? recommendation.action,
  sources: recommendation.sources
      .map((source) => _recommendationSource(l10n, source))
      .toList(growable: false),
  limitations: recommendation.limitations
      .map((limitation) => _recommendationLimitation(l10n, limitation))
      .toList(growable: false),
);

int? _dueMedicationCount(String explanation) {
  if (explanation.startsWith('Eine Einnahme ist ')) return 1;
  final match = RegExp(r'^(\d+) Einnahmen sind ').firstMatch(explanation);
  return int.tryParse(match?.group(1) ?? '');
}

(int, int)? _trainingLoadCounts(String explanation) {
  final match = RegExp(
    r'summieren sich auf (\d+) Minuten; (\d+) davon',
  ).firstMatch(explanation);
  final minutes = int.tryParse(match?.group(1) ?? '');
  final highEffort = int.tryParse(match?.group(2) ?? '');
  return minutes == null || highEffort == null ? null : (minutes, highEffort);
}

String? _nutritionNutrients(AppLocalizations l10n, String title) {
  if (title.startsWith('Protein und Ballaststoffe ')) {
    return l10n.recommendationNutritionProteinFiber;
  }
  if (title.startsWith('Protein ')) return l10n.recommendationNutritionProtein;
  if (title.startsWith('Ballaststoffe ')) {
    return l10n.recommendationNutritionFiber;
  }
  return null;
}

String _recommendationSource(AppLocalizations l10n, String source) =>
    switch (source) {
      'Lokaler Einnahmeplan' => l10n.recommendationSourceLocalMedicationPlan,
      'Lokale Datenqualitätsprüfung' => l10n.recommendationSourceDataQuality,
      'Bestätigte Mahlzeiten' => l10n.recommendationSourceConfirmedMeals,
      'Lokale Zielbereiche' => l10n.recommendationSourceLocalTargets,
      'Importierte Schlafdauer' => l10n.recommendationSourceImportedSleep,
      'Bestätigte manuelle Workouts' => l10n.recommendationSourceManualWorkouts,
      'Importierte Schritte' => l10n.recommendationSourceImportedSteps,
      _ => source,
    };

String _recommendationLimitation(
  AppLocalizations l10n,
  String limitation,
) => switch (limitation) {
  'Keine aktuelle fachliche Regelquelle verfügbar' =>
    l10n.recommendationLimitNoCurrentRuleSource,
  'Keine Dosierungs- oder Therapieempfehlung' =>
    l10n.recommendationLimitNoDosing,
  'Keine Schlussfolgerung aus fehlenden Daten' =>
    l10n.recommendationLimitNoMissingDataConclusion,
  'Mindestens ein Lebensmittel wurde geschätzt' =>
    l10n.recommendationLimitEstimatedFood,
  'Hinterlegte Allergien und Unverträglichkeiten haben bei jeder Auswahl Vorrang' =>
    l10n.recommendationLimitAllergies,
  'Keine medizinische Ursache abgeleitet' =>
    l10n.recommendationLimitNoMedicalCause,
  'Subjektive Anstrengung und Dauer ersetzen keine medizinische Belastungsdiagnostik' =>
    l10n.recommendationLimitTrainingNotDiagnostic,
  'Verletzungen und Beschwerden haben Vorrang' =>
    l10n.recommendationLimitInjuriesFirst,
  'Beschwerden und Verletzungen haben Vorrang' =>
    l10n.recommendationLimitSymptomsFirst,
  _ => limitation,
};

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    this.compact = false,
  });

  final Recommendation recommendation;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localized = _localizeRecommendation(l10n, recommendation);
    final colors = Theme.of(context).colorScheme;
    final color = recommendation.kind == RecommendationKind.safety
        ? colors.errorContainer
        : colors.primaryContainer;
    return Semantics(
      label: l10n.todayBestNextAction,
      child: Card(
        color: color,
        child: Padding(
          padding: EdgeInsets.all(compact ? 16 : 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    recommendation.kind == RecommendationKind.safety
                        ? Icons.warning_amber_rounded
                        : Icons.auto_awesome,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    compact ? l10n.todayAlternative : l10n.todayBestNextAction,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                localized.title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(localized.explanation),
              const SizedBox(height: 12),
              Text(
                localized.action,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text(l10n.recommendationWhy),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.recommendationSources(localized.sources.join(', ')),
                    ),
                  ),
                  if (localized.limitations.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l10n.recommendationLimitations(
                          localized.limitations.join(', '),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NutritionCard extends StatelessWidget {
  const _NutritionCard({required this.snapshot});

  final AppSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final profile = snapshot.profile!;
    final nutrition = snapshot.nutrition;
    final hasQuickNutrition = nutrition.quickNutritionEntryCount > 0;
    final canShowCalorieProgress =
        profile.caloriesVisible && !nutrition.hasIncompleteEnergyData;
    final headline = canShowCalorieProgress
        ? _calorieRange(l10n, profile, snapshot.nutritionDayType, nutrition)
        : hasQuickNutrition
        ? l10n.todayQuickNutritionRecordedTotal
        : l10n.todayConfirmedMeals(nutrition.mealCount);
    return _StatusCard(
      icon: Icons.restaurant,
      title: l10n.todayNutrition,
      headline: headline,
      detail: _nutritionDetail(l10n, nutrition),
      footnote: nutrition.hasIncompleteNutrientData
          ? l10n.quickNutritionPartialDataNotice
          : null,
    );
  }

  String _calorieRange(
    AppLocalizations l10n,
    UserProfile profile,
    NutritionDayType dayType,
    NutritionSummary nutrition,
  ) {
    final target = profile.calorieTargetFor(dayType);
    final remaining = (target - nutrition.energyKcal).clamp(
      0,
      double.infinity,
    );
    return l10n.todayCalorieRange(
      _formatTodayNumber(l10n, (remaining * 0.9).round()),
      _formatTodayNumber(l10n, (remaining * 1.1).round()),
    );
  }

  String _nutritionDetail(
    AppLocalizations l10n,
    NutritionSummary nutrition,
  ) {
    if (!nutrition.hasIncompleteProteinData &&
        !nutrition.hasIncompleteNutrientData) {
      return l10n.todayProteinFiber(
        _formatTodayNumber(l10n, nutrition.proteinG.round()),
        _formatTodayNumber(l10n, nutrition.fiberG.round()),
      );
    }

    final protein = nutrition.hasIncompleteProteinData
        ? l10n.notAssessable
        : _formatTodayNumber(l10n, nutrition.proteinG.round());
    final fiber = nutrition.hasIncompleteNutrientData
        ? l10n.notAssessable
        : _formatTodayNumber(l10n, nutrition.fiberG.round());
    return '${l10n.manualFoodProtein}: $protein · '
        '${l10n.manualFoodFiber}: $fiber';
  }
}

class _MedicationCard extends StatelessWidget {
  const _MedicationCard({required this.snapshot});

  final AppSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final recorded = snapshot.intakeStatus.length;
    final active = snapshot.medications
        .where((medication) => medication.isActiveOn(DateTime.now()))
        .length;
    return _StatusCard(
      icon: Icons.medication,
      title: l10n.todayMedicationSupplements,
      headline: l10n.todayActivePlans(active),
      detail: snapshot.safetyAssessments.isEmpty
          ? l10n.todayIntakesDocumented(recorded)
          : '${l10n.todayIntakesDocumented(recorded)} · ${l10n.todaySafetyCheckPending}',
    );
  }
}

class _FastingCard extends StatelessWidget {
  const _FastingCard({required this.plan, required this.medications});

  final FastingPlan plan;
  final List<Medication> medications;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final window = plan.windowAt(now);
    final duration = window.durationFrom(now);
    final schedule =
        '${_clock(l10n, plan.startHour, plan.startMinute)}–${_clock(l10n, (plan.startHour + plan.durationHours) % 24, plan.startMinute)}';
    final medicationsDuringWindow = medications
        .where((medication) => medication.isActiveOn(now))
        .where((medication) => _fallsInWindow(medication, window))
        .toList(growable: false);
    final withFood = medicationsDuringWindow
        .where(
          (medication) =>
              medication.foodRequirement == MedicationFoodRequirement.withFood,
        )
        .length;
    final unknown = medicationsDuringWindow
        .where(
          (medication) =>
              medication.foodRequirement == MedicationFoodRequirement.unknown,
        )
        .length;
    return _StatusCard(
      icon: Icons.timelapse_outlined,
      title: l10n.todayOptionalFastingWindow,
      headline: window.active
          ? l10n.todayFastingCurrent(_durationLabel(l10n, duration))
          : l10n.todayFastingNext(_durationLabel(l10n, duration)),
      detail: [
        l10n.todayFastingSchedule(
          schedule,
          plan.durationHours,
          plan.eatingWindowHours,
        ),
        if (withFood > 0) l10n.todayFastingWithFood(withFood),
      ].join(' · '),
      footnote: withFood > 0
          ? l10n.todayFastingSafetyNote
          : unknown > 0
          ? l10n.todayFastingUnknownFoodNote(unknown)
          : l10n.todayFastingNeutralNote,
    );
  }

  bool _fallsInWindow(Medication medication, FastingWindow window) {
    return medication.dailyScheduleSlots.any(
      (slot) => window.containsDailyTime(
        hour: slot.hour,
        minute: slot.minute,
      ),
    );
  }

  String _clock(AppLocalizations l10n, int hour, int minute) =>
      DateFormat.jm(l10n.localeName).format(DateTime(2026, 1, 1, hour, minute));

  String _durationLabel(AppLocalizations l10n, Duration value) {
    final safe = value.isNegative ? Duration.zero : value;
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60);
    return minutes == 0
        ? l10n.durationHours(hours)
        : l10n.durationHoursMinutes(hours, minutes);
  }
}

class _ConsistencyCard extends StatelessWidget {
  const _ConsistencyCard({required this.consistency});

  final LoggingConsistency consistency;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final detail = [
      l10n.todayDocumentedDays(consistency.documentedDaysLast14),
      if (consistency.consecutiveDocumentedDays > 0)
        l10n.todayConsecutiveDays(consistency.consecutiveDocumentedDays),
    ].join(' · ');
    return _StatusCard(
      icon: Icons.favorite_outline,
      title: l10n.todayPrivateDocumentation,
      headline: consistency.documentedToday
          ? l10n.todayDocumentedLocally
          : l10n.todayDocumentationOptional,
      detail: detail,
      footnote: l10n.todayConsistencyFootnote,
    );
  }
}

class _WaterCard extends ConsumerWidget {
  const _WaterCard({required this.snapshot});

  final AppSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(child: Icon(Icons.water_drop_outlined)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.todayWater,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      Text(
                        l10n.todayWaterDocumented(
                          _formatTodayNumber(l10n, snapshot.waterIntakeMl),
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(l10n.todayWaterNote),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final amount in [150, 250, 500])
                  FilledButton.tonal(
                    onPressed: () => _add(context, ref, amount),
                    child: Text(l10n.todayAddWater(amount)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, int amount) async {
    try {
      await ref.read(carePilotControllerProvider.notifier).addWater(amount);
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.todayWaterSaveFailed),
          ),
        );
      }
    }
  }
}

class _RecoveryCard extends StatelessWidget {
  const _RecoveryCard({required this.snapshot});

  final AppSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sleep = snapshot.healthSamples
        .where((sample) => sample.type == HealthMetricType.sleep)
        .fold<double>(0, (sum, sample) => sum + sample.value);
    final steps = snapshot.healthSamples
        .where((sample) => sample.type == HealthMetricType.steps)
        .fold<double>(0, (sum, sample) => sum + sample.value);
    return _StatusCard(
      icon: Icons.bedtime,
      title: l10n.todayActivityRecovery,
      headline: sleep > 0
          ? l10n.todaySleepHours(_formatTodayOneDecimal(l10n, sleep))
          : l10n.todayNoSleepData,
      detail: steps > 0
          ? l10n.todayStepsImported(_formatTodayNumber(l10n, steps.round()))
          : l10n.todayHealthAccessOptional,
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.headline,
    required this.detail,
    this.footnote,
  });

  final IconData icon;
  final String title;
  final String headline;
  final String detail;
  final String? footnote;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          CircleAvatar(child: Icon(icon)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 3),
                Text(headline, style: Theme.of(context).textTheme.titleMedium),
                Text(detail),
                if (footnote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      footnote!,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
