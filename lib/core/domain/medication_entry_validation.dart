import '../catalog/catalog_text.dart';
import 'models.dart';
import 'substance_catalog.dart';

/// Validates a medication or supplement before it is persisted.
///
/// This boundary intentionally performs no clinical assessment. It only
/// validates storage-safe entry data and replaces caller-provided catalog
/// metadata with a fresh exact lookup of each raw ingredient name. Unknown
/// ingredients therefore stay explicitly unresolved.
class MedicationEntryValidator {
  const MedicationEntryValidator();

  static const maximumIdLength = 160;
  static const maximumNameLength = 160;
  static const maximumIngredientNameLength = 120;
  static const maximumUnitLength = 24;
  static const maximumIngredients = 20;
  static const maximumAmount = 1000000.0;
  static const maximumDosageFormLength = 80;
  static const maximumPrescriberLength = 160;
  static const maximumReasonLength = 300;
  static const maximumCanonicalIdLength = 120;
  static const maximumCanonicalNameLength = 160;
  static const maximumAtcCodeLength = 32;
  static const maximumClassFlags = 20;
  static const maximumClassFlagLength = 80;
  static const maximumScheduleSlots = 24;
  static const maximumScheduleSlotIdLength = 80;
  static const _maximumLegacyBackupAmount = 1000000000.0;

  /// Normalizes a medication restored from an older CarePilot backup.
  ///
  /// Backups never get to assert a catalog identity: supplied canonical fields
  /// are discarded and current entries are resolved again from an exact local
  /// name match. Older releases allowed any safe unit and doses up to one
  /// billion. Only ingredients using that retired dose syntax are retained as
  /// explicitly unresolved, so an import cannot silently turn legacy free
  /// text into a clinical identity or suppress a valid current identity from
  /// the same plan.
  Medication normalizeBackupMedication(Medication medication) {
    if (medication.ingredients.isEmpty ||
        medication.ingredients.length > maximumIngredients) {
      throw ArgumentError.value(
        medication.ingredients,
        'ingredients',
        'invalid legacy backup ingredient count',
      );
    }
    final withoutCatalogMetadata = _withIngredients(medication, [
      for (final ingredient in medication.ingredients)
        MedicationIngredient(
          name: ingredient.name,
          amount: ingredient.amount,
          unit: ingredient.unit,
          // Imported review state can only suppress automatic matching. Keep
          // it fail-closed so an approximate result from another device never
          // becomes a trusted local identity during restore.
          requiresManualIdentityReview: ingredient.requiresManualIdentityReview,
        ),
    ]);
    final currentResult = validate(withoutCatalogMetadata);
    if (currentResult case ValidMedicationEntry(:final normalizedMedication)) {
      return normalizedMedication;
    }

    final legacyIngredients = <MedicationIngredient>[];
    for (final ingredient in withoutCatalogMetadata.ingredients) {
      final name = ingredient.name.trim();
      final unit = ingredient.unit.trim();
      if (!_isSafeBoundedText(name, maximumIngredientNameLength) ||
          name.isEmpty ||
          !_isSafeBoundedText(unit, maximumUnitLength) ||
          unit.isEmpty ||
          !ingredient.amount.isFinite ||
          ingredient.amount <= 0 ||
          ingredient.amount > _maximumLegacyBackupAmount) {
        throw ArgumentError.value(
          ingredient,
          'ingredient',
          'invalid legacy backup ingredient',
        );
      }
      legacyIngredients.add(
        MedicationIngredient(
          name: name,
          amount: ingredient.amount,
          unit: unit,
          // This marker is created only by the backup compatibility path.
          // [validate] rebuilds normal entries without it, so a caller cannot
          // opt out of safety matching for a newly saved plan.
          isCompatibilityUnresolved: true,
          requiresManualIdentityReview: ingredient.requiresManualIdentityReview,
        ),
      );
    }

    // Reuse the normal validator for all plan-level fields while replacing the
    // retired dose syntax with inert valid values. This rejects corrupt plans
    // before deciding which individual ingredients need compatibility handling.
    final structuralResult = validate(
      _withIngredients(withoutCatalogMetadata, [
        for (final ingredient in legacyIngredients)
          MedicationIngredient(name: ingredient.name, amount: 1, unit: 'dose'),
      ]),
    );
    if (structuralResult case InvalidMedicationEntry(:final issues)) {
      throw ArgumentError.value(
        issues,
        'medication',
        'invalid legacy backup medication',
      );
    }
    final normalizedMedication =
        (structuralResult as ValidMedicationEntry).normalizedMedication;
    final normalizedIngredients = <MedicationIngredient>[];
    for (
      var index = 0;
      index < withoutCatalogMetadata.ingredients.length;
      index++
    ) {
      // With the shared plan structure already validated, a one-ingredient
      // validation now distinguishes a current valid dose from the historic
      // unit/amount syntax. Keep current ingredients fully resolved; mark only
      // the retired syntax unresolved.
      final ingredientResult = validate(
        _withIngredients(withoutCatalogMetadata, [
          withoutCatalogMetadata.ingredients[index],
        ]),
      );
      if (ingredientResult case ValidMedicationEntry(
        normalizedMedication: final strictMedication,
      )) {
        normalizedIngredients.add(strictMedication.ingredients.single);
      } else {
        normalizedIngredients.add(legacyIngredients[index]);
      }
    }
    return _withIngredients(normalizedMedication, normalizedIngredients);
  }

