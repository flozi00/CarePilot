import 'package:carepilot/core/domain/cycle_tracking.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/security/health_report_service.dart';
import 'package:carepilot/core/security/pdf_report_service.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:carepilot/l10n/health_report_copy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart' show Locale;

void main() {
  final germanLocalizations = lookupAppLocalizations(const Locale('de'));
  final englishLocalizations = lookupAppLocalizations(const Locale('en'));
  final germanCopy = healthReportCopy(germanLocalizations);
  final englishCopy = healthReportCopy(englishLocalizations);

  test('range report includes localized cycle facts without inference', () {
    final report = const HealthReportService().buildRange(
      copy: englishCopy,
      profile: const UserProfile(
        id: 'profile',
        goal: 'Wellbeing',
        diet: 'No preference',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      ),
      start: DateTime(2026, 7, 1),
      endExclusive: DateTime(2026, 7, 3),
      nutrition: const NutritionSummary(),
      meals: const [],
      medications: const [],
      observations: const [],
      workouts: const [],
      labResults: const [],
      cycleEntries: [
        CycleEntry(
          id: 'cycle',
          date: DateTime(2026, 7, 2),
          flow: MenstrualFlow.light,
          symptoms: const {CycleSymptom.cramps},
          symptomIntensity: 4,
          notes: 'Needed rest',
        ),
      ],
      generatedAt: DateTime(2026, 7, 3),
    );

    expect(report, contains('CYCLE ENTRIES FOR THE PERIOD'));
    expect(
      report,
      contains(
        'bleeding: Light; symptoms: Cramps; symptom intensity: 4/5; '
        'notes: Needed rest',
      ),
    );
    expect(report, isNot(contains('cause')));
    expect(report, isNot(contains('predict')));
  });

  test('normalizes hostile user text without losing printable Unicode', () {
    final controls = String.fromCharCodes([
      ...List<int>.generate(0x20, (index) => index),
      ...List<int>.generate(0x21, (index) => 0x7f + index),
      0x061c,
      ...List<int>.generate(3, (index) => 0x200b + index),
      0x200e,
      0x200f,
      ...List<int>.generate(5, (index) => 0x202a + index),
      0x2028,
      0x2029,
      ...List<int>.generate(10, (index) => 0x2066 + index),
      0xfeff,
    ]);
    final hostile = 'sichtbar$controls lesbar';
    final medication = Medication(
      id: 'medication',
      name: hostile,
      ingredients: [
        MedicationIngredient(name: hostile, amount: 10, unit: hostile),
      ],
      scheduleHour: 8,
      scheduleMinute: 0,
      isSupplement: false,
      createdAt: DateTime(2026, 7, 16),
    );
    final lab = LabResult(
      id: 'lab',
      testName: hostile,
      value: 30,
      unit: hostile,
      collectedAt: DateTime(2026, 7, 16),
      source: hostile,
    );
    final profile = UserProfile(
      id: 'profile',
      goal: hostile,
      diet: hostile,
      activityLevel: hostile,
      caloriesVisible: false,
      completed: true,
    );
    final service = const HealthReportService();

    final weeklyReport = service.build(
      copy: germanCopy,
      profile: profile,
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
        limitations: [hostile],
      ),
      medications: [medication],
      observations: [
        MedicationObservation(
          id: 'observation',
          medicationId: medication.id,
          recordedAt: DateTime(2026, 7, 16),
          text: hostile,
          severity: 2,
        ),
      ],
      workouts: const [],
      labResults: [lab],
      generatedAt: DateTime(2026, 7, 16, 12),
    );
    final rangeReport = service.buildRange(
      copy: germanCopy,
      profile: profile,
      start: DateTime(2026, 7, 15),
      endExclusive: DateTime(2026, 7, 17),
      nutrition: const NutritionSummary(),
      meals: const [],
      medications: [medication],
      observations: [
        MedicationObservation(
          id: 'range-observation',
          medicationId: medication.id,
          recordedAt: DateTime(2026, 7, 16),
          text: hostile,
          severity: 2,
        ),
      ],
      workouts: const [],
      labResults: [lab],
      generatedAt: DateTime(2026, 7, 17),
    );

    for (final report in [weeklyReport, rangeReport]) {
      expect(report, contains('sichtbar lesbar'));
      expect(
        report.runes.every(
          (codePoint) =>
              codePoint == 0x0a || !_isUnsafeFieldCodePoint(codePoint),
        ),
        isTrue,
      );
    }
  });

  test('keeps printable non-Latin user text in the plain-text report', () {
    final report = const HealthReportService().build(
      copy: germanCopy,
      profile: const UserProfile(
        id: 'profile',
        goal: 'Wohlbefinden in Café 東京',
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
        limitations: const [],
      ),
      medications: const [],
      observations: const [],
      workouts: const [],
      labResults: const [],
      generatedAt: DateTime(2026, 7, 16, 12),
    );

    expect(report, contains('Wohlbefinden in Café 東京'));
  });

  test('report labels limitations and does not claim causality', () {
    final report = const HealthReportService().build(
      copy: germanCopy,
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

  test(
    'reports disclose quick totals and only show complete nutrient fields',
    () {
      const profile = UserProfile(
        id: 'profile',
        goal: 'Wohlbefinden',
        diet: 'Mischkost',
        activityLevel: 'moderat',
        caloriesVisible: true,
        completed: true,
      );
      final quickMeal = Meal(
        id: 'quick',
        eatenAt: DateTime(2026, 7, 16, 12),
        slot: MealSlot.lunch,
        items: const [],
        quickNutrition: QuickNutritionEntry(
          energyKcal: 1200,
          carbsG: 150,
          fatG: 35,
        ),
      );
      final service = const HealthReportService();

      final range = service.buildRange(
        copy: germanCopy,
        profile: profile,
        start: DateTime(2026, 7, 15),
        endExclusive: DateTime(2026, 7, 17),
        nutrition: const NutritionSummary(
          energyKcal: 1200,
          quickNutritionEntryCount: 1,
          incompleteQuickNutritionEntryCount: 1,
          hasCompleteEnergyKcalData: true,
          hasCompleteProteinData: false,
          hasCompleteCarbsData: true,
          hasCompleteFatData: true,
        ),
        meals: [quickMeal],
        medications: const [],
        observations: const [],
        workouts: const [],
        labResults: const [],
        generatedAt: DateTime(2026, 7, 17),
      );
      final weekly = service.build(
        copy: germanCopy,
        profile: profile,
        weeklyReport: WeeklyReport(
          start: DateTime(2026, 7, 10),
          end: DateTime(2026, 7, 16),
          averageEnergy: 0,
          averageProtein: 80,
          averageFiber: 12,
          adherencePercent: 0,
          adherenceAssessable: false,
          mealDays: 4,
          priorities: const [],
          limitations: const [],
          quickNutritionEntryCount: 1,
          hasCompleteEnergyKcalData: true,
          hasCompleteProteinData: true,
          hasCompleteCarbsData: true,
          hasCompleteFatData: true,
        ),
        medications: const [],
        observations: const [],
        workouts: const [],
        labResults: const [],
        generatedAt: DateTime(2026, 7, 17),
      );

      expect(range, contains('Bestätigte Mahlzeiten: 0'));
      expect(range, contains('Tage mit Mahlzeitendokumentation: 1/2'));
      expect(range, contains('Durchschnitt Energie: 600 kcal/Tag'));
      expect(range, isNot(contains('Durchschnitt Protein:')));
      expect(range, isNot(contains('Durchschnitt Ballaststoffe:')));
      expect(
        range,
        isNot(contains('${germanCopy.weekday(quickMeal.eatenAt.weekday)}: 1')),
      );
      expect(
        range,
        contains(germanLocalizations.healthReportQuickNutritionLimitation(1)),
      );

      expect(weekly, contains('Protein: 80,0 g/Tag'));
      expect(weekly, isNot(contains('Ballaststoffe:')));
      expect(
        weekly,
        contains(germanLocalizations.healthReportQuickNutritionLimitation(1)),
      );
    },
  );

  test(
    'weekly report keeps quick-total days neutral while disclosing missing food meals',
    () {
      const profile = UserProfile(
        id: 'profile',
        goal: 'Well-being',
        diet: 'Balanced',
        activityLevel: 'moderate',
        caloriesVisible: false,
        completed: true,
      );
      final weeklyReport = WeeklyReport(
        start: DateTime(2026, 7, 10),
        end: DateTime(2026, 7, 16),
        averageEnergy: 0,
        averageProtein: 0,
        averageFiber: 0,
        adherencePercent: 0,
        adherenceAssessable: false,
        mealDays: 7,
        foodBackedMealDays: 0,
        priorities: ['Mahlzeiten an mehr Tagen vollständig erfassen'],
        limitations: ['Nicht alle Tage enthalten vollständige Mahlzeiten'],
        quickNutritionEntryCount: 7,
      );
      final service = const HealthReportService();

      final german = service.build(
        copy: germanCopy,
        profile: profile,
        weeklyReport: weeklyReport,
        medications: const [],
        observations: const [],
        workouts: const [],
        labResults: const [],
        generatedAt: DateTime(2026, 7, 17),
      );
      final english = service.build(
        copy: englishCopy,
        profile: profile,
        weeklyReport: weeklyReport,
        medications: const [],
        observations: const [],
        workouts: const [],
        labResults: const [],
        generatedAt: DateTime(2026, 7, 17),
      );

      expect(
        german,
        contains(germanLocalizations.healthReportWeeklyMealDays(7)),
      );
      expect(
        german,
        contains(germanLocalizations.trendLimitationIncompleteMeals),
      );
      expect(
        english,
        contains(englishLocalizations.healthReportWeeklyMealDays(7)),
      );
      expect(
        english,
        contains(englishLocalizations.trendLimitationIncompleteMeals),
      );
      expect(
        english,
        isNot(contains('Nicht alle Tage enthalten vollständige Mahlzeiten')),
      );
    },
  );

  test(
    'build and buildRange use the selected DE or EN copy without mixed report chrome',
    () async {
      final food = Food(
        id: 'food',
        name: 'Oats',
        energyKcal: 370,
        proteinG: 13,
        carbsG: 60,
        fatG: 7,
        fiberG: 10,
        confidence: DataConfidence.verified,
        source: 'label',
      );
      final profile = const UserProfile(
        id: 'profile',
        goal: 'Well-being',
        diet: 'Omnivorous',
        activityLevel: 'moderate',
        caloriesVisible: true,
        completed: true,
      );
      final medication = Medication(
        id: 'medication',
        name: 'Example supplement',
        ingredients: const [
          MedicationIngredient(name: 'Vitamin D', amount: 10, unit: 'µg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime(2026, 7, 1),
      );
      final observation = MedicationObservation(
        id: 'observation',
        medicationId: medication.id,
        recordedAt: DateTime(2026, 7, 13, 9, 30),
        text: 'Tired',
        severity: 2,
      );
      final workout = ManualWorkout(
        id: 'workout',
        type: WorkoutType.strength,
        startedAt: DateTime(2026, 7, 13, 18),
        durationMinutes: 45,
        perceivedExertion: 6,
        sets: const [],
      );
      final lab = LabResult(
        id: 'lab',
        testName: 'Vitamin D',
        value: 30,
        unit: 'ng/mL',
        collectedAt: DateTime(2026, 7, 14),
        source: 'Laboratory',
        referenceMaximum: 50,
      );
      String rangeReport(HealthReportCopy copy) =>
          const HealthReportService().buildRange(
            copy: copy,
            profile: profile,
            start: DateTime(2026, 7, 13),
            endExclusive: DateTime(2026, 7, 15),
            nutrition: const NutritionSummary(
              energyKcal: 4000,
              proteinG: 26,
              fiberG: 20,
            ),
            meals: [
              Meal(
                id: 'meal',
                eatenAt: DateTime(2026, 7, 13, 8),
                slot: MealSlot.breakfast,
                items: [MealItem(food: food, grams: 100)],
              ),
            ],
            medications: [medication],
            observations: [observation],
            workouts: [workout],
            labResults: [lab],
            bodyMeasurements: [
              BodyMeasurement(
                id: 'measurement',
                type: BodyMeasurementType.waist,
                centimeters: 81.5,
                recordedAt: DateTime(2026, 7, 14),
              ),
            ],
            generatedAt: DateTime(2026, 7, 15, 12),
          );
      String weeklyReport(HealthReportCopy copy) =>
          const HealthReportService().build(
            copy: copy,
            profile: profile,
            weeklyReport: WeeklyReport(
              start: DateTime(2026, 7, 9),
              end: DateTime(2026, 7, 15),
              averageEnergy: 0,
              averageProtein: 13,
              averageFiber: 10,
              adherencePercent: 80,
              adherenceAssessable: true,
              mealDays: 4,
              priorities: const [],
              limitations: const [],
            ),
            medications: [medication],
            observations: [observation],
            workouts: [workout],
            labResults: [lab],
            generatedAt: DateTime(2026, 7, 15, 12),
          );

      final germanRange = rangeReport(germanCopy);
      final englishRange = rangeReport(englishCopy);
      final germanWeekly = weeklyReport(germanCopy);
      final englishWeekly = weeklyReport(englishCopy);

      expect(germanRange, contains('Zeitraum: 13.07.2026 bis 14.07.2026'));
      expect(germanRange, contains('Durchschnitt Protein: 13,0 g/Tag'));
      expect(germanRange, contains('Durchschnitt Energie: 2.000 kcal/Tag'));
      expect(germanRange, contains('Taille: 81,5 cm'));
      expect(
        germanRange,
        contains('Laborbereich nicht angegeben bis 50 ng/mL'),
      );
      expect(germanWeekly, contains('Erstellt: 15.07.2026 12:00'));
      expect(germanWeekly, contains('Dokumentierte Einnahme-Adhärenz: 80 %'));

      expect(englishRange, contains('Period: 7/13/2026 to 7/14/2026'));
      expect(englishRange, contains('Average protein: 13.0 g/day'));
      expect(englishRange, contains('Average energy: 2,000 kcal/day'));
      expect(englishRange, contains('Waist: 81.5 cm'));
      expect(
        englishRange,
        contains('Laboratory range not specified to 50 ng/mL'),
      );
      expect(englishWeekly, contains('Created: 7/15/2026 12:00'));
      expect(englishWeekly, contains('Documented intake adherence: 80 %'));

      for (final report in [englishRange, englishWeekly]) {
        expect(report, isNot(contains('Zeitraum:')));
        expect(report, isNot(contains('Durchschnitt')));
        expect(report, isNot(contains('MEDIKAMENTE UND SUPPLEMENTE')));
        expect(report, isNot(contains('keine Kausalitätsaussage')));
      }
      for (final report in [germanRange, germanWeekly]) {
        expect(report, isNot(contains('Period:')));
        expect(report, isNot(contains('Average protein:')));
        expect(report, isNot(contains('MEDICATIONS AND SUPPLEMENTS')));
        expect(report, isNot(contains('no causal statement')));
      }

      for (final report in [germanRange, englishRange]) {
        expect(report.runes.every((codePoint) => codePoint <= 0xff), isTrue);
      }
      final englishPdf = await const PdfReportService().build(
        englishRange,
        copy: PdfReportCopy(
          title: englishLocalizations.pdfReportDocumentTitle,
          subject: englishLocalizations.pdfReportDocumentSubject,
          unencryptedFileNotice:
              englishLocalizations.pdfReportUnencryptedFileNotice,
        ),
      );
      expect(
        englishPdf.take(5),
        orderedEquals(const [0x25, 0x50, 0x44, 0x46, 0x2d]),
      );
    },
  );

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
      copy: germanCopy,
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
    expect(report, contains('Durchschnitt Protein: 13,0 g/Tag'));
    expect(report, contains('KÖRPERMESSUNGEN IM ZEITRAUM'));
    expect(report, contains('Taille: 81,5 cm'));
    expect(report, isNot(contains('–')));
    expect(report, contains('Laborbereich nicht angegeben bis 50 ng/mL'));
    expect(report.runes.every((codePoint) => codePoint <= 0xff), isTrue);
    expect(
      (await const PdfReportService().build(
        report,
        copy: const PdfReportCopy(
          title: 'CarePilot Gesundheitsbericht',
          subject: 'Lokal erzeugter Gesundheitsbericht',
          unencryptedFileNotice: 'Unverschlüsselte Datei: Nur bewusst teilen.',
        ),
      )).take(5),
      orderedEquals(const [0x25, 0x50, 0x44, 0x46, 0x2d]),
    );
  });
}

bool _isUnsafeFieldCodePoint(int codePoint) =>
    (codePoint >= 0x00 && codePoint <= 0x1f) ||
    (codePoint >= 0x7f && codePoint <= 0x9f) ||
    codePoint == 0x061c ||
    (codePoint >= 0x200b && codePoint <= 0x200d) ||
    (codePoint >= 0x200e && codePoint <= 0x200f) ||
    codePoint == 0x2028 ||
    codePoint == 0x2029 ||
    (codePoint >= 0x202a && codePoint <= 0x202e) ||
    (codePoint >= 0x2066 && codePoint <= 0x206f) ||
    codePoint == 0xfeff;
