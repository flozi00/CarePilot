import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/recommendation_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const profile = UserProfile(
    id: 'profile',
    goal: 'Wohlbefinden',
    diet: 'Mischkost',
    activityLevel: 'moderat',
    caloriesVisible: false,
    completed: true,
  );

  test('unresolved safety assessment always outranks nutrition', () {
    final recommendations = const RecommendationEngine().generate(
      RecommendationContext(
        profile: profile,
        nutrition: NutritionSummary(proteinG: 10, fiberG: 3, mealCount: 1),
        safetyAssessments: [
          SafetyAssessment(
            severity: SafetySeverity.major,
            title: 'Kombination prüfen',
            problem: 'Mögliche erhebliche Interaktion',
            action: 'Apotheke konsultieren',
            evidenceQuality: 'hoch',
            source: 'Testregel',
            reviewedAt: null,
            ruleId: 'rule-1',
          ),
        ],
        dueMedicationCount: 1,
        dataCompleteness: 1,
      ),
      DateTime.utc(2026, 7, 16, 12),
    );

    expect(recommendations.first.kind, RecommendationKind.safety);
    expect(recommendations.first.action, contains('Apotheke'));
    expect(
      recommendations.map((value) => value.priority),
      orderedEquals(
        [...recommendations.map((value) => value.priority)]
          ..sort((a, b) => b.compareTo(a)),
      ),
    );
  });

  test('poor sleep stays descriptive without judging readiness', () {
    final result = const RecommendationEngine().generate(
      const RecommendationContext(
        profile: profile,
        nutrition: NutritionSummary(proteinG: 80, fiberG: 30, mealCount: 3),
        safetyAssessments: [],
        dueMedicationCount: 0,
        dataCompleteness: 1,
        sleepHours: 5.2,
      ),
      DateTime.utc(2026, 7, 16, 12),
    );

    final recovery = result.singleWhere(
      (value) => value.kind == RecommendationKind.recovery,
    );
    expect(recovery.action, contains('beurteilt keine Belastbarkeit'));
    expect(
      recovery.limitations,
      contains('Keine medizinische Ursache abgeleitet'),
    );
  });

  test('does not claim low imported activity when steps are unavailable', () {
    final result = const RecommendationEngine().generate(
      const RecommendationContext(
        profile: profile,
        nutrition: NutritionSummary(proteinG: 80, fiberG: 30, mealCount: 3),
        safetyAssessments: [],
        dueMedicationCount: 0,
        dataCompleteness: 0.75,
      ),
      DateTime.utc(2026, 7, 16, 12),
    );

    expect(
      result.where((value) => value.kind == RecommendationKind.activity),
      isEmpty,
    );
  });

  test('nutrition guidance never names an unverified food for allergies', () {
    const allergyProfile = UserProfile(
      id: 'profile',
      goal: 'Wohlbefinden',
      diet: 'Mischkost',
      activityLevel: 'moderat',
      caloriesVisible: false,
      completed: true,
      allergies: ['Hülsenfrüchte'],
    );
    final result = const RecommendationEngine().generate(
      const RecommendationContext(
        profile: allergyProfile,
        nutrition: NutritionSummary(proteinG: 10, fiberG: 2, mealCount: 1),
        safetyAssessments: [],
        dueMedicationCount: 0,
        dataCompleteness: 0.75,
      ),
      DateTime.utc(2026, 7, 16, 12),
    );

    final nutrition = result.singleWhere(
      (value) => value.kind == RecommendationKind.nutrition,
    );
    expect(nutrition.action, contains('dir bereits bekanntes Lebensmittel'));
    expect(nutrition.limitations.single, contains('Allergien'));
  });

  test(
    'suppresses nutrition deficits but retains safety and data-quality guidance for incomplete totals',
    () {
      final result = const RecommendationEngine().generate(
        RecommendationContext(
          profile: profile,
          nutrition: const NutritionSummary(
            proteinG: 10,
            fiberG: 2,
            mealCount: 1,
            quickNutritionEntryCount: 1,
          ),
          safetyAssessments: [
            SafetyAssessment(
              severity: SafetySeverity.major,
              title: 'Kombination prüfen',
              problem: 'Mögliche erhebliche Interaktion',
              action: 'Apotheke konsultieren',
              evidenceQuality: 'hoch',
              source: 'Testregel',
              reviewedAt: null,
              ruleId: 'rule-1',
            ),
          ],
          dueMedicationCount: 0,
          dataCompleteness: 0.25,
        ),
        DateTime.utc(2026, 7, 16, 12),
      );

      expect(
        result.where((value) => value.kind == RecommendationKind.nutrition),
        isEmpty,
      );
      expect(
        result.map((value) => value.kind),
        containsAll([
          RecommendationKind.safety,
          RecommendationKind.dataQuality,
        ]),
      );
    },
  );

  test(
    'confirmed high recent workload produces cautious recovery guidance',
    () {
      final result = const RecommendationEngine().generate(
        RecommendationContext(
          profile: profile,
          nutrition: const NutritionSummary(
            proteinG: 80,
            fiberG: 30,
            mealCount: 3,
          ),
          safetyAssessments: const [],
          dueMedicationCount: 0,
          dataCompleteness: 1,
          recentWorkoutMinutes: 210,
          recentHighEffortWorkouts: 2,
          lastWorkoutAt: DateTime.utc(2026, 7, 15),
        ),
        DateTime.utc(2026, 7, 16, 12),
      );

      final recovery = result.singleWhere(
        (value) => value.title == 'Trainingsbelastung bewusst prüfen',
      );
      expect(recovery.sources, contains('Bestätigte manuelle Workouts'));
      expect(
        recovery.action,
        contains('beurteilt keine Trainingsbereitschaft'),
      );
    },
  );
}
