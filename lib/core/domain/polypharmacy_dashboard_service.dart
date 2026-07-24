import 'models.dart';
import 'substance_catalog.dart';

/// Produces a small, descriptive view of the locally documented medication
/// list. It intentionally does not assess compatibility, safety, or dosing.
///
/// The result is meant to help someone prepare their list for a pharmacist or
/// appointment. It only reports structural facts from valid, active records.
class PolypharmacyDashboardService {
  const PolypharmacyDashboardService();

  static const _maximumObservations = 6;
  static const _maximumQuestions = 4;

  PolypharmacyDashboard build(
    Iterable<Medication> medications, {
    required DateTime asOf,
  }) {
    final activeMedications = _activeMedications(medications, asOf);
    if (activeMedications.isEmpty) return const PolypharmacyDashboard.empty();

    final activeIngredients = _activeIngredients(activeMedications);
    if (activeIngredients.isEmpty) return const PolypharmacyDashboard.empty();

    final groups = _prescriberGroups(activeMedications);
    final observations = _observations(activeIngredients);
    return PolypharmacyDashboard(
      activeMedicationCount: activeMedications.length,
      activeIngredientEntryCount: activeIngredients.length,
      uniqueActiveIngredientCount: activeIngredients
          .map((ingredient) => ingredient.identity)
          .whereType<String>()
          .toSet()
          .length,
      prescriberGroups: groups,
      observations: observations,
      reviewQuestions: _questions(groups, observations),
    );
  }

  List<Medication> _activeMedications(
    Iterable<Medication> medications,
    DateTime asOf,
  ) {
    final candidates =
        medications
            .where((medication) => _isUsableMedication(medication, asOf))
            .toList(growable: false)
          ..sort(_compareMedication);

    final seenIds = <String>{};
    return candidates
        .where((medication) {
          final id = medication.id.trim();
          return seenIds.add(id);
        })
        .toList(growable: false);
  }

  bool _isUsableMedication(Medication medication, DateTime asOf) {
    if (!_isSafeText(medication.id, maximumLength: 120) ||
        !_isSafeText(medication.name, maximumLength: 160) ||
        medication.scheduleHour < 0 ||
        medication.scheduleHour > 23 ||
        medication.scheduleMinute < 0 ||
        medication.scheduleMinute > 59 ||
        !_hasValidDateRange(medication)) {
      return false;
    }
    return medication.isActiveOn(asOf) &&
        medication.ingredients.any(_isUsableIngredient);
  }

  bool _hasValidDateRange(Medication medication) {
    final startDate = medication.startDate;
    final endDate = medication.endDate;
    if (startDate == null || endDate == null) return true;
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    return !end.isBefore(start);
  }

  bool _isUsableIngredient(MedicationIngredient ingredient) =>
      _isSafeText(ingredient.name, maximumLength: 120) &&
      _isSafeText(ingredient.unit, maximumLength: 24) &&
      ingredient.amount.isFinite &&
      ingredient.amount > 0 &&
      ingredient.amount <= 1000000000;