  /// Marks safely readable pre-marker ingredient syntax that a current entry
  /// can no longer save. An on-device backfill retains the historic raw
  /// record, but it must not let a custom unit or an out-of-range dose gain a
  /// curated safety identity merely because its name matches the catalog.
  ///
  /// Returns `null` when no stored ingredient needs a compatibility marker.
  Medication? markExistingLegacyMedication(Medication medication) {
    var changed = false;
    final ingredients = <MedicationIngredient>[];
    for (final ingredient in medication.ingredients) {
      if (ingredient.isCompatibilityUnresolved ||
          usesCurrentIngredientSyntax(ingredient)) {
        ingredients.add(ingredient);
        continue;
      }
      final legacy = _safeLegacyCompatibilityIngredient(ingredient);
      if (legacy == null) {
        // Leave corrupt or unsupported historic data untouched. It was not a
        // documented legacy syntax, and this migration must never discard it.
        ingredients.add(ingredient);
        continue;
      }
      ingredients.add(legacy);
      changed = true;
    }
    return changed ? _withIngredients(medication, ingredients) : null;
  }

  /// Validates only the daily time representation used for local intake
  /// documentation and reminders.
  ///
  /// This intentionally accepts an imported legacy medication whose ingredient
  /// dose syntax is no longer accepted for new plans. A person must still be
  /// able to document that existing plan; only its times are relevant here.
  List<MedicationScheduleSlot> normalizeScheduleSlots(Medication medication) {
    final issues = <MedicationEntryValidationIssue>[];
    final slots = _normalizedScheduleSlots(medication, issues);
    if (issues.isNotEmpty || slots == null) {
      throw ArgumentError.value(
        issues,
        'schedule',
        'invalid medication schedule',
      );
    }
    return slots;
  }

  MedicationEntryValidationResult validate(Medication medication) {
    final issues = <MedicationEntryValidationIssue>[];
    final id = _requiredText(
      medication.id,
      maximumLength: maximumIdLength,
      field: 'id',
      code: MedicationEntryValidationCode.invalidId,
      issues: issues,
    );
    final name = _requiredText(
      medication.name,
      maximumLength: maximumNameLength,
      field: 'name',
      code: MedicationEntryValidationCode.invalidName,
      issues: issues,
    );
    final dosageForm = _optionalText(
      medication.dosageForm,
      maximumLength: maximumDosageFormLength,
      field: 'dosageForm',
      code: MedicationEntryValidationCode.invalidDosageForm,
      issues: issues,
    );
    final prescriber = _optionalText(
      medication.prescriber,
      maximumLength: maximumPrescriberLength,
      field: 'prescriber',
      code: MedicationEntryValidationCode.invalidPrescriber,
      issues: issues,
    );
    final reason = _optionalText(
      medication.reason,
      maximumLength: maximumReasonLength,
      field: 'reason',
      code: MedicationEntryValidationCode.invalidReason,
      issues: issues,
    );

    final createdAt = medication.createdAt.toUtc();
    if (!_isSaneTimestamp(medication.createdAt) ||
        !_isSaneTimestamp(createdAt)) {
      issues.add(
        const MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidCreatedAt,
          field: 'createdAt',
        ),
      );
    }
    final scheduleSlots = _normalizedScheduleSlots(medication, issues);

