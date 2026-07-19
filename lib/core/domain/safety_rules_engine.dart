import 'medication_entry_validation.dart';
import 'models.dart';
import 'safety_rule_validation.dart';
import 'substance_catalog.dart';

class SafetyRulesEngine {
  const SafetyRulesEngine({
    required this.rules,
    required this.isPackCurrent,
    this.packSchemaVersion = 1,
  });

  static const incompleteFoodCategoryDataTitle =
      'Lebensmitteldaten unvollständig';
  static const compatibilityMedicationIdentityTitle =
      'Legacy-Medikamentendaten prüfen';
  static const unresolvedMedicationIdentityTitle =
      'Wirkstoff nicht sicher zugeordnet';

  final List<SafetyRule> rules;
  final bool isPackCurrent;

  /// Schema v1 predates typed ATC rule subjects, so the legacy-safe default
  /// keeps them inactive unless a v2 pack is explicitly supplied.
  final int packSchemaVersion;

  List<SafetyAssessment> assess(
    List<Medication> medications, {
    Iterable<String> foodCategories = const [],
    bool foodCategoryDataIncomplete = false,
    Iterable<String> conditionFlags = const [],
  }) {
    const entryValidator = MedicationEntryValidator();
    final compatibilityUnresolvedIngredients = medications
        .expand((medication) => medication.ingredients)
        .where(
          (ingredient) =>
              ingredient.isCompatibilityUnresolved ||
              !entryValidator.usesCurrentIngredientSyntax(ingredient),
        )
        .toList(growable: false);
    final manuallyUnresolvedIngredients = medications
        .expand((medication) => medication.ingredients)
        .where(
          (ingredient) =>
              !ingredient.isCompatibilityUnresolved &&
              entryValidator.usesCurrentIngredientSyntax(ingredient) &&
              ingredient.requiresManualIdentityReview,
        )
        .toList(growable: false);
    // A backup compatibility marker preserves the documented raw text, but it
    // must never become an implicit catalog identity just because its name now
    // happens to match a newer local vocabulary.
    final subjects = medications
        .expand(
          (medication) => medication.ingredients.map(
            (ingredient) => _IngredientSubject(medication, ingredient),
          ),
        )
        .where(
          (subject) =>
              !subject.ingredient.isCompatibilityUnresolved &&
              entryValidator.usesCurrentIngredientSyntax(subject.ingredient) &&
              !subject.ingredient.requiresManualIdentityReview,
        )
        .toList(growable: false);
    final normalizedIngredients = subjects
        .map((subject) => subject.normalizedName)
        .where((ingredient) => ingredient.isNotEmpty)
        .toList(growable: false);
    final ingredientCounts = <String, int>{};
    for (final ingredient in normalizedIngredients) {
      ingredientCounts.update(
        ingredient,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final ingredients = ingredientCounts.keys.toSet();
    final normalizedFoodCategories = foodCategories
        .map(SubstanceCatalog.normalizeLoose)
        .where((value) => value.isNotEmpty)
        .toSet();
    final normalizedConditionFlags = conditionFlags
        .map(SubstanceCatalog.normalizeLoose)
        .where((value) => value.isNotEmpty)
        .toSet();
    final unresolvedIngredientNames = <String, String>{};
    void addUnresolvedIngredientName(MedicationIngredient ingredient) {
      final label = ingredient.name.trim();
      final normalized = SubstanceCatalog.normalizeLoose(label);
      // Valid free text can use scripts that the intentionally conservative
      // Latin-oriented catalog normalizer cannot index. Keep a raw-keyed
      // entry so the engine still fails closed instead of dropping it.
      final key = normalized.isEmpty ? 'raw:$label' : normalized;
      unresolvedIngredientNames.putIfAbsent(key, () => label);
    }

    for (final ingredient in manuallyUnresolvedIngredients) {
      addUnresolvedIngredientName(ingredient);
    }
    for (final subject in subjects) {
      if (!subject.hasCuratedIdentity) {
        addUnresolvedIngredientName(subject.ingredient);
      }
    }
    final unresolvedIngredientLabels = unresolvedIngredientNames.entries.toList(
      growable: false,
    )..sort((left, right) => left.key.compareTo(right.key));
    final assessments = <SafetyAssessment>[
      if (compatibilityUnresolvedIngredients.isNotEmpty)
        const SafetyAssessment(
          severity: SafetySeverity.insufficient,
          title: compatibilityMedicationIdentityTitle,
          problem:
              'Ein aus einem älteren Backup wiederhergestellter Wirkstoff verwendet eine Dosis- oder Einheitsschreibweise, die nicht automatisch einer Sicherheitsidentität zugeordnet wird.',
          action:
              'Produkt, Wirkstoff, Einheit und Dosis vor einer Änderung oder gemeinsamen Einnahme ärztlich oder pharmazeutisch prüfen.',
          evidenceQuality: 'Legacy-Backup-Kompatibilitätsdaten',
          source: 'Lokale Backup-Wiederherstellung',
          reviewedAt: null,
          ruleId: null,
        ),
      if (unresolvedIngredientLabels.isNotEmpty)
        _unresolvedMedicationIdentityAssessment(unresolvedIngredientLabels),
      for (final entry in ingredientCounts.entries)
        if (entry.value > 1)
          SafetyAssessment(
            severity: SafetySeverity.insufficient,
            title: 'Wirkstoff mehrfach erfasst: ${entry.key}',
            problem:
                'Derselbe normalisierte Wirkstoff ist in mehreren Einträgen enthalten. Daraus wird keine Aussage zur sicheren Gesamtdosis abgeleitet.',
            action:
                'Produkte, Einheiten und Gesamtdosis vor der gemeinsamen Einnahme pharmazeutisch prüfen.',
            evidenceQuality: 'Lokaler exakter Namensabgleich',
            source: 'Lokal erfasste Wirkstofflisten',
            reviewedAt: null,
            ruleId: null,
          ),
    ];
    if (foodCategoryDataIncomplete && ingredients.isNotEmpty) {
      assessments.add(
        SafetyAssessment(
          severity: SafetySeverity.insufficient,
          title: incompleteFoodCategoryDataTitle,
          problem:
              'Mindestens ein Mahlzeiteneintrag enthält keine prüfbaren Lebensmittelkategorien. Das kann an einem unlesbaren historischen Lebensmittelschnappschuss oder an einer nur als Nährwertsumme erfassten Mahlzeit liegen. Daraus wird keine Aussage zur Verträglichkeit mit Medikamenten abgeleitet.',
          action:
              'Die aktuelle Packungsangabe und die gemeinsame Einnahme ärztlich oder pharmazeutisch prüfen.',
          evidenceQuality: 'Lebensmittelkategorien unvollständig',
          source: 'Lokale Mahlzeitenhistorie',
          reviewedAt: null,
          ruleId: null,
        ),
      );
    }
    for (final classFlag in _duplicateRelevantClasses) {
      final matches = subjects
          .where((subject) => subject.classFlags.contains(classFlag))
          .length;
      if (matches < 2) continue;
      assessments.add(
        SafetyAssessment(
          severity: SafetySeverity.insufficient,
          title: 'Mehrere Wirkstoffe der Klasse $classFlag erfasst',
          problem:
              'Die lokale Struktur erkennt mehrere Einträge derselben Wirkstoffklasse, kann daraus aber keine sichere Therapie- oder Dosisbewertung ableiten.',
          action:
              'Die vollständige Wirkstoffliste vor der gemeinsamen Einnahme pharmazeutisch prüfen lassen.',
          evidenceQuality: 'Lokaler Klassenabgleich',
          source: 'Bundierter CarePilot-Wirkstoffkatalog',
          reviewedAt: null,
          ruleId: null,
        ),
      );
    }
    if (!isPackCurrent || rules.isEmpty) {
      final hasMedicationContext = ingredients.isNotEmpty;
      final hasCombinationContext =
          ingredients.length >= 2 ||
          normalizedFoodCategories.isNotEmpty ||
          normalizedConditionFlags.isNotEmpty;
      if (hasMedicationContext && hasCombinationContext) {
        final contextSubjects = <String>{
          ...ingredients,
          ...normalizedFoodCategories.map((category) => 'food:$category'),
          ...normalizedConditionFlags.map(
            (condition) => 'condition:$condition',
          ),
        };
        assessments.add(
          SafetyAssessment(
            severity: SafetySeverity.insufficient,
            title: 'Kombination prüfen: ${contextSubjects.take(3).join(' + ')}',
            problem:
                'Für diese Kombination ist kein aktuelles, fachlich geprüftes Offline-Regelwerk verfügbar.',
            action:
                'Vor der gemeinsamen Einnahme ärztlich oder pharmazeutisch prüfen.',
            evidenceQuality: 'Nicht verfügbar',
            source: 'Keine lizenzierte klinische Datenquelle installiert',
            reviewedAt: null,
            ruleId: null,
          ),
        );
      }
      return assessments;
    }

    for (final rule in rules) {
      if (!SafetyRuleValidation.isSemanticallyValid(
        rule,
        schemaVersion: packSchemaVersion,
      )) {
        continue;
      }
      final aMatches = _subjectMatchCount(
        rule.ingredientA,
        subjects,
        normalizedFoodCategories,
        normalizedConditionFlags,
      );
      final bMatches = _subjectMatchCount(
        rule.ingredientB,
        subjects,
        normalizedFoodCategories,
        normalizedConditionFlags,
      );
      if (aMatches == 0 || bMatches == 0) continue;
      final matchCount =
          SubstanceCatalog.normalizeSafetySubject(rule.ingredientA) ==
              SubstanceCatalog.normalizeSafetySubject(rule.ingredientB)
          ? aMatches
          : aMatches + bMatches;
      if (rule.minimumMatchCount != null &&
          matchCount < rule.minimumMatchCount!) {
        continue;
      }
      final aSubjects = subjects
          .where((subject) => subject.matches(rule.ingredientA))
          .toList(growable: false);
      final bSubjects = subjects
          .where((subject) => subject.matches(rule.ingredientB))
          .toList(growable: false);

      if (rule.severity == SafetySeverity.spacing) {
        if (aSubjects.isEmpty || bSubjects.isEmpty) continue;
        final minimumHours = rule.minimumSpacingHours;
        if (minimumHours == null) {
          assessments.add(
            SafetyAssessment(
              severity: SafetySeverity.insufficient,
              title: '${rule.ingredientA} + ${rule.ingredientB}',
              problem:
                  'Die installierte Abstandsregel enthält keinen prüfbaren Mindestabstand.',
              action:
                  'Zeitabstand vor der gemeinsamen Einnahme pharmazeutisch prüfen.',
              evidenceQuality: rule.evidenceQuality,
              source: rule.source,
              reviewedAt: rule.reviewedAt,
              ruleId: rule.id,
            ),
          );
          continue;
        }
        final conflict = _closestScheduleConflict(
          aSubjects,
          bSubjects,
          minimumHours,
        );
        if (conflict == null) continue;
        assessments.add(
          SafetyAssessment(
            severity: rule.severity,
            title:
                '${rule.ingredientA} + ${rule.ingredientB} · mindestens ${_hoursLabel(minimumHours)} Abstand',
            problem:
                '${rule.problem} Die hinterlegten Zeiten liegen ${_hoursLabel(conflict)} auseinander.',
            action:
                '${rule.action} Keine Dosis oder Einnahmezeit selbst ändern; die gemeinsame Planung fachlich prüfen lassen.',
            evidenceQuality: rule.evidenceQuality,
            source: rule.source,
            reviewedAt: rule.reviewedAt,
            ruleId: rule.id,
          ),
        );
        continue;
      }

      assessments.add(
        SafetyAssessment(
          severity: rule.severity,
          title: '${rule.ingredientA} + ${rule.ingredientB}',
          problem: rule.problem,
          action: rule.action,
          evidenceQuality: rule.evidenceQuality,
          source: rule.source,
          reviewedAt: rule.reviewedAt,
          ruleId: rule.id,
        ),
      );
    }
    assessments.sort(
      (a, b) => _weight(b.severity).compareTo(_weight(a.severity)),
    );
    return assessments;
  }

  static SafetyAssessment _unresolvedMedicationIdentityAssessment(
    List<MapEntry<String, String>> unresolvedIngredientLabels,
  ) {
    const maximumNamesInTitle = 3;
    final visibleNames = unresolvedIngredientLabels
        .take(maximumNamesInTitle)
        .map((entry) => entry.value)
        .join(', ');
    final remaining = unresolvedIngredientLabels.length - maximumNamesInTitle;
    final titleSuffix = remaining > 0
        ? '$visibleNames (+$remaining)'
        : visibleNames;
    return SafetyAssessment(
      severity: SafetySeverity.insufficient,
      title: '$unresolvedMedicationIdentityTitle: $titleSuffix',
      problem:
          'Mindestens ein erfasster Wirkstoff ist keinem geprüften lokalen Wirkstoffkatalog zugeordnet. Für diese Einträge können keine zuverlässigen Interaktions-, Klassen- oder Kombinationsprüfungen abgeleitet werden.',
      action:
          'Produkt, Wirkstoff, Einheit und Dosis mit Packungsbeilage sowie ärztlich oder pharmazeutisch prüfen. Keine Einnahme oder Dosis allein auf Grundlage dieser App ändern.',
      evidenceQuality: 'Unaufgelöste lokale Wirkstoffidentität',
      source: 'Lokal erfasste Wirkstoffliste',
      reviewedAt: null,
      ruleId: null,
    );
  }

  static int _weight(SafetySeverity severity) => switch (severity) {
    SafetySeverity.critical => 5,
    SafetySeverity.major => 4,
    SafetySeverity.spacing => 3,
    SafetySeverity.monitor => 2,
    SafetySeverity.insufficient => 1,
  };

  static bool isIncompleteFoodCategoryDataAssessment(
    SafetyAssessment assessment,
  ) =>
      assessment.ruleId == null &&
      assessment.title == incompleteFoodCategoryDataTitle;

  static String _normalize(String value) =>
      SubstanceCatalog.normalizeSafetySubject(value);

  static int _subjectMatchCount(
    String ruleSubject,
    List<_IngredientSubject> subjects,
    Set<String> foodCategories,
    Set<String> conditionFlags,
  ) {
    if (SubstanceCatalog.normalizeAtcSubject(ruleSubject) != null) {
      return subjects.where((subject) => subject.matches(ruleSubject)).length;
    }
    final normalized = SubstanceCatalog.normalizeLoose(ruleSubject);
    if (normalized.startsWith('food ')) {
      return foodCategories.contains(normalized.substring('food '.length))
          ? 1
          : 0;
    }
    if (normalized.startsWith('condition ')) {
      return conditionFlags.contains(normalized.substring('condition '.length))
          ? 1
          : 0;
    }
    return subjects.where((subject) => subject.matches(ruleSubject)).length;
  }

  static double? _closestScheduleConflict(
    List<_IngredientSubject> aSubjects,
    List<_IngredientSubject> bSubjects,
    double minimumHours,
  ) {
    double? closest;
    for (final a in aSubjects) {
      for (final b in bSubjects) {
        if (a.medication.id == b.medication.id) continue;
        for (final aSlot in a.medication.dailyScheduleSlots) {
          for (final bSlot in b.medication.dailyScheduleSlots) {
            final difference = _circularHourDifference(aSlot, bSlot);
            if (difference >= minimumHours) continue;
            if (closest == null || difference < closest) closest = difference;
          }
        }
      }
    }
    return closest;
  }

  static double _circularHourDifference(
    MedicationScheduleSlot a,
    MedicationScheduleSlot b,
  ) {
    final aMinutes = a.minutesSinceMidnight;
    final bMinutes = b.minutesSinceMidnight;
    final direct = (aMinutes - bMinutes).abs();
    return (direct > 720 ? 1440 - direct : direct) / 60;
  }

  static String _hoursLabel(double value) {
    if (value != value.roundToDouble()) {
      return '${value.toStringAsFixed(1)} Stunden';
    }
    final hours = value.round();
    return hours == 1 ? '1 Stunde' : '$hours Stunden';
  }
}

const _duplicateRelevantClasses = <String>{'ssri', 'nsaid', 'anticoagulant'};

class _IngredientSubject {
  const _IngredientSubject(this.medication, this.ingredient);

  final Medication medication;
  final MedicationIngredient ingredient;

  SubstanceDefinition? get _curatedDefinition =>
      SubstanceCatalog.resolve(ingredient.canonicalName ?? ingredient.name);

  bool get hasCuratedIdentity => _curatedDefinition != null;

  String get normalizedName =>
      SafetyRulesEngine._normalize(ingredient.canonicalName ?? ingredient.name);

  Set<String> get classFlags => {
    ...ingredient.classFlags.map(SubstanceCatalog.normalizeLoose),
    ...?_curatedDefinition?.classFlags.map(SubstanceCatalog.normalizeLoose),
  };

  bool matches(String ruleSubject) {
    if (SubstanceCatalog.normalizeAtcSubject(ruleSubject) != null) {
      // The persisted ATC column is descriptive data. Only the currently
      // bundled catalog may supply the identity used for a safety match.
      return SubstanceCatalog.atcCodeMatchesSubject(
        _curatedDefinition?.atcCode,
        ruleSubject,
      );
    }
    final normalized = SubstanceCatalog.normalizeLoose(ruleSubject);
    if (normalized.startsWith('class ')) {
      return classFlags.contains(normalized.substring('class '.length));
    }
    return normalizedName == SafetyRulesEngine._normalize(ruleSubject);
  }
}
