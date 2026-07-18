import 'models.dart';
import 'substance_catalog.dart';

class SafetyRulesEngine {
  const SafetyRulesEngine({required this.rules, required this.isPackCurrent});

  static const incompleteFoodCategoryDataTitle =
      'Lebensmitteldaten unvollständig';

  final List<SafetyRule> rules;
  final bool isPackCurrent;

  List<SafetyAssessment> assess(
    List<Medication> medications, {
    Iterable<String> foodCategories = const [],
    bool foodCategoryDataIncomplete = false,
    Iterable<String> conditionFlags = const [],
  }) {
    final subjects = medications
        .expand(
          (medication) => medication.ingredients.map(
            (ingredient) => _IngredientSubject(medication, ingredient),
          ),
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
    final assessments = <SafetyAssessment>[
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
              'Mindestens ein historischer Mahlzeiteneintrag konnte nicht mit seinem unveränderlichen Lebensmittelschnappschuss geprüft werden. Daraus wird keine Aussage zur Verträglichkeit mit Medikamenten abgeleitet.',
          action:
              'Die aktuelle Packungsangabe und die gemeinsame Einnahme ärztlich oder pharmazeutisch prüfen.',
          evidenceQuality: 'Historischer Lebensmittelschnappschuss unlesbar',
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

  String get normalizedName =>
      SafetyRulesEngine._normalize(ingredient.canonicalName ?? ingredient.name);

  Set<String> get classFlags => {
    ...ingredient.classFlags.map(SubstanceCatalog.normalizeLoose),
    ...?SubstanceCatalog.resolve(
      ingredient.canonicalName ?? ingredient.name,
    )?.classFlags.map(SubstanceCatalog.normalizeLoose),
  };

  bool matches(String ruleSubject) {
    final normalized = SubstanceCatalog.normalizeLoose(ruleSubject);
    if (normalized.startsWith('class ')) {
      return classFlags.contains(normalized.substring('class '.length));
    }
    return normalizedName == SafetyRulesEngine._normalize(ruleSubject);
  }
}
