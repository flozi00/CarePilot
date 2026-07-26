import 'models.dart';

class RecommendationContext {
  const RecommendationContext({
    required this.profile,
    required this.nutrition,
    required this.safetyAssessments,
    required this.dueMedicationCount,
    required this.dataCompleteness,
    this.sleepHours,
    this.steps,
    this.recentWorkoutMinutes = 0,
    this.recentHighEffortWorkouts = 0,
    this.lastWorkoutAt,
  });

  final UserProfile profile;
  final NutritionSummary nutrition;
  final List<SafetyAssessment> safetyAssessments;
  final int dueMedicationCount;
  final double dataCompleteness;
  final double? sleepHours;
  final double? steps;
  final int recentWorkoutMinutes;
  final int recentHighEffortWorkouts;
  final DateTime? lastWorkoutAt;
}

class RecommendationEngine {
  const RecommendationEngine();

  List<Recommendation> generate(RecommendationContext context, DateTime now) {
    final candidates = <Recommendation>[];
    final safety = context.safetyAssessments.firstOrNull;
    if (safety != null) {
      candidates.add(
        Recommendation(
          id: 'safety-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.safety,
          title: safety.title,
          explanation: safety.problem,
          action: safety.action,
          priority: switch (safety.severity) {
            SafetySeverity.critical => 100,
            SafetySeverity.major => 95,
            SafetySeverity.spacing => 90,
            SafetySeverity.monitor => 85,
            SafetySeverity.insufficient => 80,
          },
          generatedAt: now,
          sources: [safety.source],
          limitations: safety.reviewedAt == null
              ? ['Keine aktuelle fachliche Regelquelle verfügbar']
              : const [],
        ),
      );
    }

    if (context.dueMedicationCount > 0) {
      candidates.add(
        Recommendation(
          id: 'medication-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.medication,
          title: 'Geplante Einnahme prüfen',
          explanation:
              '${context.dueMedicationCount == 1 ? 'Eine Einnahme ist' : '${context.dueMedicationCount} Einnahmen sind'} laut deinem hinterlegten Plan fällig.',
          action:
              'Dokumentiere die Einnahme. Bei Unsicherheit nicht eigenständig nachholen oder dosieren.',
          priority: 75,
          generatedAt: now,
          sources: const ['Lokaler Einnahmeplan'],
          limitations: const ['Keine Dosierungs- oder Therapieempfehlung'],
        ),
      );
    }

    if (context.dataCompleteness < 0.5) {
      candidates.add(
        Recommendation(
          id: 'quality-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.dataQuality,
          title: 'Datenbasis vervollständigen',
          explanation:
              'Für eine vollständigere Self-Care-Übersicht fehlen heute noch bestätigte Angaben.',
          action:
              'Erfasse deine letzte Mahlzeit oder dein aktuelles Energielevel.',
          priority: 70,
          generatedAt: now,
          sources: const ['Lokale Datenqualitätsprüfung'],
          limitations: const ['Keine Schlussfolgerung aus fehlenden Daten'],
        ),
      );
    }

    final proteinRatio =
        context.nutrition.proteinG / context.profile.proteinTarget;
    final fiberRatio = context.nutrition.fiberG / context.profile.fiberTarget;
    if (!context.nutrition.hasIncompleteNutrientData &&
        (proteinRatio < 0.7 || fiberRatio < 0.7)) {
      final missing = [
        if (proteinRatio < 0.7) 'Protein',
        if (fiberRatio < 0.7) 'Ballaststoffe',
      ].join(' und ');
      candidates.add(
        Recommendation(
          id: 'nutrition-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.nutrition,
          title: 'Erfasste $missing ansehen',
          explanation:
              'Die bisher bestätigten Mahlzeiten liegen heute vor allem bei $missing unter deinem Zielbereich.',
          action:
              'Wenn du noch etwas erfassen möchtest, nutze ein dir bereits bekanntes Lebensmittel und bestätige die Portion.',
          priority: 60,
          generatedAt: now,
          sources: const ['Bestätigte Mahlzeiten', 'Lokale Zielbereiche'],
          limitations: [
            if (context.nutrition.estimatedItems > 0)
              'Mindestens ein Lebensmittel wurde geschätzt',
            if (context.profile.allergies.isNotEmpty)
              'Hinterlegte Allergien und Unverträglichkeiten haben bei jeder Auswahl Vorrang',
          ],
        ),
      );
    }

    if (context.sleepHours != null && context.sleepHours! < 6) {
      candidates.add(
        Recommendation(
          id: 'recovery-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.recovery,
          title: 'Schlaf vor der Aktivitätsplanung ansehen',
          explanation:
              'Die erfasste Schlafdauer lag unter sechs Stunden. Ein einzelner Wert ist keine Diagnose.',
          action:
              'Plane Aktivität nach deinem Befinden und deiner üblichen Routine; die App beurteilt keine Belastbarkeit.',
          priority: 55,
          generatedAt: now,
          sources: const ['Importierte Schlafdauer'],
          limitations: const ['Keine medizinische Ursache abgeleitet'],
        ),
      );
    } else if (context.recentWorkoutMinutes > 180 ||
        context.recentHighEffortWorkouts >= 2) {
      candidates.add(
        Recommendation(
          id: 'training-load-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.recovery,
          title: 'Trainingsbelastung bewusst prüfen',
          explanation:
              'Die bestätigten Einheiten der letzten drei Tage summieren sich auf ${context.recentWorkoutMinutes} Minuten; ${context.recentHighEffortWorkouts} davon wurden als hoch anstrengend markiert.',
          action:
              'Vergleiche den Eintrag mit deinem Befinden und deiner üblichen Routine; die App beurteilt keine Trainingsbereitschaft.',
          priority: 52,
          generatedAt: now,
          sources: const ['Bestätigte manuelle Workouts'],
          limitations: const [
            'Subjektive Anstrengung und Dauer ersetzen keine medizinische Belastungsdiagnostik',
          ],
        ),
      );
    } else if (context.steps != null && context.steps! < 4000) {
      candidates.add(
        Recommendation(
          id: 'activity-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.activity,
          title: 'Heute erfasste Aktivität ansehen',
          explanation: 'Die bisher importierte Tagesaktivität ist niedrig.',
          action:
              'Wenn du dich bewegen möchtest, wähle eine Aktivität und Dauer, die dir bereits vertraut sind.',
          priority: 40,
          generatedAt: now,
          sources: const ['Importierte Schritte'],
          limitations: const ['Verletzungen und Beschwerden haben Vorrang'],
        ),
      );
    } else if (context.lastWorkoutAt != null &&
        now.difference(context.lastWorkoutAt!).inDays >= 3) {
      candidates.add(
        Recommendation(
          id: 'workout-${now.microsecondsSinceEpoch}',
          kind: RecommendationKind.activity,
          title: 'Kein aktuelles Workout erfasst',
          explanation:
              'In den bestätigten Daten liegt seit mindestens drei Tagen keine Trainingseinheit vor.',
          action:
              'Entscheide anhand deiner eigenen Routine und deines Befindens, ob du eine Aktivität erfassen möchtest.',
          priority: 38,
          generatedAt: now,
          sources: const ['Bestätigte manuelle Workouts'],
          limitations: const ['Beschwerden und Verletzungen haben Vorrang'],
        ),
      );
    }

    candidates.sort((a, b) => b.priority.compareTo(a.priority));
    return candidates.take(3).toList(growable: false);
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