    final startDate = _normalizedDate(
      medication.startDate,
      field: 'startDate',
      code: MedicationEntryValidationCode.invalidStartDate,
      issues: issues,
    );
    final endDate = _normalizedDate(
      medication.endDate,
      field: 'endDate',
      code: MedicationEntryValidationCode.invalidEndDate,
      issues: issues,
    );
    final archivedAt = _normalizedArchiveTimestamp(
      medication.archivedAt,
      issues: issues,
    );
    if (archivedAt != null &&
        (archivedAt.isBefore(createdAt) ||
            archivedAt.isAfter(DateTime.now().toUtc()))) {
      issues.add(
        const MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidArchivedAt,
          field: 'archivedAt',
        ),
      );
    }
    if (startDate != null && endDate != null && endDate.isBefore(startDate)) {
      issues.add(
        const MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.incoherentDateRange,
          field: 'dateRange',
        ),
      );
    }
    final supply = _normalizedSupply(
      medication.supply,
      createdAt: createdAt,
      archivedAt: archivedAt,
      issues: issues,
    );

    final ingredients = <MedicationIngredient>[];
    final resolutions = <MedicationIngredientResolution>[];
    if (medication.ingredients.isEmpty ||
        medication.ingredients.length > maximumIngredients) {
      issues.add(
        const MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidIngredientCount,
          field: 'ingredients',
        ),
      );
    } else {
      for (var index = 0; index < medication.ingredients.length; index++) {
        final ingredient = medication.ingredients[index];
        final normalized = _normalizeIngredient(
          ingredient,
          index: index,
          issues: issues,
        );
        if (normalized == null) continue;
        ingredients.add(normalized.ingredient);
        resolutions.add(normalized.resolution);
      }
    }

    if (issues.isNotEmpty) {
      return InvalidMedicationEntry(
        List<MedicationEntryValidationIssue>.unmodifiable(issues),
      );
    }

    final firstScheduleSlot = scheduleSlots!.first;

    return ValidMedicationEntry(
      normalizedMedication: Medication(
        id: id!,
        name: name!,
        ingredients: List<MedicationIngredient>.unmodifiable(ingredients),
        // The scalar columns remain a compatibility representation of the
        // first daily slot for older installs and historical intake records.
        scheduleHour: firstScheduleSlot.hour,
        scheduleMinute: firstScheduleSlot.minute,
        isSupplement: medication.isSupplement,
        createdAt: createdAt,
        dosageForm: dosageForm,
        prescriber: prescriber,
        reason: reason,
        startDate: startDate,
        endDate: endDate,
        archivedAt: archivedAt,
        supply: supply,
        foodRequirement: medication.foodRequirement,
        scheduleSlots: medication.scheduleSlots == null
            ? null
            : List<MedicationScheduleSlot>.unmodifiable(scheduleSlots),
      ),
      resolutionReport: MedicationEntryResolutionReport(
        List<MedicationIngredientResolution>.unmodifiable(resolutions),
      ),
    );
  }

  Medication _withIngredients(
    Medication medication,
    List<MedicationIngredient> ingredients,
  ) => Medication(
    id: medication.id,
    name: medication.name,
    ingredients: List<MedicationIngredient>.unmodifiable(ingredients),
    scheduleHour: medication.scheduleHour,
    scheduleMinute: medication.scheduleMinute,
    isSupplement: medication.isSupplement,
    createdAt: medication.createdAt,
    dosageForm: medication.dosageForm,
    prescriber: medication.prescriber,
    reason: medication.reason,
    startDate: medication.startDate,
    endDate: medication.endDate,
    archivedAt: medication.archivedAt,
    supply: medication.supply,
    foodRequirement: medication.foodRequirement,
    scheduleSlots: medication.scheduleSlots,
  );

  List<MedicationScheduleSlot>? _normalizedScheduleSlots(
    Medication medication,
    List<MedicationEntryValidationIssue> issues,
  ) {
    final suppliedSlots = medication.scheduleSlots;
    if (suppliedSlots == null) {
      if (medication.scheduleHour < 0 ||
          medication.scheduleHour > 23 ||
          medication.scheduleMinute < 0 ||
          medication.scheduleMinute > 59) {
        issues.add(
          const MedicationEntryValidationIssue(
            code: MedicationEntryValidationCode.invalidSchedule,
            field: 'schedule',
          ),
        );
        return null;
      }
      return [
        MedicationScheduleSlot(
          id: MedicationScheduleSlot.legacyId,
          hour: medication.scheduleHour,
          minute: medication.scheduleMinute,
        ),
      ];
    }
    if (suppliedSlots.isEmpty || suppliedSlots.length > maximumScheduleSlots) {
      issues.add(
        const MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidSchedule,
          field: 'scheduleSlots',
        ),
      );
      return null;
    }

    final ids = <String>{};
    final minutes = <int>{};
    final normalized = <MedicationScheduleSlot>[];
    var valid = true;
    for (var index = 0; index < suppliedSlots.length; index++) {
      final slot = suppliedSlots[index];
      final id = _normalizedScheduleSlotId(slot.id, index, issues);
      final hour = slot.hour;
      final minute = slot.minute;
      if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
        issues.add(
          MedicationEntryValidationIssue(
            code: MedicationEntryValidationCode.invalidSchedule,
            field: 'scheduleSlots[$index]',
          ),
        );
        valid = false;
      }
      if (id == null) {
        valid = false;
        continue;
      }
      if (!ids.add(id)) {
        issues.add(
          MedicationEntryValidationIssue(
            code: MedicationEntryValidationCode.invalidSchedule,
            field: 'scheduleSlots[$index].id',
          ),
        );
        valid = false;
      }
      final minutesSinceMidnight = hour * 60 + minute;
      if (!minutes.add(minutesSinceMidnight)) {
        issues.add(
          MedicationEntryValidationIssue(
            code: MedicationEntryValidationCode.invalidSchedule,
            field: 'scheduleSlots[$index].time',
          ),
        );
        valid = false;
      }
      if (hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59) {
        normalized.add(
          MedicationScheduleSlot(id: id, hour: hour, minute: minute),
        );
      }
    }
    if (!valid) return null;
    normalized.sort(
      (first, second) =>
          first.minutesSinceMidnight.compareTo(second.minutesSinceMidnight),
    );
    return List<MedicationScheduleSlot>.unmodifiable(normalized);
  }

  String? _normalizedScheduleSlotId(
    String value,
    int index,
    List<MedicationEntryValidationIssue> issues,
  ) {
    try {
      return CatalogText.requireIdentifier(
        value,
        field: 'scheduleSlots[$index].id',
        maximum: maximumScheduleSlotIdLength,
      );
    } on ArgumentError {
      issues.add(
        MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidSchedule,
          field: 'scheduleSlots[$index].id',
        ),
      );
      return null;
    }
  }

  _NormalizedIngredient? _normalizeIngredient(
    MedicationIngredient ingredient, {
    required int index,
    required List<MedicationEntryValidationIssue> issues,
  }) {
    final name = _requiredText(
      ingredient.name,
      maximumLength: maximumIngredientNameLength,
      field: 'ingredients[$index].name',
      code: MedicationEntryValidationCode.invalidIngredientName,
      issues: issues,
      ingredientIndex: index,
    );
    final unit = _normalizedUnit(ingredient.unit, index: index, issues: issues);
    if (!ingredient.amount.isFinite ||
        ingredient.amount <= 0 ||
        ingredient.amount > maximumAmount) {
      issues.add(
        MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidIngredientAmount,
          field: 'ingredients[$index].amount',
          ingredientIndex: index,
        ),
      );
    }
    _validateSuppliedCanonicalData(ingredient, index: index, issues: issues);
    if (name == null ||
        unit == null ||
        !ingredient.amount.isFinite ||
        ingredient.amount <= 0 ||
        ingredient.amount > maximumAmount) {
      return null;
    }

    // Resolve from the user-entered name only. Do not retain caller-supplied
    // canonical fields; they may be stale or intentionally false. A manually
    // confirmed approximate external suggestion remains unresolved until the
    // person selects a trusted local exact result in a new entry.
    final requiresManualIdentityReview =
        ingredient.requiresManualIdentityReview;
    final resolved = requiresManualIdentityReview
        ? null
        : SubstanceCatalog.resolve(ingredient.name);
    final classFlags = resolved?.classFlags.toList(growable: false) ?? const [];
    final normalizedIngredient = MedicationIngredient(
      name: name,
      amount: ingredient.amount,
      unit: unit,
      canonicalId: resolved?.id,
      canonicalName: resolved?.canonicalName,
      atcCode: resolved?.atcCode,
      classFlags: classFlags,
      requiresManualIdentityReview: requiresManualIdentityReview,
    );
    return _NormalizedIngredient(
      normalizedIngredient,
      MedicationIngredientResolution(
        ingredientName: name,
        canonicalName: resolved?.canonicalName,
      ),
    );
  }

  /// Whether an ingredient has the syntax accepted for a current entry.
  ///
  /// Storage migration and safety assessment share this check so a legacy row
  /// cannot be resolved before its compatibility marker is written.
  bool usesCurrentIngredientSyntax(MedicationIngredient ingredient) {
    final name = ingredient.name.trim();
    final unit = ingredient.unit.trim();
    return _isSafeBoundedText(name, maximumIngredientNameLength) &&
        name.isNotEmpty &&
        _isSafeBoundedText(unit, maximumUnitLength) &&
        unit.isNotEmpty &&
        ingredient.amount.isFinite &&
        ingredient.amount > 0 &&
        ingredient.amount <= maximumAmount &&
        _unitAliases.containsKey(unit.toLowerCase());
  }

  MedicationIngredient? _safeLegacyCompatibilityIngredient(
    MedicationIngredient ingredient,
  ) {
    final name = ingredient.name.trim();
    final unit = ingredient.unit.trim();
    if (!_isSafeBoundedText(name, maximumIngredientNameLength) ||
        name.isEmpty ||
        !_isSafeBoundedText(unit, maximumUnitLength) ||
        unit.isEmpty ||
        !ingredient.amount.isFinite) {
      return null;
    }
    return MedicationIngredient(
      name: name,
      amount: ingredient.amount,
      unit: unit,
      isCompatibilityUnresolved: true,
      requiresManualIdentityReview: ingredient.requiresManualIdentityReview,
    );
  }

  void _validateSuppliedCanonicalData(
    MedicationIngredient ingredient, {
    required int index,
    required List<MedicationEntryValidationIssue> issues,
  }) {
    final fields = <({String field, String? value, int maximumLength})>[
      (
        field: 'canonicalId',
        value: ingredient.canonicalId,
        maximumLength: maximumCanonicalIdLength,
      ),
      (
        field: 'canonicalName',
        value: ingredient.canonicalName,
        maximumLength: maximumCanonicalNameLength,
      ),
      (
        field: 'atcCode',
        value: ingredient.atcCode,
        maximumLength: maximumAtcCodeLength,
      ),
    ];
    for (final field in fields) {
      if (field.value == null) continue;
      if (!_isSafeBoundedText(field.value!, field.maximumLength)) {
        issues.add(
          MedicationEntryValidationIssue(
            code: MedicationEntryValidationCode.invalidSuppliedCanonicalData,
            field: 'ingredients[$index].${field.field}',
            ingredientIndex: index,
          ),
        );
      }
    }
    if (ingredient.classFlags.length > maximumClassFlags) {
      issues.add(
        MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidSuppliedCanonicalData,
          field: 'ingredients[$index].classFlags',
          ingredientIndex: index,
        ),
      );
      return;
    }
    for (final flag in ingredient.classFlags) {
      if (flag.trim().isEmpty ||
          !_isSafeBoundedText(flag, maximumClassFlagLength)) {
        issues.add(
          MedicationEntryValidationIssue(
            code: MedicationEntryValidationCode.invalidSuppliedCanonicalData,
            field: 'ingredients[$index].classFlags',
            ingredientIndex: index,
          ),
        );
        return;
      }
    }
  }

  String? _normalizedUnit(
    String value, {
    required int index,
    required List<MedicationEntryValidationIssue> issues,
  }) {
    if (!_isSafeBoundedText(value, maximumUnitLength)) {
      issues.add(
        MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidIngredientUnit,
          field: 'ingredients[$index].unit',
          ingredientIndex: index,
        ),
      );
      return null;
    }
    final normalized = _unitAliases[value.trim().toLowerCase()];
    if (normalized != null) return normalized;
    issues.add(
      MedicationEntryValidationIssue(
        code: MedicationEntryValidationCode.invalidIngredientUnit,
        field: 'ingredients[$index].unit',
        ingredientIndex: index,
      ),
    );
    return null;
  }

  String? _requiredText(
    String value, {
    required int maximumLength,
    required String field,
    required MedicationEntryValidationCode code,
    required List<MedicationEntryValidationIssue> issues,
    int? ingredientIndex,
  }) {
    if (!_isSafeBoundedText(value, maximumLength) || value.trim().isEmpty) {
      issues.add(
        MedicationEntryValidationIssue(
          code: code,
          field: field,
          ingredientIndex: ingredientIndex,
        ),
      );
      return null;
    }
    return value.trim();
  }

  String? _optionalText(
    String? value, {
    required int maximumLength,
    required String field,
    required MedicationEntryValidationCode code,
    required List<MedicationEntryValidationIssue> issues,
  }) {
    if (value == null) return null;
    if (!_isSafeBoundedText(value, maximumLength)) {
      issues.add(MedicationEntryValidationIssue(code: code, field: field));
      return null;
    }
    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }

  DateTime? _normalizedDate(
    DateTime? value, {
    required String field,
    required MedicationEntryValidationCode code,
    required List<MedicationEntryValidationIssue> issues,
  }) {
    if (value == null) return null;
    if (!_isSaneTimestamp(value)) {
      issues.add(MedicationEntryValidationIssue(code: code, field: field));
      return null;
    }
    return DateTime(value.year, value.month, value.day);
  }

  DateTime? _normalizedArchiveTimestamp(
    DateTime? value, {
    required List<MedicationEntryValidationIssue> issues,
  }) {
    if (value == null) return null;
    final normalized = value.toUtc();
    if (!_isSaneTimestamp(value) || !_isSaneTimestamp(normalized)) {
      issues.add(
        const MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidArchivedAt,
          field: 'archivedAt',
        ),
      );
      return null;
    }
    return normalized;
  }

  MedicationSupplySnapshot? _normalizedSupply(
    MedicationSupplySnapshot? value, {
    required DateTime createdAt,
    required DateTime? archivedAt,
    required List<MedicationEntryValidationIssue> issues,
  }) {
    if (value == null) return null;
    final documentedAt = value.documentedAt;
    final normalizedAt = documentedAt.toUtc();
    final packQuantity = value.packQuantity;
    final countedQuantity = value.countedQuantity;
    final unitsPerDocumentedIntake = value.unitsPerDocumentedIntake;
    final reorderAtQuantity = value.reorderAtQuantity;
    final invalid =
        !documentedAt.isUtc ||
        !_isSaneTimestamp(documentedAt) ||
        !_isSaneTimestamp(normalizedAt) ||
        normalizedAt.isAfter(DateTime.now().toUtc()) ||
        normalizedAt.isBefore(createdAt) ||
        (archivedAt != null && !normalizedAt.isBefore(archivedAt)) ||
        packQuantity <= 0 ||
        packQuantity > MedicationSupplySnapshot.maximumQuantity ||
        countedQuantity < 0 ||
        countedQuantity > packQuantity ||
        unitsPerDocumentedIntake <= 0 ||
        unitsPerDocumentedIntake > packQuantity ||
        (reorderAtQuantity != null &&
            (reorderAtQuantity < 0 || reorderAtQuantity > packQuantity));
    if (invalid) {
      issues.add(
        const MedicationEntryValidationIssue(
          code: MedicationEntryValidationCode.invalidSupply,
          field: 'supply',
        ),
      );
      return null;
    }
    return MedicationSupplySnapshot(
      packQuantity: packQuantity,
      countedQuantity: countedQuantity,
      unitsPerDocumentedIntake: unitsPerDocumentedIntake,
      documentedAt: normalizedAt,
      reorderAtQuantity: reorderAtQuantity,
    );
  }

  static bool _isSaneTimestamp(DateTime value) =>
      value.year >= 2000 && value.year <= 2100;

  static bool _isSafeBoundedText(String value, int maximumLength) =>
      value.length <= maximumLength && !_hasUnsafeText(value);

  static bool _hasUnsafeText(String value) {
    for (final codePoint in value.runes) {
      if ((codePoint >= 0x00 && codePoint <= 0x1F) ||
          (codePoint >= 0x7F && codePoint <= 0x9F) ||
          codePoint == 0x00AD ||
          codePoint == 0x034F ||
          codePoint == 0x061C ||
          codePoint == 0x180E ||
          (codePoint >= 0x200B && codePoint <= 0x200F) ||
          codePoint == 0x2028 ||
          codePoint == 0x2029 ||
          (codePoint >= 0x202A && codePoint <= 0x202E) ||
          (codePoint >= 0x2060 && codePoint <= 0x206F) ||
          codePoint == 0xFEFF) {
        return true;
      }
    }
    return false;
  }

  static const _unitAliases = <String, String>{
    'mg': 'mg',
    'g': 'g',
    'kg': 'kg',
    'µg': 'µg',
    'ug': 'µg',
    'mcg': 'µg',
    'ng': 'ng',
    'ml': 'mL',
    'l': 'L',
    'iu': 'IU',
    'ie': 'IU',
    'u': 'U',
    'mmol': 'mmol',
    'meq': 'mEq',
    '%': '%',
    'tablet': 'tablet',
    'tablets': 'tablet',
    'tablette': 'tablet',
    'tabletten': 'tablet',
    'capsule': 'capsule',
    'capsules': 'capsule',
    'kapsel': 'capsule',
    'kapseln': 'capsule',
    'drop': 'drop',
    'drops': 'drop',
    'tropfen': 'drop',
    'puff': 'puff',
    'puffs': 'puff',
    'hub': 'puff',
    'huebe': 'puff',
    'hübe': 'puff',
    'spray': 'spray',
    'sprays': 'spray',
    'patch': 'patch',
    'patches': 'patch',
    'pflaster': 'patch',
    'sachet': 'sachet',
    'sachets': 'sachet',
    'beutel': 'sachet',
    'dose': 'dose',
    'doses': 'dose',
    'portion': 'dose',
    'portionen': 'dose',
  };
}

