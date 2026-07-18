import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/security/health_report_service.dart';
import 'package:carepilot/core/security/pdf_report_service.dart';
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

  test('range report remains renderable by the local PDF exporter', () async {
    final food = Food(
      id: 'food',
      name: 'Hafer',
      energyKcal: 370,
      proteinG: 13,
      carbsG: 60,
      fatG: 7,
      fiberG: 10,
      confidence: DataConfidence.verified,
      source: 'label',
    );
    final report = const HealthReportService().buildRange(
      profile: const UserProfile(
        id: 'profile',
        goal: 'Wohlbefinden',
        diet: 'Mischkost',
        activityLevel: 'moderat',
        caloriesVisible: false,
        completed: true,
      ),
      start: DateTime(2026, 7, 13),
      endExclusive: DateTime(2026, 7, 15),
      nutrition: const NutritionSummary(proteinG: 26, fiberG: 20),
      meals: [
        Meal(
          id: 'meal',
          eatenAt: DateTime(2026, 7, 13, 8),
          slot: MealSlot.breakfast,
          items: [MealItem(food: food, grams: 100)],
        ),
      ],
      medications: const [],
      observations: const [],
      workouts: const [],
      labResults: [
        LabResult(
          id: 'lab',
          testName: 'Vitamin D',
          value: 30,
          unit: 'ng/mL',
          collectedAt: DateTime(2026, 7, 14),
          source: 'Labor',
          referenceMaximum: 50,
        ),
      ],
      bodyMeasurements: [
        BodyMeasurement(
          id: 'measurement',
          type: BodyMeasurementType.waist,
          centimeters: 81.5,
          recordedAt: DateTime(2026, 7, 14),
        ),
      ],
      generatedAt: DateTime(2026, 7, 15),
    );

    expect(report, contains('Zeitraum: 13.07.2026 bis 14.07.2026'));
    expect(report, contains('Frühstück: 1'));
    expect(report, contains('Montag: 1'));
    expect(report, contains('Durchschnitt Protein: 13.0 g/Tag'));
    expect(report, contains('KÖRPERMESSUNGEN IM ZEITRAUM'));
    expect(report, contains('Taille: 81.5 cm'));
    expect(report, isNot(contains('–')));
    expect(report, contains('Laborbereich nicht angegeben bis 50.0 ng/mL'));
    expect(report.runes.every((codePoint) => codePoint <= 0xff), isTrue);
    expect(
      (await const PdfReportService().build(report)).take(5),
      orderedEquals(const [0x25, 0x50, 0x44, 0x46, 0x2d]),
    );
  });
}
