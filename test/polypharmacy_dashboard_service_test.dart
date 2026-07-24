import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/polypharmacy_dashboard_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = PolypharmacyDashboardService();
  final today = DateTime(2026, 7, 18, 10);

  Medication medication({
    required String id,
    required String name,
    required List<MedicationIngredient> ingredients,
    String? prescriber,
    DateTime? startDate,
    DateTime? endDate,
    int hour = 8,
    int minute = 0,
  }) => Medication(
    id: id,
    name: name,
    ingredients: ingredients,
    scheduleHour: hour,
    scheduleMinute: minute,
    isSupplement: false,
    createdAt: DateTime.utc(2026),
    prescriber: prescriber,
    startDate: startDate,
    endDate: endDate,
  );

  void expectUnresolvedIngredientCannotReconcile(
    MedicationIngredient unresolvedIngredient,
  ) {
    final duplicateDashboard = service.build([
      medication(
        id: 'unresolved',
        name: 'Unresolved product',
        prescriber: 'Praxis',
        ingredients: [unresolvedIngredient],
      ),
      medication(
        id: 'trusted-sertraline',
        name: 'Trusted product',
        prescriber: 'Praxis',
        ingredients: const [
          MedicationIngredient(name: 'Sertraline', amount: 50, unit: 'mg'),
        ],
      ),
    ], asOf: today);

    expect(duplicateDashboard.activeMedicationCount, 2);
    expect(duplicateDashboard.activeIngredientEntryCount, 2);
    expect(duplicateDashboard.uniqueActiveIngredientCount, 1);
    expect(
      duplicateDashboard.prescriberGroups.single.medications.map(
        (medication) => medication.name,
      ),
      ['Trusted product', 'Unresolved product'],
    );
    expect(duplicateDashboard.observations, isEmpty);

    final sharedClassDashboard = service.build([
      medication(
        id: 'unresolved',
        name: 'Unresolved product',
        ingredients: [unresolvedIngredient],
      ),
      medication(
        id: 'trusted-johanniskraut',
        name: 'Trusted product',
        ingredients: const [
          MedicationIngredient(
            name: 'Johanniskraut',
            amount: 1,
            unit: 'Kapsel',
          ),
        ],
      ),
    ], asOf: today);

    expect(sharedClassDashboard.activeIngredientEntryCount, 2);
    expect(sharedClassDashboard.uniqueActiveIngredientCount, 1);
    expect(sharedClassDashboard.observations, isEmpty);
  }

  test('groups active plans and recognizes duplicate catalog aliases', () {
    final dashboard = service.build([
      medication(
        id: 'zoloft',
        name: 'Zoloft',
        prescriber: 'Praxis Nord',
        ingredients: const [
          MedicationIngredient(name: 'Zoloft', amount: 50, unit: 'mg'),
        ],
      ),
      medication(
        id: 'sertralin',
        name: 'Sertralin',
        prescriber: 'Praxis Nord',
        ingredients: const [
          MedicationIngredient(name: 'Sertralin', amount: 50, unit: 'mg'),
        ],
      ),
      medication(
        id: 'johanniskraut',
        name: 'Johanniskraut',
        prescriber: 'Praxis Süd',
        ingredients: const [
          MedicationIngredient(
            name: 'Johanniskraut',
            amount: 1,
            unit: 'Kapsel',
          ),
        ],
      ),
    ], asOf: today);

    expect(dashboard.activeMedicationCount, 3);
    expect(dashboard.activeIngredientEntryCount, 3);
    expect(dashboard.uniqueActiveIngredientCount, 2);
    expect(dashboard.prescriberGroups, hasLength(2));
    expect(dashboard.prescriberGroups.first.prescriber, 'Praxis Nord');
    expect(
      dashboard.prescriberGroups.first.medications.map((entry) => entry.id),
      ['sertralin', 'zoloft'],
    );

    final duplicate = dashboard.observations.singleWhere(
      (observation) =>
          observation.kind == MedicationListObservationKind.duplicateIngredient,
    );
    expect(duplicate.subject, 'sertraline');
    expect(duplicate.medicationNames, ['Sertralin', 'Zoloft']);

    final sharedClass = dashboard.observations.singleWhere(
      (observation) =>
          observation.kind == MedicationListObservationKind.sharedClass,
    );
    expect(sharedClass.subject, 'serotonergic');
    expect(sharedClass.ingredientNames, ['sertraline', "st. john's wort"]);
  });

  test('excludes inactive and end-dated records from every derived result', () {
    final dashboard = service.build([
      medication(
        id: 'active',
        name: 'Aktiv',
        prescriber: 'Praxis',
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
      medication(
        id: 'ended',
        name: 'Abgeschlossen',
        prescriber: 'Praxis',
        endDate: DateTime(2026, 7, 17),
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
      medication(
        id: 'future',
        name: 'Zukünftig',
        prescriber: 'Andere Praxis',
        startDate: DateTime(2026, 7, 19),
        ingredients: const [
          MedicationIngredient(name: 'Paracetamol', amount: 500, unit: 'mg'),
        ],
      ),
    ], asOf: today);

    expect(dashboard.activeMedicationCount, 1);
    expect(dashboard.activeIngredientEntryCount, 1);
    expect(dashboard.prescriberGroups.single.medications.single.id, 'active');
    expect(dashboard.observations, isEmpty);
  });

  test('ignores malformed medications and malformed ingredient rows', () {
    final dashboard = service.build([
      medication(
        id: 'usable',
        name: 'Gültig',
        ingredients: [
          const MedicationIngredient(
            name: 'Ibuprofen',
            amount: 400,
            unit: 'mg',
          ),
          MedicationIngredient(
            name: 'Ungültig',
            amount: double.nan,
            unit: 'mg',
          ),
          const MedicationIngredient(
            name: 'Ohne Einheit',
            amount: 1,
            unit: ' ',
          ),
        ],
      ),
      medication(
        id: ' ',
        name: 'Ohne ID',
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
      medication(
        id: 'time',
        name: 'Ungültige Zeit',
        hour: 27,
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
      medication(
        id: 'dates',
        name: 'Ungültiger Zeitraum',
        startDate: DateTime(2026, 7, 20),
        endDate: DateTime(2026, 7, 17),
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
      medication(
        id: 'c1',
        name: 'C1\u0085Steuerzeichen',
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
      medication(
        id: 'bidi',
        name: 'Bidirektional\u202EText',
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
    ], asOf: today);

    expect(dashboard.activeMedicationCount, 1);
    expect(dashboard.activeIngredientEntryCount, 1);
    expect(dashboard.uniqueActiveIngredientCount, 1);
    expect(dashboard.prescriberGroups.single.prescriber, isNull);
  });

  test('uses documented class flags for otherwise unknown ingredients', () {
    final dashboard = service.build([
      medication(
        id: 'first',
        name: 'Erstes Produkt',
        ingredients: const [
          MedicationIngredient(
            name: 'Alpha',
            amount: 1,
            unit: 'mg',
            classFlags: ['shared category'],
          ),
        ],
      ),
      medication(
        id: 'second',
        name: 'Zweites Produkt',
        ingredients: const [
          MedicationIngredient(
            name: 'Beta',
            amount: 1,
            unit: 'mg',
            classFlags: ['Shared Category'],
          ),
        ],
      ),
    ], asOf: today);

    final observation = dashboard.observations.single;
    expect(observation.kind, MedicationListObservationKind.sharedClass);
    expect(observation.subject, 'shared category');
    expect(observation.ingredientNames, ['Alpha', 'Beta']);
  });

  test(
    'keeps manually unresolved ingredients out of reconciliation claims',
    () {
      expectUnresolvedIngredientCannotReconcile(
        const MedicationIngredient(
          name: 'Zoloft',
          amount: 50,
          unit: 'mg',
          canonicalId: 'sertraline',
          canonicalName: 'sertraline',
          classFlags: ['serotonergic'],
          requiresManualIdentityReview: true,
        ),
      );
    },
  );

  test(
    'keeps compatibility-unresolved ingredients out of reconciliation claims',
    () {
      expectUnresolvedIngredientCannotReconcile(
        const MedicationIngredient(
          name: 'Zoloft',
          amount: 50,
          unit: 'mg',
          canonicalId: 'sertraline',
          canonicalName: 'sertraline',
          classFlags: ['serotonergic'],
          isCompatibilityUnresolved: true,
        ),
      );
    },
  );

  test(
    'keeps observations and appointment questions non-clinical and bounded',
    () {
      final dashboard = service.build([
        medication(
          id: 'one',
          name: 'Produkt Eins',
          prescriber: 'Praxis A',
          ingredients: const [
            MedicationIngredient(name: 'Zoloft', amount: 1, unit: 'mg'),
          ],
        ),
        medication(
          id: 'two',
          name: 'Produkt Zwei',
          ingredients: const [
            MedicationIngredient(name: 'Sertralin', amount: 1, unit: 'mg'),
          ],
        ),
        medication(
          id: 'three',
          name: 'Produkt Drei',
          prescriber: 'Praxis B',
          ingredients: const [
            MedicationIngredient(name: 'Johanniskraut', amount: 1, unit: 'mg'),
          ],
        ),
      ], asOf: today);

      final wording = [
        ...dashboard.observations.map((observation) => observation.description),
        ...dashboard.reviewQuestions,
      ].join(' ').toLowerCase();
      for (final forbidden in [
        'sicher',
        'gefähr',
        'wechselwirkung',
        'dosis',
        'einnehmen',
        'absetzen',
        'ändern',
      ]) {
        expect(wording, isNot(contains(forbidden)));
      }
      expect(dashboard.reviewQuestions, isNotEmpty);
      expect(dashboard.reviewQuestions.length, lessThanOrEqualTo(4));
      expect(dashboard.observations.length, lessThanOrEqualTo(6));
    },
  );

  test('returns a clear empty dashboard without active usable records', () {
    final dashboard = service.build([
      medication(
        id: 'ended',
        name: 'Abgeschlossen',
        endDate: DateTime(2026, 7, 17),
        ingredients: const [
          MedicationIngredient(name: 'Ibuprofen', amount: 400, unit: 'mg'),
        ],
      ),
    ], asOf: today);

    expect(dashboard.isEmpty, isTrue);
    expect(dashboard.prescriberGroups, isEmpty);
    expect(dashboard.observations, isEmpty);
    expect(dashboard.reviewQuestions, isEmpty);
  });
}