/// Validates and normalizes medication rows before [CarePilotRepository]
/// replaces any local data during a backup import.
///
/// The class is deliberately pure so the destructive database transaction can
/// begin only after every incoming medication row has been checked.
class MedicationBackupRowNormalizer {
  const MedicationBackupRowNormalizer({
    this.maximumRows = defaultMaximumRows,
    this.entryValidator = const MedicationEntryValidator(),
  });

  static const defaultMaximumRows = 100000;

  final int maximumRows;
  final MedicationEntryValidator entryValidator;

  List<Map<String, Object?>> normalize(List<Map<String, Object?>> rows) {
    if (rows.length > maximumRows) {
      throw const FormatException('Zu viele Medikationspläne im Backup');
    }
    final ids = <String>{};
    final normalizedRows = <Map<String, Object?>>[];
    for (final row in rows) {
      try {
        final isSupplement = row['is_supplement'];
        if (isSupplement is! int || (isSupplement != 0 && isSupplement != 1)) {
          throw const FormatException('Ungültiger Medikationsplan im Backup');
        }
        final medication = entryValidator.normalizeBackupMedication(
          Medication.fromMap(row),
        );
        if (!ids.add(medication.id)) {
          throw const FormatException('Doppelter Medikationsplan im Backup');
        }
        normalizedRows.add(medication.toMap());
      } on Object {
        throw const FormatException('Ungültiger Medikationsplan im Backup');
      }
    }
    return normalizedRows;
  }
}

