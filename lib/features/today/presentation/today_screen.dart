import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/domain/fasting_plan.dart';
import '../../../core/domain/logging_consistency.dart';
import '../../../core/domain/models.dart';
import '../../../core/widgets/async_snapshot_view.dart';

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
              'Was ist heute sinnvoll?',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Eine priorisierte Handlung – nachvollziehbar aus deinen lokalen Daten.',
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
                'Weitere sinnvolle Optionen',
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

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    this.compact = false,
  });

  final Recommendation recommendation;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = recommendation.kind == RecommendationKind.safety
        ? colors.errorContainer
        : colors.primaryContainer;
    return Semantics(
      label: 'Beste nächste Handlung',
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
                    compact ? 'Alternative' : 'Beste nächste Handlung',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                recommendation.title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(recommendation.explanation),
              const SizedBox(height: 12),
              Text(
                recommendation.action,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: const Text('Warum sehe ich das?'),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Quellen: ${recommendation.sources.join(', ')}',
                    ),
                  ),
                  if (recommendation.limitations.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Grenzen: ${recommendation.limitations.join(', ')}',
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
    final profile = snapshot.profile!;
    final target = profile.calorieTargetFor(snapshot.nutritionDayType);
    final remaining = (target - snapshot.nutrition.energyKcal).clamp(
      0,
      double.infinity,
    );
    return _StatusCard(
      icon: Icons.restaurant,
      title: 'Ernährung',
      headline: profile.caloriesVisible
          ? '${(remaining * 0.9).round()}–${(remaining * 1.1).round()} kcal sinnvoller Bereich'
          : '${snapshot.nutrition.mealCount} bestätigte Mahlzeiten',
      detail:
          '${snapshot.nutrition.proteinG.round()} g Protein · ${snapshot.nutrition.fiberG.round()} g Ballaststoffe',
    );
  }
}

class _MedicationCard extends StatelessWidget {
  const _MedicationCard({required this.snapshot});

  final AppSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final recorded = snapshot.intakeStatus.length;
    final active = snapshot.medications
        .where((medication) => medication.isActiveOn(DateTime.now()))
        .length;
    return _StatusCard(
      icon: Icons.medication,
      title: 'Medikamente & Supplements',
      headline: '$active aktive Pläne',
      detail:
          '$recorded heute dokumentiert${snapshot.safetyAssessments.isEmpty ? '' : ' · Prüfung offen'}',
    );
  }
}

class _FastingCard extends StatelessWidget {
  const _FastingCard({required this.plan, required this.medications});

  final FastingPlan plan;
  final List<Medication> medications;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final window = plan.windowAt(now);
    final duration = window.durationFrom(now);
    final schedule =
        '${_clock(plan.startHour, plan.startMinute)}–${_clock((plan.startHour + plan.durationHours) % 24, plan.startMinute)}';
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
      title: 'Optionales Fastenfenster',
      headline: window.active
          ? 'Fastenfenster · noch ${_durationLabel(duration)}'
          : 'Nächstes Fastenfenster in ${_durationLabel(duration)}',
      detail: withFood == 0
          ? '$schedule · ${plan.durationHours}:${plan.eatingWindowHours} Rhythmus'
          : '$schedule · ${withFood == 1 ? '1 hinterlegter Einnahmehinweis' : '$withFood hinterlegte Einnahmehinweise'} „mit Nahrung“ im Zeitfenster',
      footnote: withFood > 0
          ? 'Einnahmepläne nie wegen des Fastens ändern. Prüfe den Beipackzettel oder frage die Apotheke.'
          : unknown > 0
          ? '$unknown Einnahmeplan${unknown == 1 ? '' : 'e'} liegt/liegen im Zeitfenster, aber ohne Nahrungshinweis. Ergänze ihn nur aus deinem bestehenden Plan oder dem Beipackzettel.'
          : 'Eine optionale Zeitansicht, keine Ernährungs- oder Gesundheitsanweisung.',
    );
  }

  bool _fallsInWindow(Medication medication, FastingWindow window) {
    for (var offset = -1; offset <= 1; offset++) {
      final date = DateTime(
        window.start.year,
        window.start.month,
        window.start.day + offset,
        medication.scheduleHour,
        medication.scheduleMinute,
      );
      if (!date.isBefore(window.start) && date.isBefore(window.end)) {
        return true;
      }
    }
    return false;
  }

  String _clock(int hour, int minute) =>
      DateFormat.Hm().format(DateTime(2026, 1, 1, hour, minute));

  String _durationLabel(Duration value) {
    final safe = value.isNegative ? Duration.zero : value;
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60);
    return minutes == 0 ? '$hours h' : '$hours h $minutes min';
  }
}

class _ConsistencyCard extends StatelessWidget {
  const _ConsistencyCard({required this.consistency});

  final LoggingConsistency consistency;

  @override
  Widget build(BuildContext context) => _StatusCard(
    icon: Icons.favorite_outline,
    title: 'Private Dokumentationsübersicht',
    headline: consistency.documentedToday
        ? 'Heute lokal dokumentiert'
        : 'Dokumentation bleibt freiwillig',
    detail:
        '${consistency.documentedDaysLast14} von 14 Tagen mit einem lokalen Eintrag'
        '${consistency.consecutiveDocumentedDays == 0 ? '' : ' · ${consistency.consecutiveDocumentedDays} zusammenhängende Tage'}',
    footnote:
        'Keine Zielvorgabe, kein Verlust und keine Benachrichtigungen. Diese Ansicht bleibt auf diesem Gerät.',
  );
}

class _WaterCard extends ConsumerWidget {
  const _WaterCard({required this.snapshot});

  final AppSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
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
                      'Trinken',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    Text(
                      '${snapshot.waterIntakeMl} ml heute dokumentiert',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text(
                      'Nur bestätigte Mengen; kein individuelles Trinkziel wird vorgegeben.',
                    ),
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
                  child: Text('+$amount ml'),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Future<void> _add(BuildContext context, WidgetRef ref, int amount) async {
    try {
      await ref.read(carePilotControllerProvider.notifier).addWater(amount);
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Wasser konnte nicht lokal gespeichert werden.'),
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
    final sleep = snapshot.healthSamples
        .where((sample) => sample.type == HealthMetricType.sleep)
        .fold<double>(0, (sum, sample) => sum + sample.value);
    final steps = snapshot.healthSamples
        .where((sample) => sample.type == HealthMetricType.steps)
        .fold<double>(0, (sum, sample) => sum + sample.value);
    return _StatusCard(
      icon: Icons.bedtime,
      title: 'Aktivität & Erholung',
      headline: sleep > 0
          ? '${sleep.toStringAsFixed(1)} Stunden Schlaf'
          : 'Noch keine Schlafdaten',
      detail: steps > 0
          ? '${steps.round()} Schritte importiert'
          : 'Health-Zugriff optional verbinden',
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