  bool _isSafeText(String value, {required int maximumLength}) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty &&
        trimmed.length <= maximumLength &&
        !RegExp(
          r'[\u0000-\u001F\u007F-\u009F\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]',
        ).hasMatch(trimmed);
  }

  int _compareMedication(Medication first, Medication second) {
    final nameOrder = _compareText(first.name, second.name);
    if (nameOrder != 0) return nameOrder;
    return first.id.trim().compareTo(second.id.trim());
  }

  int _compareText(String first, String second) {
    final normalizedOrder = SubstanceCatalog.normalizeLoose(
      first,
    ).compareTo(SubstanceCatalog.normalizeLoose(second));
    return normalizedOrder != 0 ? normalizedOrder : first.compareTo(second);
  }

  List<_ActiveIngredient> _activeIngredients(List<Medication> medications) {
    final entries = <_ActiveIngredient>[];
    for (final medication in medications) {
      final seenIdentities = <String>{};
      for (final ingredient in medication.ingredients) {
        final activeIngredient = _toActiveIngredient(medication, ingredient);
        if (activeIngredient == null) continue;
        final identity = activeIngredient.identity;
        if (identity != null && !seenIdentities.add(identity)) continue;
        entries.add(activeIngredient);
      }
    }
    entries.sort(_compareIngredient);
    return entries;
  }

  _ActiveIngredient? _toActiveIngredient(
    Medication medication,
    MedicationIngredient ingredient,
  ) {
    if (!_isUsableIngredient(ingredient)) return null;
    if (_isUnresolvedForReconciliation(ingredient)) {
      // Keep the documented entry in the plan overview, but never infer an
      // identity or class from text that the person still needs to review.
      return _ActiveIngredient(
        medication: medication,
        identity: null,
        displayName: ingredient.name.trim(),
        classFlags: const <String>{},
      );
    }
    final catalogEntry = _catalogEntryFor(ingredient);
    final identity =
        catalogEntry?.id ?? SubstanceCatalog.normalizeLoose(ingredient.name);
    if (identity.isEmpty) return null;

    final classFlags = catalogEntry == null
        ? _normalizedClassFlags(ingredient.classFlags)
        : catalogEntry.classFlags
              .map(SubstanceCatalog.normalizeLoose)
              .where((flag) => flag.isNotEmpty)
              .toSet();
    return _ActiveIngredient(
      medication: medication,
      identity: identity,
      displayName: catalogEntry?.canonicalName ?? ingredient.name.trim(),
      classFlags: classFlags,
    );
  }

  bool _isUnresolvedForReconciliation(MedicationIngredient ingredient) =>
      ingredient.isCompatibilityUnresolved ||
      ingredient.requiresManualIdentityReview;

  SubstanceDefinition? _catalogEntryFor(MedicationIngredient ingredient) {
    final fromName = SubstanceCatalog.resolve(ingredient.name);
    if (fromName != null) return fromName;

    final canonicalName = ingredient.canonicalName;
    if (canonicalName != null &&
        _isSafeText(canonicalName, maximumLength: 120)) {
      final fromCanonicalName = SubstanceCatalog.resolve(canonicalName);
      if (fromCanonicalName != null) return fromCanonicalName;
    }

    final canonicalIdValue = ingredient.canonicalId;
    if (canonicalIdValue == null ||
        !_isSafeText(canonicalIdValue, maximumLength: 80)) {
      return null;
    }
    final canonicalId = canonicalIdValue.trim();
    return SubstanceCatalog.entries
        .where((entry) => entry.id == canonicalId)
        .firstOrNull;
  }

  Set<String> _normalizedClassFlags(Iterable<String> values) => values
      .where((value) => _isSafeText(value, maximumLength: 80))
      .map(SubstanceCatalog.normalizeLoose)
      .where((flag) => flag.isNotEmpty && flag.length <= 80)
      .toSet();

  int _compareIngredient(_ActiveIngredient first, _ActiveIngredient second) {
    final firstIdentity = first.identity;
    final secondIdentity = second.identity;
    if (firstIdentity != null && secondIdentity != null) {
      final identityOrder = firstIdentity.compareTo(secondIdentity);
      if (identityOrder != 0) return identityOrder;
    } else if (firstIdentity != null) {
      return -1;
    } else if (secondIdentity != null) {
      return 1;
    } else {
      final displayNameOrder = _compareText(
        first.displayName,
        second.displayName,
      );
      if (displayNameOrder != 0) return displayNameOrder;
    }
    return _compareMedication(first.medication, second.medication);
  }

  List<MedicationPrescriberGroup> _prescriberGroups(
    List<Medication> medications,
  ) {
    final grouped = <String, _PrescriberBucket>{};
    for (final medication in medications) {
      final prescriber = _usablePrescriber(medication.prescriber);
      final key = prescriber == null
          ? ''
          : SubstanceCatalog.normalizeLoose(prescriber);
      final bucket = grouped.putIfAbsent(
        key,
        () => _PrescriberBucket(prescriber: prescriber),
      );
      bucket.medications.add(medication);
    }

    final groups =
        grouped.values
            .map(
              (bucket) => MedicationPrescriberGroup(
                prescriber: bucket.prescriber,
                medications: bucket.medications..sort(_compareMedication),
              ),
            )
            .toList(growable: false)
          ..sort((first, second) {
            if (first.prescriber == null) {
              return second.prescriber == null ? 0 : 1;
            }
            if (second.prescriber == null) return -1;
            return _compareText(first.prescriber!, second.prescriber!);
          });
    return groups;
  }

  String? _usablePrescriber(String? value) =>
      value != null && _isSafeText(value, maximumLength: 160)
      ? value.trim()
      : null;

  List<MedicationListObservation> _observations(
    List<_ActiveIngredient> ingredients,
  ) {
    final duplicates = <MedicationListObservation>[];
    final byIdentity = <String, List<_ActiveIngredient>>{};
    for (final ingredient in ingredients) {
      final identity = ingredient.identity;
      if (identity == null) continue;
      byIdentity.putIfAbsent(identity, () => []).add(ingredient);
    }
    for (final entries in byIdentity.values) {
      if (entries.map((entry) => entry.medication.id).toSet().length < 2) {
        continue;
      }
      duplicates.add(
        MedicationListObservation(
          kind: MedicationListObservationKind.duplicateIngredient,
          subject: entries.first.displayName,
          medicationNames: _medicationNames(entries),
          ingredientNames: [entries.first.displayName],
        ),
      );
    }

    final classOverlaps = <MedicationListObservation>[];
    final byClass = <String, List<_ActiveIngredient>>{};
    for (final ingredient in ingredients) {
      if (ingredient.identity == null) continue;
      for (final classFlag in ingredient.classFlags) {
        byClass.putIfAbsent(classFlag, () => []).add(ingredient);
      }
    }
    for (final entry in byClass.entries) {
      final distinctIngredients = <String, _ActiveIngredient>{};
      for (final ingredient in entry.value) {
        final identity = ingredient.identity;
        if (identity != null) {
          distinctIngredients.putIfAbsent(identity, () => ingredient);
        }
      }
      if (distinctIngredients.length < 2) continue;
      classOverlaps.add(
        MedicationListObservation(
          kind: MedicationListObservationKind.sharedClass,
          subject: entry.key.replaceAll('-', ' '),
          medicationNames: _medicationNames(entry.value),
          ingredientNames: distinctIngredients.values
              .map((ingredient) => ingredient.displayName)
              .toList(growable: false),
        ),
      );
    }

    final observations = [...duplicates, ...classOverlaps]
      ..sort((first, second) {
        final kindOrder = first.kind.index.compareTo(second.kind.index);
        return kindOrder != 0
            ? kindOrder
            : _compareText(first.subject, second.subject);
      });
    return observations.take(_maximumObservations).toList(growable: false);
  }

  List<String> _medicationNames(Iterable<_ActiveIngredient> ingredients) {
    final names =
        ingredients
            .map((ingredient) => ingredient.medication.name.trim())
            .toSet()
            .toList(growable: false)
          ..sort(_compareText);
    return names;
  }

  List<String> _questions(
    List<MedicationPrescriberGroup> groups,
    List<MedicationListObservation> observations,
  ) {
    final questions = <String>[
      'Ist meine aktuelle Medikamentenliste vollständig und aktuell dokumentiert?',
    ];
    if (groups.length > 1) {
      questions.add(
        'Können wir die Einträge aus verschiedenen verordnenden Stellen gemeinsam abgleichen?',
      );
    }
    if (groups.any((group) => group.prescriber == null)) {
      questions.add(
        'Bei welchen Einträgen sollte ich die verordnende Stelle noch ergänzen?',
      );
    }
    if (observations.any(
      (observation) =>
          observation.kind == MedicationListObservationKind.duplicateIngredient,
    )) {
      questions.add(
        'Können wir die mehrfach dokumentierten Wirkstoffnamen auf meiner Liste gemeinsam abgleichen?',
      );
    }
    if (observations.any(
      (observation) =>
          observation.kind == MedicationListObservationKind.sharedClass,
    )) {
      questions.add(
        'Können wir die dokumentierten Kategorien auf meiner Liste gemeinsam durchgehen?',
      );
    }
    return questions.take(_maximumQuestions).toList(growable: false);
  }
}