/// Stable, non-localized issue identifiers for a presentation layer to map to
/// its own localized error copy.
enum MedicationEntryValidationCode {
  invalidId,
  invalidName,
  invalidDosageForm,
  invalidPrescriber,
  invalidReason,
  invalidCreatedAt,
  invalidSchedule,
  invalidStartDate,
  invalidEndDate,
  invalidArchivedAt,
  invalidSupply,
  incoherentDateRange,
  invalidIngredientCount,
  invalidIngredientName,
  invalidIngredientAmount,
  invalidIngredientUnit,
  invalidSuppliedCanonicalData,
}

class MedicationEntryValidationIssue {
  const MedicationEntryValidationIssue({
    required this.code,
    required this.field,
    this.ingredientIndex,
  });

  final MedicationEntryValidationCode code;
  final String field;
  final int? ingredientIndex;
}

sealed class MedicationEntryValidationResult {
  const MedicationEntryValidationResult();

  bool get isValid;
  Medication? get normalizedMedicationOrNull;
  MedicationEntryResolutionReport? get resolutionReportOrNull;
  List<MedicationEntryValidationIssue> get issues;
}

class ValidMedicationEntry extends MedicationEntryValidationResult {
  const ValidMedicationEntry({
    required this.normalizedMedication,
    required this.resolutionReport,
  });

