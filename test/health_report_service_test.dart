import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/security/health_report_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('report labels limitations and does not claim causality', () {
    final report = const HealthReportService().build(
      profile: const UserProfile(
        id: 'profile',
        goal: 'Wohlbefinden',
        diet: 'Mischkost',
        activityLevel: 'moderat',
        caloriesVisible: false,
        completed: true,
      ),
      weeklyReport: WeeklyReport(
        start: DateTime(2026, 7, 10),
        end: DateTime(2026, 7, 16),
        averageEnergy: 0,
        averageProtein: 70,
        averageFiber: 25,
        adherencePercent: 0,
        adherenceAssessable: true,
        mealDays: 4,
        priorities: const [],
        limitations: const ['Drei Tage fehlen'],
      ),
      medications: const [],
      observations: [
        MedicationObservation(
          id: 'o',
          medicationId: 'm',
          recordedAt: DateTime(2026, 7, 16),
          text: 'Müde',
          severity: 2,
        ),
      ],
      workouts: const [],
      labResults: const [],
      generatedAt: DateTime(2026, 7, 16, 12),
    );

    expect(report, contains('keine Diagnose oder Therapieempfehlung'));
    expect(report, contains('keine Kausalitätsaussage'));
    expect(report, contains('Drei Tage fehlen'));
    expect(report, contains('Einnahme-Adhärenz: 0 %'));
  });
}