class PolypharmacyDashboard {
  PolypharmacyDashboard({
    required this.activeMedicationCount,
    required this.activeIngredientEntryCount,
    required this.uniqueActiveIngredientCount,
    required List<MedicationPrescriberGroup> prescriberGroups,
    required List<MedicationListObservation> observations,
    required List<String> reviewQuestions,
  }) : prescriberGroups = List.unmodifiable(prescriberGroups),
       observations = List.unmodifiable(observations),
       reviewQuestions = List.unmodifiable(reviewQuestions);

  const PolypharmacyDashboard.empty()
    : activeMedicationCount = 0,
      activeIngredientEntryCount = 0,
      uniqueActiveIngredientCount = 0,
      prescriberGroups = const [],
      observations = const [],
      reviewQuestions = const [];

  final int activeMedicationCount;
  final int activeIngredientEntryCount;
  final int uniqueActiveIngredientCount;
  final List<MedicationPrescriberGroup> prescriberGroups;
  final List<MedicationListObservation> observations;
  final List<String> reviewQuestions;

  bool get isEmpty => activeMedicationCount == 0;
}

class MedicationPrescriberGroup {
  MedicationPrescriberGroup({
    required this.prescriber,
    required List<Medication> medications,
  }) : medications = List.unmodifiable(medications);

  final String? prescriber;
  final List<Medication> medications;
}

enum MedicationListObservationKind { duplicateIngredient, sharedClass }

class MedicationListObservation {
  MedicationListObservation({
    required this.kind,
    required this.subject,
    required List<String> medicationNames,
    required List<String> ingredientNames,
  }) : medicationNames = List.unmodifiable(medicationNames),
       ingredientNames = List.unmodifiable(ingredientNames);

  final MedicationListObservationKind kind;
  final String subject;
  final List<String> medicationNames;
  final List<String> ingredientNames;

  String get description => switch (kind) {
    MedicationListObservationKind.duplicateIngredient =>
      'Der dokumentierte Wirkstoff „$subject“ erscheint in mehr als einem aktiven Plan: ${_shortList(medicationNames)}.',
    MedicationListObservationKind.sharedClass =>
      'Mehrere dokumentierte Wirkstoffe tragen die gleiche hinterlegte Kategorie „$subject“: ${_shortList(ingredientNames)}.',
  };

  static String _shortList(List<String> values) {
    const maximumNames = 3;
    if (values.length <= maximumNames) return values.join(', ');
    return '${values.take(maximumNames).join(', ')} und ${values.length - maximumNames} weitere';
  }
}

class _ActiveIngredient {
  const _ActiveIngredient({
    required this.medication,
    required this.identity,
    required this.displayName,
    required this.classFlags,
  });

  final Medication medication;

  /// Null means this is a preserved raw record, not a reconciliation identity.
  final String? identity;
  final String displayName;
  final Set<String> classFlags;
}

class _PrescriberBucket {
  _PrescriberBucket({required this.prescriber});

  final String? prescriber;
  final List<Medication> medications = [];
}