  final Medication normalizedMedication;
  final MedicationEntryResolutionReport resolutionReport;

  @override
  bool get isValid => true;

  @override
  Medication? get normalizedMedicationOrNull => normalizedMedication;

  @override
  MedicationEntryResolutionReport? get resolutionReportOrNull =>
      resolutionReport;

  @override
  List<MedicationEntryValidationIssue> get issues => const [];
}

class InvalidMedicationEntry extends MedicationEntryValidationResult {
  const InvalidMedicationEntry(this.issues);

  @override
  final List<MedicationEntryValidationIssue> issues;

  @override
  bool get isValid => false;

  @override
  Medication? get normalizedMedicationOrNull => null;

  @override
  MedicationEntryResolutionReport? get resolutionReportOrNull => null;
}

class MedicationEntryResolutionReport {
  const MedicationEntryResolutionReport(this.ingredients);

  final List<MedicationIngredientResolution> ingredients;

  List<String> get resolvedIngredientNames => [
    for (final ingredient in ingredients)
      if (ingredient.isResolved) ingredient.ingredientName,
  ];

  List<String> get unresolvedIngredientNames => [
    for (final ingredient in ingredients)
      if (!ingredient.isResolved) ingredient.ingredientName,
  ];

  bool get hasUnresolvedIngredients => unresolvedIngredientNames.isNotEmpty;
}

class MedicationIngredientResolution {
  const MedicationIngredientResolution({
    required this.ingredientName,
    required this.canonicalName,
  });

  final String ingredientName;
  final String? canonicalName;

  bool get isResolved => canonicalName != null;
}

class _NormalizedIngredient {
  const _NormalizedIngredient(this.ingredient, this.resolution);

  final MedicationIngredient ingredient;
  final MedicationIngredientResolution resolution;
}
