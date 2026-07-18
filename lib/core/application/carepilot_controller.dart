import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../features/nutrition/data/open_food_facts_catalog.dart';
import '../ai/ai_credential_service.dart';
import '../ai/food_extraction_service.dart';
import '../domain/models.dart';
import '../domain/fasting_plan.dart';
import '../domain/food_safety_screening.dart';
import '../domain/logging_consistency.dart';
import '../domain/meal_entry_safety_review.dart';
import '../domain/recommendation_engine.dart';
import '../domain/safety_rules_engine.dart';
import '../domain/shopping_scan.dart';
import '../native/health_data_adapter.dart';
import '../notifications/reminder_service.dart';
import '../security/backup_service.dart';
import '../security/app_lock_service.dart';
import '../security/csv_export_service.dart';
import '../security/health_report_service.dart';
import '../security/safety_pack_service.dart';
import '../storage/carepilot_database.dart';
import '../storage/carepilot_repository.dart';
import '../time/local_calendar.dart';

final databaseProvider = Provider<CarePilotDatabase>(
  (_) => CarePilotDatabase(),
);

final repositoryProvider = Provider<CarePilotRepository>(
  (ref) => CarePilotRepository(ref.watch(databaseProvider)),
);

final reminderServiceProvider = Provider<ReminderService>(
  (_) => ReminderService(),
);

final foodCatalogProvider = Provider<OpenFoodFactsCatalog>(
  (ref) => OpenFoodFactsCatalog(ref.watch(repositoryProvider)),
);

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(repositoryProvider)),
);

final appLockServiceProvider = Provider<AppLockService>(
  (_) => AppLockService(),
);

final aiCredentialServiceProvider = Provider<AiCredentialService>(
  (_) => AiCredentialService(),
);

final foodExtractionServiceProvider = Provider<FoodExtractionService>(
  (ref) => FoodExtractionService(ref.watch(aiCredentialServiceProvider)),
);

final safetyPackServiceProvider = Provider<SafetyPackService>(
  (_) => const SafetyPackService(),
);

final healthDataAdapterProvider = Provider<HealthDataAdapter>(
  (_) => NativeHealthDataAdapter(),
);

final carePilotControllerProvider =
    AsyncNotifierProvider<CarePilotController, AppSnapshot>(
      CarePilotController.new,
    );

class AppSnapshot {
  const AppSnapshot({
    required this.profile,
    required this.foods,
    required this.favoriteFoodIds,
    required this.recentFoods,
    required this.meals,
    required this.nutrition,
    required this.fortnightNutrition,
    required this.waterIntakeMl,
    required this.waterReminderEnabled,
    required this.waterReminderHour,
    required this.waterReminderMinute,
    required this.mealLoggingReminderEnabled,
    required this.mealLoggingReminderHour,
    required this.mealLoggingReminderMinute,
    required this.weighInReminderEnabled,
    required this.weighInReminderWeekday,
    required this.weighInReminderHour,
    required this.weighInReminderMinute,
    required this.fastingPlan,
    required this.loggingConsistency,
    required this.consistencyOverviewEnabled,
    required this.nutritionDayType,
    required this.recipes,
    required this.pantryItems,
    required this.medications,
    required this.medicationObservations,
    required this.labResults,
    required this.intakeStatus,
    required this.safetyAssessments,
    required this.healthSamples,
    required this.weightHistory,
    required this.bodyMeasurements,
    required this.shoppingScans,
    required this.manualWorkouts,
    required this.availableHealthSources,
    required this.preferredHealthSources,
    required this.recommendations,
    required this.weeklyReport,
    required this.openFoodFactsEnabled,
    required this.appLockEnabled,
    required this.externalAiEnabled,
    required this.externalAiEndpoint,
    required this.externalAiModel,
    required this.hasExternalAiCredential,
    required this.safetyPackVerifierConfigured,
    required this.safetyPackCurrent,
    required this.safetyRuleCount,
    required this.safetyPackVersion,
  });

  final UserProfile? profile;
  final List<Food> foods;
  final Set<String> favoriteFoodIds;
  final List<Food> recentFoods;
  final List<Meal> meals;
  final NutritionSummary nutrition;
  final NutritionSummary fortnightNutrition;
  final int waterIntakeMl;
  final bool waterReminderEnabled;
  final int waterReminderHour;
  final int waterReminderMinute;
  final bool mealLoggingReminderEnabled;
  final int mealLoggingReminderHour;
  final int mealLoggingReminderMinute;
  final bool weighInReminderEnabled;
  final int weighInReminderWeekday;
  final int weighInReminderHour;
  final int weighInReminderMinute;
  final FastingPlan? fastingPlan;
  final LoggingConsistency? loggingConsistency;
  final bool consistencyOverviewEnabled;
  final NutritionDayType nutritionDayType;
  final List<Recipe> recipes;
  final List<PantryItem> pantryItems;
  final List<Medication> medications;
  final List<MedicationObservation> medicationObservations;
  final List<LabResult> labResults;
  final Map<String, IntakeStatus> intakeStatus;
  final List<SafetyAssessment> safetyAssessments;
  final List<HealthSample> healthSamples;
  final List<HealthSample> weightHistory;
  final List<BodyMeasurement> bodyMeasurements;
  final List<ShoppingScan> shoppingScans;
  final List<ManualWorkout> manualWorkouts;
  final Map<HealthMetricType, Set<String>> availableHealthSources;
  final Map<HealthMetricType, String> preferredHealthSources;
  final List<Recommendation> recommendations;
  final WeeklyReport weeklyReport;
  final bool openFoodFactsEnabled;
  final bool appLockEnabled;
  final bool externalAiEnabled;
  final String externalAiEndpoint;
  final String externalAiModel;
  final bool hasExternalAiCredential;
  final bool safetyPackVerifierConfigured;
  final bool safetyPackCurrent;
  final int safetyRuleCount;
  final String? safetyPackVersion;
}

class _ReviewedMealEntry {
  const _ReviewedMealEntry({required this.items, required this.review});

  final List<MealItem> items;
  final MealEntrySafetyReview review;
}

/// Preserves the copied meal boundaries while replacing dialog-held food
/// objects with the product records that were just reviewed from storage.
List<MealWrite> rebuildCopiedMealWritesWithCurrentItems(
  List<MealWrite> meals,
  List<MealItem> currentItems,
) {
  var index = 0;
  final rebuilt = <MealWrite>[];
  for (final meal in meals) {
    final nextIndex = index + meal.items.length;
    if (nextIndex > currentItems.length) {
      throw StateError('Meal copy item count changed during review');
    }
    rebuilt.add((
      items: currentItems.sublist(index, nextIndex),
      eatenAt: meal.eatenAt,
      label: meal.label,
      slot: meal.slot,
    ));
    index = nextIndex;
  }
  if (index != currentItems.length) {
    throw StateError('Meal copy item count changed during review');
  }
  return rebuilt;
}

class _PendingMealCopy {
  const _PendingMealCopy(this.meals);

  final List<
    ({List<MealItem> items, DateTime eatenAt, String? label, MealSlot? slot})
  >
  meals;

  List<MealItem> get items => [for (final meal in meals) ...meal.items];

  _PendingMealCopy withCurrentItems(List<MealItem> currentItems) {
    return _PendingMealCopy(
      rebuildCopiedMealWritesWithCurrentItems(meals, currentItems),
    );
  }
}

class CarePilotController extends AsyncNotifier<AppSnapshot> {
  late CarePilotRepository _repository;

  @override
  Future<AppSnapshot> build() async {
    _repository = ref.read(repositoryProvider);
    await _repository.initialize();
    try {
      await ref.read(reminderServiceProvider).initialize();
      await _reconcileReminders();
    } on Object {
      // Reminders are optional; storage and safety features must still start.
    }
    return _load();
  }

  Future<void> refresh() async {
    state = const AsyncLoading<AppSnapshot>();
    state = await AsyncValue.guard(_load);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _repository.saveProfile(profile);
    await refresh();
  }

  Future<void> addMeal(
    List<MealItem> items, {
    String? label,
    MealSlot? slot,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    final current = await _reviewMealEntryAgainstCurrentData(items);
    MealEntryPersistenceGate.requireCurrentAcknowledgement(
      current.review,
      acknowledgement,
    );
    await _repository.addMeal(
      items: current.items,
      eatenAt: DateTime.now(),
      label: label,
      slot: slot,
    );
    await refresh();
  }

  /// Reads current persisted profile and product data for a confirmation UI.
  /// `addMeal` repeats the same check immediately before writing.
  Future<MealEntrySafetyReview> reviewMealEntry(List<MealItem> items) async =>
      (await _reviewMealEntryAgainstCurrentData(items)).review;

  Future<void> addWater(int amountMl) async {
    await _repository.addWater(amountMl: amountMl);
    await refresh();
  }

  Future<void> configureWaterReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('Invalid water reminder time');
    }
    await _repository.setSetting('water_reminder_enabled', enabled.toString());
    await _repository.setSetting('water_reminder_hour', hour.toString());
    await _repository.setSetting('water_reminder_minute', minute.toString());
    try {
      final reminders = ref.read(reminderServiceProvider);
      if (enabled) {
        await reminders.scheduleWaterReminder(hour: hour, minute: minute);
      } else {
        await reminders.cancelWaterReminder();
      }
    } on Object {
      // The local preference remains available when OS notification access is off.
    }
    await refresh();
  }

  Future<void> configureMealLoggingReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    ReminderSchedule.validateTime(hour: hour, minute: minute);
    await _repository.setSetting(
      'meal_logging_reminder_enabled',
      enabled.toString(),
    );
    await _repository.setSetting('meal_logging_reminder_hour', hour.toString());
    await _repository.setSetting(
      'meal_logging_reminder_minute',
      minute.toString(),
    );
    try {
      final reminders = ref.read(reminderServiceProvider);
      if (enabled) {
        await reminders.scheduleMealLoggingReminder(hour: hour, minute: minute);
      } else {
        await reminders.cancelMealLoggingReminder();
      }
    } on Object {
      // A local preference should stay editable if the OS API is unavailable.
    }
    await refresh();
  }

  Future<void> configureWeighInReminder({
    required bool enabled,
    required int weekday,
    required int hour,
    required int minute,
  }) async {
    ReminderSchedule.validateWeekday(weekday);
    ReminderSchedule.validateTime(hour: hour, minute: minute);
    await _repository.setSetting(
      'weigh_in_reminder_enabled',
      enabled.toString(),
    );
    await _repository.setSetting(
      'weigh_in_reminder_weekday',
      weekday.toString(),
    );
    await _repository.setSetting('weigh_in_reminder_hour', hour.toString());
    await _repository.setSetting('weigh_in_reminder_minute', minute.toString());
    try {
      final reminders = ref.read(reminderServiceProvider);
      if (enabled) {
        await reminders.scheduleWeighInReminder(
          weekday: weekday,
          hour: hour,
          minute: minute,
        );
      } else {
        await reminders.cancelWeighInReminder();
      }
    } on Object {
      // A local preference should stay editable if the OS API is unavailable.
    }
    await refresh();
  }

  Future<void> configureFastingPlan(FastingPlan? plan) async {
    if (plan != null) plan.validate();
    await _repository.setSetting(
      'fasting_enabled',
      (plan != null && plan.enabled).toString(),
    );
    if (plan == null || !plan.enabled) {
      await _repository.deleteSetting('fasting_start_minute');
      await _repository.deleteSetting('fasting_duration_hours');
    } else {
      await _repository.setSetting(
        'fasting_start_minute',
        plan.startMinuteOfDay.toString(),
      );
      await _repository.setSetting(
        'fasting_duration_hours',
        plan.durationHours.toString(),
      );
    }
    await refresh();
  }

  Future<void> setConsistencyOverviewEnabled(bool enabled) async {
    await _repository.setSetting(
      'consistency_overview_enabled',
      enabled.toString(),
    );
    await refresh();
  }

  Future<void> setNutritionDayType(NutritionDayType dayType) async {
    final today = localDayStart(DateTime.now());
    await _repository.setSetting('nutrition_day_type', dayType.name);
    await _repository.setSetting(
      'nutrition_day_type_date',
      today.toUtc().toIso8601String(),
    );
    await refresh();
  }

  Future<void> deleteMeal(Meal meal) async {
    await _repository.deleteMeal(meal.id);
    await refresh();
  }

  Future<MealEntrySafetyReview?> reviewYesterdayMealsForCopy() async {
    final copy = await _pendingYesterdayMealCopy();
    if (copy == null) return null;
    return (await _reviewMealEntryAgainstCurrentData(copy.items)).review;
  }

  Future<int> copyYesterdayMeals({
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    final copy = await _pendingYesterdayMealCopy();
    if (copy == null) return 0;
    final current = await _reviewMealEntryAgainstCurrentData(copy.items);
    MealEntryPersistenceGate.requireCurrentAcknowledgement(
      current.review,
      acknowledgement,
    );
    final currentCopy = copy.withCurrentItems(current.items);
    await _repository.addMeals(currentCopy.meals);
    await refresh();
    return currentCopy.meals.length;
  }

  Future<_PendingMealCopy?> _pendingYesterdayMealCopy() async {
    final today = localDayStart(DateTime.now());
    final yesterday = localDayOffset(today, -1);
    final sourceMeals = await _repository.listMeals(yesterday, today);
    if (sourceMeals.isEmpty) return null;
    if (sourceMeals.length > 30) {
      throw StateError('Too many meals to copy');
    }
    final todayMeals = await _repository.listMeals(
      today,
      localDayOffset(today, 1),
    );
    final existing = todayMeals.map(_mealSignature).toSet();
    final copies =
        <
          ({
            List<MealItem> items,
            DateTime eatenAt,
            String? label,
            MealSlot? slot,
          })
        >[];
    for (final meal in sourceMeals) {
      if (!existing.add(_mealSignature(meal))) continue;
      copies.add((
        items: meal.items,
        eatenAt: DateTime(
          today.year,
          today.month,
          today.day,
          meal.eatenAt.hour,
          meal.eatenAt.minute,
        ),
        label: meal.label,
        slot: meal.slot,
      ));
    }
    if (copies.fold<int>(0, (count, meal) => count + meal.items.length) > 100) {
      throw StateError('Too many meal items to copy');
    }
    return copies.isEmpty ? null : _PendingMealCopy(copies);
  }

  Future<void> saveRecipe(Recipe recipe) async {
    await _repository.saveRecipe(recipe);
    await refresh();
  }

  Future<void> deleteRecipe(Recipe recipe) async {
    await _repository.deleteRecipe(recipe.id);
    await refresh();
  }

  Future<MealEntrySafetyReview> reviewRecipeAsMeal(
    Recipe recipe, {
    double servings = 1,
  }) async => reviewMealEntry(_recipeMealItems(recipe, servings: servings));

  Future<void> addRecipeAsMeal(
    Recipe recipe, {
    double servings = 1,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    await addMeal(
      _recipeMealItems(recipe, servings: servings),
      label: recipe.name,
      acknowledgement: acknowledgement,
    );
  }

  List<MealItem> _recipeMealItems(Recipe recipe, {required double servings}) {
    if (!servings.isFinite || servings <= 0 || servings > 20) {
      throw ArgumentError.value(servings, 'servings', 'invalid servings');
    }
    if (!recipe.servings.isFinite || recipe.servings <= 0) {
      throw ArgumentError.value(recipe, 'recipe', 'invalid recipe servings');
    }
    final factor = servings / recipe.servings;
    return recipe.items
        .map((item) => MealItem(food: item.food, grams: item.grams * factor))
        .toList(growable: false);
  }

  Future<_ReviewedMealEntry> _reviewMealEntryAgainstCurrentData(
    List<MealItem> items,
  ) async {
    MealEntryPersistenceGate.validateItems(items);

    // Resolve the products from storage rather than trusting objects retained
    // by a dialog. A deleted or edited product must be reviewed again before
    // it can enter the diary.
    final currentFoods = {
      for (final food in await _repository.listFoods()) food.id: food,
    };
    final unavailableFoodIds = <String>{};
    final currentItems = <MealItem>[];
    for (final item in items) {
      final currentFood = currentFoods[item.food.id];
      if (currentFood == null) {
        unavailableFoodIds.add(item.food.id);
        currentItems.add(item);
      } else {
        currentItems.add(MealItem(food: currentFood, grams: item.grams));
      }
    }

    // Read the profile last so it is as close as possible to the eventual
    // persistence boundary. `addMeal` repeats this method after confirmation.
    final profile = await _repository.getProfile();
    final review = const MealEntrySafetyReviewService().assess(
      items: currentItems,
      profile: profile,
      unavailableFoodIds: unavailableFoodIds,
    );
    return _ReviewedMealEntry(items: currentItems, review: review);
  }

  Future<void> savePantryItem(PantryItem item) async {
    await _repository.savePantryItem(item);
    await refresh();
  }

  Future<void> deletePantryItem(PantryItem item) async {
    await _repository.deletePantryItem(item.id);
    await refresh();
  }

  Future<void> saveMedication(Medication medication) async {
    await _repository.saveMedication(medication);
    if (!_hasEnded(medication, DateTime.now())) {
      try {
        await ref.read(reminderServiceProvider).schedule(medication);
      } on Object {
        // The schedule remains useful when notification permission is unavailable.
      }
    }
    await refresh();
  }

  Future<List<SafetyAssessment>> previewMedicationSafety(
    Medication medication,
  ) async {
    final pack = await _repository.loadSafetyRules();
    final current = await _repository.listMedications();
    final profile = await _repository.getProfile();
    final dayStart = localDayStart(DateTime.now());
    final todayMeals = await _repository.listMeals(
      dayStart,
      localDayOffset(dayStart, 1),
    );
    final engine = SafetyRulesEngine(
      rules: pack.rules,
      isPackCurrent: pack.isCurrent,
    );
    final foodCategories = todayMeals
        .expand((meal) => meal.items)
        .expand((item) => item.food.safetyCategories);
    final before = engine.assess(
      current,
      foodCategories: foodCategories,
      conditionFlags: profile?.safetyFlags ?? const [],
    );
    final after = engine.assess(
      [...current, medication],
      foodCategories: foodCategories,
      conditionFlags: profile?.safetyFlags ?? const [],
    );
    final existing = {
      for (final assessment in before)
        '${assessment.ruleId}|${assessment.severity.name}|${assessment.title}',
    };
    return after
        .where(
          (assessment) => !existing.contains(
            '${assessment.ruleId}|${assessment.severity.name}|${assessment.title}',
          ),
        )
        .toList(growable: false);
  }

  Future<void> deleteMedication(Medication medication) async {
    try {
      await ref.read(reminderServiceProvider).cancel(medication.id);
    } on Object {
      // An unavailable OS reminder API must not block local deletion.
    }
    await _repository.deleteMedication(medication.id);
    await refresh();
  }

  Future<void> recordIntake(Medication medication, IntakeStatus status) async {
    await _repository.recordIntake(
      medication: medication,
      day: DateTime.now(),
      status: status,
    );
    await refresh();
  }

  Future<void> saveMedicationObservation(
    MedicationObservation observation,
  ) async {
    await _repository.saveMedicationObservation(observation);
    await refresh();
  }

  Future<void> saveLabResult(LabResult result) async {
    await _repository.saveLabResult(result);
    await refresh();
  }

  Future<void> deleteLabResult(LabResult result) async {
    await _repository.deleteLabResult(result.id);
    await refresh();
  }

  Future<void> saveManualWorkout(ManualWorkout workout) async {
    await _repository.saveManualWorkout(workout);
    await refresh();
  }

  Future<void> saveManualWeight(double kilograms) async {
    await _repository.saveManualWeight(kilograms);
    await refresh();
  }

  Future<void> saveBodyMeasurement(
    BodyMeasurementType type,
    double centimeters,
  ) async {
    await _repository.saveBodyMeasurement(
      BodyMeasurement(
        id: const Uuid().v7(),
        type: type,
        centimeters: centimeters,
        recordedAt: DateTime.now(),
      ),
    );
    await refresh();
  }

  Future<void> deleteBodyMeasurement(BodyMeasurement measurement) async {
    await _repository.deleteBodyMeasurement(measurement.id);
    await refresh();
  }

  /// Saves the verdict currently shown to the person as a local history entry.
  /// It intentionally does not add a food or diary entry and never re-screens
  /// the product into a different verdict.
  Future<void> saveShoppingScan({
    required ShoppingVerdict verdict,
    required ShoppingScanBasis basis,
    String? barcode,
    Food? product,
    Iterable<String> matchedTerms = const [],
    String? capturedLabelText,
  }) async {
    await _repository.saveShoppingScan(
      ShoppingScan(
        id: const Uuid().v7(),
        verdict: verdict,
        basis: basis,
        scannedAt: DateTime.now(),
        barcode: barcode ?? product?.barcode,
        productId: product?.id,
        productName: product?.name,
        matchedTerms: matchedTerms,
        capturedLabelText: capturedLabelText,
      ),
    );
    await refresh();
  }

  Future<void> deleteShoppingScan(ShoppingScan scan) async {
    await _repository.deleteShoppingScan(scan.id);
    await refresh();
  }

  Future<int> clearShoppingScanHistory() async {
    final deleted = await _repository.clearShoppingScans();
    if (deleted > 0) await refresh();
    return deleted;
  }

  Future<CsvExportBundle> buildCsvExport(
    DateTime start,
    DateTime endExclusive,
  ) async {
    final normalizedStart = localDayStart(start);
    final normalizedEnd = localDayStart(endExclusive);
    if (!normalizedEnd.isAfter(normalizedStart) ||
        normalizedEnd.difference(normalizedStart).inDays > 3660) {
      throw ArgumentError('Invalid export range');
    }
    final meals = await _repository.listMeals(normalizedStart, normalizedEnd);
    final weights = (await _repository.listHealthSamples(
      normalizedStart,
      normalizedEnd,
    )).where((sample) => sample.type == HealthMetricType.weight).toList();
    final labs = (await _repository.listLabResults())
        .where(
          (lab) =>
              !lab.collectedAt.isBefore(normalizedStart) &&
              lab.collectedAt.isBefore(normalizedEnd),
        )
        .toList(growable: false);
    final measurements = await _repository.listBodyMeasurements(
      normalizedStart,
      normalizedEnd,
    );
    return const CsvExportService().build(
      meals: meals,
      weights: weights,
      labs: labs,
      bodyMeasurements: measurements,
    );
  }

  Future<String> buildRangeHealthReport(
    DateTime start,
    DateTime endExclusive, {
    required HealthReportCopy copy,
  }) async {
    final normalizedStart = localDayStart(start);
    final normalizedEnd = localDayStart(endExclusive);
    if (!normalizedEnd.isAfter(normalizedStart) ||
        normalizedEnd.difference(normalizedStart).inDays > 366) {
      throw ArgumentError('Invalid report range');
    }
    final profile = await _repository.getProfile();
    if (profile == null) throw StateError('Profile is required');
    return const HealthReportService().buildRange(
      copy: copy,
      profile: profile,
      start: normalizedStart,
      endExclusive: normalizedEnd,
      nutrition: await _repository.nutritionSummary(
        normalizedStart,
        normalizedEnd,
      ),
      meals: await _repository.listMeals(normalizedStart, normalizedEnd),
      medications: await _repository.listMedications(),
      observations: await _repository.listMedicationObservations(
        start: normalizedStart,
        end: normalizedEnd,
      ),
      workouts: await _repository.listManualWorkouts(
        normalizedStart,
        normalizedEnd,
      ),
      labResults: await _repository.listLabResults(
        start: normalizedStart,
        end: normalizedEnd,
      ),
      bodyMeasurements: await _repository.listBodyMeasurements(
        normalizedStart,
        normalizedEnd,
      ),
    );
  }

  Future<void> deleteManualWorkout(ManualWorkout workout) async {
    await _repository.deleteManualWorkout(workout.id);
    await refresh();
  }

  Future<Food?> lookupBarcode(String barcode) =>
      ref.read(foodCatalogProvider).lookup(barcode);

  Future<void> saveFood(Food food) async {
    await _repository.saveFood(food);
    await refresh();
  }

  Future<void> toggleFoodFavorite(String foodId) async {
    await _repository.toggleFavoriteFood(foodId);
    await refresh();
  }

  Future<void> setOpenFoodFactsEnabled(bool enabled) async {
    await _repository.setSetting('open_food_facts_enabled', enabled.toString());
    await refresh();
  }

  Future<void> setAppLockEnabled(bool enabled) async {
    await _repository.setSetting('app_lock_enabled', enabled.toString());
    await refresh();
  }

  Future<void> configureExternalAi({
    required bool enabled,
    required String endpoint,
    required String model,
    String? apiKey,
  }) async {
    final normalizedEndpoint = endpoint.trim();
    final normalizedModel = enabled
        ? FoodExtractionService.normalizeModelName(model)
        : model.trim();
    if (enabled) {
      final uri = Uri.tryParse(normalizedEndpoint);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.fragment.isNotEmpty) {
        throw const FormatException('Ungültige externe KI-Konfiguration');
      }
      if ((apiKey == null || apiKey.trim().isEmpty) &&
          !await ref.read(aiCredentialServiceProvider).exists()) {
        throw const FormatException('Ein API-Schlüssel ist erforderlich');
      }
    }
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      await ref.read(aiCredentialServiceProvider).write(apiKey);
    }
    await _repository.setSetting('external_ai_enabled', enabled.toString());
    await _repository.setSetting('external_ai_endpoint', normalizedEndpoint);
    await _repository.setSetting('external_ai_model', normalizedModel);
    await _repository.audit('privacy', 'external_ai_configuration_changed', {
      'enabled': enabled,
    });
    await refresh();
  }

  Future<void> clearExternalAiCredential() async {
    await ref.read(aiCredentialServiceProvider).destroy();
    await _repository.setSetting('external_ai_enabled', 'false');
    await _repository.audit('privacy', 'external_ai_credential_deleted');
    await refresh();
  }

  Future<void> installSafetyPack(Uint8List bytes) async {
    final verified = await ref.read(safetyPackServiceProvider).verify(bytes);
    await _repository.installSafetyRules(verified.manifest, verified.rules);
    await refresh();
  }

  Future<List<AiFoodEstimate>> analyzeFoodPhoto(
    List<int> imageBytes, {
    String recognizedText = '',
  }) async {
    final enabled = await _repository.getSetting('external_ai_enabled');
    final endpoint = await _repository.getSetting('external_ai_endpoint');
    final model = await _repository.getSetting('external_ai_model');
    if (enabled != 'true' || endpoint == null || model == null) {
      throw StateError('Externe KI ist nicht aktiviert');
    }
    final estimates = await ref
        .read(foodExtractionServiceProvider)
        .extract(
          endpoint: Uri.parse(endpoint),
          model: model,
          jpegBytes: Uint8List.fromList(imageBytes),
          recognizedText: recognizedText,
        );
    await _repository.audit('network', 'external_ai_photo_analysis', {
      'image_bytes': imageBytes.length,
      'ocr_characters': recognizedText.length.clamp(0, 4000),
      'candidate_count': estimates.length,
    });
    return estimates;
  }

  Future<bool> requestReminderPermission() =>
      ref.read(reminderServiceProvider).requestPermission();

  Future<int> syncHealthData() async {
    final adapter = ref.read(healthDataAdapterProvider);
    final availability = await adapter.availability();
    if (availability == HealthAvailability.needsInstall) {
      throw StateError(
        'Health Connect muss installiert oder aktualisiert werden.',
      );
    }
    if (availability == HealthAvailability.unavailable) {
      throw StateError(
        'Gesundheitsdaten sind auf diesem Gerät nicht verfügbar.',
      );
    }
    const metrics = HealthMetricType.values;
    final granted = await adapter.requestReadAuthorization(metrics);
    if (granted.isEmpty) return 0;
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: 14));
    final incoming = await adapter.read(granted, start, end);
    final existing = await _repository.listHealthSamples(
      start,
      end,
      canonicalOnly: false,
    );
    final preferredSources = await _preferredHealthSources();
    final canonicalized = assignCanonicalHealthIds(
      existing,
      incoming,
      preferredSources: preferredSources,
    );
    await _repository.saveHealthSamples(
      canonicalized,
      importedCount: incoming.length,
    );
    await refresh();
    return incoming.length;
  }

  Future<void> setPreferredHealthSource(
    HealthMetricType type,
    String? source,
  ) async {
    final normalized = source?.trim();
    if (normalized != null && (normalized.isEmpty || normalized.length > 255)) {
      throw ArgumentError.value(source, 'source', 'invalid source');
    }
    final key = 'health_source_${type.name}';
    if (normalized == null) {
      await _repository.deleteSetting(key);
    } else {
      await _repository.setSetting(key, normalized);
    }
    final samples = await _repository.listAllHealthSamples();
    final reassigned = assignCanonicalHealthIds(
      samples,
      const [],
      preferredSources: await _preferredHealthSources(),
    );
    await _repository.saveHealthCanonicalization(reassigned);
    await refresh();
  }

  Future<void> reconcileAfterImport() async {
    await _reconcileReminders();
    await refresh();
  }

  Future<void> destroyAllData() async {
    try {
      await ref.read(reminderServiceProvider).cancelAll();
    } on Object {
      // Crypto-erasure must continue even if the OS reminder API is unavailable.
    }
    await ref.read(aiCredentialServiceProvider).destroy();
    await _repository.destroy();
  }

  Future<void> resetAllData() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await destroyAllData();
      await _repository.initialize();
      await _reconcileReminders();
      return _load();
    });
  }

  Future<void> _reconcileReminders() async {
    final reminders = ref.read(reminderServiceProvider);
    try {
      await reminders.cancelAll();
    } on Object {
      // Continue with best-effort scheduling when bulk cancellation is unavailable.
    }
    for (final medication in await _repository.listMedications()) {
      if (_hasEnded(medication, DateTime.now())) continue;
      try {
        await reminders.schedule(medication);
      } on Object {
        // One unsupported schedule must not suppress other reminders or data.
      }
    }
    if (await _repository.getSetting('water_reminder_enabled') == 'true') {
      try {
        await reminders.scheduleWaterReminder(
          hour: _settingInt(
            await _repository.getSetting('water_reminder_hour'),
            fallback: 10,
            maximum: 23,
          ),
          minute: _settingInt(
            await _repository.getSetting('water_reminder_minute'),
            fallback: 0,
            maximum: 59,
          ),
        );
      } on Object {
        // A water reminder is optional and must not block app startup.
      }
    }
    final mealHour = _validSettingInt(
      await _repository.getSetting('meal_logging_reminder_hour'),
      maximum: 23,
    );
    final mealMinute = _validSettingInt(
      await _repository.getSetting('meal_logging_reminder_minute'),
      maximum: 59,
    );
    if (await _repository.getSetting('meal_logging_reminder_enabled') ==
            'true' &&
        mealHour != null &&
        mealMinute != null) {
      try {
        await reminders.scheduleMealLoggingReminder(
          hour: mealHour,
          minute: mealMinute,
        );
      } on Object {
        // A meal prompt is optional and must not block app startup.
      }
    }
    final weighInWeekday = _validSettingInt(
      await _repository.getSetting('weigh_in_reminder_weekday'),
      minimum: DateTime.monday,
      maximum: DateTime.sunday,
    );
    final weighInHour = _validSettingInt(
      await _repository.getSetting('weigh_in_reminder_hour'),
      maximum: 23,
    );
    final weighInMinute = _validSettingInt(
      await _repository.getSetting('weigh_in_reminder_minute'),
      maximum: 59,
    );
    if (await _repository.getSetting('weigh_in_reminder_enabled') == 'true' &&
        weighInWeekday != null &&
        weighInHour != null &&
        weighInMinute != null) {
      try {
        await reminders.scheduleWeighInReminder(
          weekday: weighInWeekday,
          hour: weighInHour,
          minute: weighInMinute,
        );
      } on Object {
        // A weigh-in prompt is optional and must not block app startup.
      }
    }
  }

  Future<AppSnapshot> _load() async {
    final now = DateTime.now();
    final start = localDayStart(now);
    final end = localDayOffset(start, 1);
    final profile = await _repository.getProfile();
    final foods = await _repository.listFoods();
    final favoriteFoodIds = await _repository.favoriteFoodIds();
    final recentFoods = await _repository.listRecentFoods();
    final meals = await _repository.listMeals(start, end);
    final nutrition = await _repository.nutritionSummary(start, end);
    final fortnightNutrition = await _repository.nutritionSummary(
      localDayOffset(start, -13),
      end,
    );
    final waterIntakeMl = await _repository.waterIntakeMl(start, end);
    final waterReminderEnabled =
        await _repository.getSetting('water_reminder_enabled') == 'true';
    final waterReminderHour = _settingInt(
      await _repository.getSetting('water_reminder_hour'),
      fallback: 10,
      maximum: 23,
    );
    final waterReminderMinute = _settingInt(
      await _repository.getSetting('water_reminder_minute'),
      fallback: 0,
      maximum: 59,
    );
    final savedMealLoggingReminderHour = _validSettingInt(
      await _repository.getSetting('meal_logging_reminder_hour'),
      maximum: 23,
    );
    final savedMealLoggingReminderMinute = _validSettingInt(
      await _repository.getSetting('meal_logging_reminder_minute'),
      maximum: 59,
    );
    final mealLoggingReminderEnabled =
        await _repository.getSetting('meal_logging_reminder_enabled') ==
            'true' &&
        savedMealLoggingReminderHour != null &&
        savedMealLoggingReminderMinute != null;
    final savedWeighInReminderWeekday = _validSettingInt(
      await _repository.getSetting('weigh_in_reminder_weekday'),
      minimum: DateTime.monday,
      maximum: DateTime.sunday,
    );
    final savedWeighInReminderHour = _validSettingInt(
      await _repository.getSetting('weigh_in_reminder_hour'),
      maximum: 23,
    );
    final savedWeighInReminderMinute = _validSettingInt(
      await _repository.getSetting('weigh_in_reminder_minute'),
      maximum: 59,
    );
    final weighInReminderEnabled =
        await _repository.getSetting('weigh_in_reminder_enabled') == 'true' &&
        savedWeighInReminderWeekday != null &&
        savedWeighInReminderHour != null &&
        savedWeighInReminderMinute != null;
    final fastingPlan = FastingPlan.fromSettings(
      enabled: await _repository.getSetting('fasting_enabled') == 'true',
      startMinuteOfDay: await _repository.getSetting('fasting_start_minute'),
      durationHours: await _repository.getSetting('fasting_duration_hours'),
    );
    final consistencyOverviewEnabled =
        await _repository.getSetting('consistency_overview_enabled') == 'true';
    final loggingConsistency = consistencyOverviewEnabled
        ? LoggingConsistency.fromRecordedAt(
            await _repository.listDocumentedAt(
              localDayOffset(start, -365),
              end,
            ),
            now,
          )
        : null;
    final nutritionDayType = _nutritionDayType(
      rawType: await _repository.getSetting('nutrition_day_type'),
      rawDate: await _repository.getSetting('nutrition_day_type_date'),
      today: start,
    );
    final recipes = await _repository.listRecipes();
    final pantryItems = await _repository.listPantryItems();
    final medications = await _repository.listMedications();
    final medicationObservations = await _repository
        .listMedicationObservations();
    final labResults = await _repository.listLabResults();
    final intakeStatus = await _repository.intakeStatusForDay(start);
    final allHealth = await _repository.listHealthSamples(
      start,
      end,
      canonicalOnly: false,
    );
    final health = allHealth
        .where(
          (sample) =>
              sample.canonicalId == null || sample.canonicalId == sample.id,
        )
        .toList(growable: false);
    final weightHistory = await _repository.listHealthSamples(
      localDayOffset(start, -89),
      end,
    );
    final bodyMeasurements = await _repository.listBodyMeasurements(
      localDayOffset(start, -89),
      end,
    );
    final shoppingScans = await _repository.listShoppingScans();
    final manualWorkouts = await _repository.listManualWorkouts(
      localDayOffset(start, -13),
      end,
    );
    final availableHealthSources = <HealthMetricType, Set<String>>{};
    for (final sample in allHealth) {
      availableHealthSources
          .putIfAbsent(sample.type, () => {})
          .add(sample.source);
    }
    final safetyPack = await _repository.loadSafetyRules();
    final assessments =
        SafetyRulesEngine(
          rules: safetyPack.rules,
          isPackCurrent: safetyPack.isCurrent,
        ).assess(
          medications,
          foodCategories: meals
              .expand((meal) => meal.items)
              .expand((item) => item.food.safetyCategories),
          conditionFlags: profile?.safetyFlags ?? const [],
        );
    final effectiveProfile =
        profile ??
        const UserProfile(
          id: 'pending',
          goal: 'Wohlbefinden',
          diet: 'Keine Angabe',
          activityLevel: 'moderat',
          caloriesVisible: false,
          completed: false,
        );
    final due = medications.where((medication) {
      if (!medication.isActiveOn(now)) return false;
      final scheduled = DateTime(
        now.year,
        now.month,
        now.day,
        medication.scheduleHour,
        medication.scheduleMinute,
      );
      return !scheduled.isAfter(now) && intakeStatus[medication.id] == null;
    }).length;
    final sleep = health
        .where((sample) => sample.type == HealthMetricType.sleep)
        .fold<double>(0, (sum, sample) => sum + sample.value);
    final steps = health
        .where((sample) => sample.type == HealthMetricType.steps)
        .fold<double>(0, (sum, sample) => sum + sample.value);
    final completeness =
        ((nutrition.mealCount > 0 ? 0.5 : 0) +
                (health.isNotEmpty ? 0.25 : 0) +
                (profile?.completed == true ? 0.25 : 0))
            .toDouble();
    final threeDaysAgo = now.subtract(const Duration(days: 3));
    final recentWorkouts = manualWorkouts
        .where((workout) => workout.startedAt.isAfter(threeDaysAgo))
        .toList(growable: false);
    final recommendations = const RecommendationEngine().generate(
      RecommendationContext(
        profile: effectiveProfile,
        nutrition: nutrition,
        safetyAssessments: assessments,
        dueMedicationCount: due,
        dataCompleteness: completeness,
        sleepHours: sleep > 0 ? sleep : null,
        steps: health.any((sample) => sample.type == HealthMetricType.steps)
            ? steps
            : null,
        recentWorkoutMinutes: recentWorkouts.fold(
          0,
          (sum, workout) => sum + workout.durationMinutes,
        ),
        recentHighEffortWorkouts: recentWorkouts
            .where((workout) => workout.perceivedExertion >= 8)
            .length,
        lastWorkoutAt: manualWorkouts.isEmpty
            ? null
            : manualWorkouts.first.startedAt,
      ),
      now,
    );
    if (profile != null) await _repository.saveRecommendations(recommendations);
    return AppSnapshot(
      profile: profile,
      foods: foods,
      favoriteFoodIds: favoriteFoodIds,
      recentFoods: recentFoods,
      meals: meals,
      nutrition: nutrition,
      fortnightNutrition: fortnightNutrition,
      waterIntakeMl: waterIntakeMl,
      waterReminderEnabled: waterReminderEnabled,
      waterReminderHour: waterReminderHour,
      waterReminderMinute: waterReminderMinute,
      mealLoggingReminderEnabled: mealLoggingReminderEnabled,
      mealLoggingReminderHour: savedMealLoggingReminderHour ?? 18,
      mealLoggingReminderMinute: savedMealLoggingReminderMinute ?? 0,
      weighInReminderEnabled: weighInReminderEnabled,
      weighInReminderWeekday: savedWeighInReminderWeekday ?? DateTime.sunday,
      weighInReminderHour: savedWeighInReminderHour ?? 9,
      weighInReminderMinute: savedWeighInReminderMinute ?? 0,
      fastingPlan: fastingPlan,
      loggingConsistency: loggingConsistency,
      consistencyOverviewEnabled: consistencyOverviewEnabled,
      nutritionDayType: nutritionDayType,
      recipes: recipes,
      pantryItems: pantryItems,
      medications: medications,
      medicationObservations: medicationObservations,
      labResults: labResults,
      intakeStatus: intakeStatus,
      safetyAssessments: assessments,
      healthSamples: health,
      weightHistory: weightHistory
          .where((sample) => sample.type == HealthMetricType.weight)
          .toList(growable: false),
      bodyMeasurements: bodyMeasurements,
      shoppingScans: shoppingScans,
      manualWorkouts: manualWorkouts,
      availableHealthSources: availableHealthSources,
      preferredHealthSources: await _preferredHealthSources(),
      recommendations: recommendations,
      weeklyReport: await _repository.weeklyReport(now),
      openFoodFactsEnabled:
          await _repository.getSetting('open_food_facts_enabled') == 'true',
      appLockEnabled:
          await _repository.getSetting('app_lock_enabled') == 'true',
      externalAiEnabled:
          await _repository.getSetting('external_ai_enabled') == 'true',
      externalAiEndpoint:
          await _repository.getSetting('external_ai_endpoint') ?? '',
      externalAiModel: await _repository.getSetting('external_ai_model') ?? '',
      hasExternalAiCredential: await ref
          .read(aiCredentialServiceProvider)
          .exists(),
      safetyPackVerifierConfigured: ref
          .read(safetyPackServiceProvider)
          .isVerifierConfigured,
      safetyPackCurrent: safetyPack.isCurrent,
      safetyRuleCount: safetyPack.rules.length,
      safetyPackVersion: safetyPack.professionalVersion,
    );
  }

  Future<Map<HealthMetricType, String>> _preferredHealthSources() async {
    final result = <HealthMetricType, String>{};
    for (final type in HealthMetricType.values) {
      final source = await _repository.getSetting('health_source_${type.name}');
      if (source != null && source.isNotEmpty) result[type] = source;
    }
    return result;
  }

  bool _hasEnded(Medication medication, DateTime day) {
    final end = medication.endDate;
    if (end == null) return false;
    return DateTime(
      day.year,
      day.month,
      day.day,
    ).isAfter(DateTime(end.year, end.month, end.day));
  }

  int _settingInt(
    String? value, {
    required int fallback,
    required int maximum,
  }) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed < 0 || parsed > maximum ? fallback : parsed;
  }

  int? _validSettingInt(
    String? value, {
    int minimum = 0,
    required int maximum,
  }) {
    final parsed = int.tryParse(value ?? '');
    return parsed == null || parsed < minimum || parsed > maximum
        ? null
        : parsed;
  }

  NutritionDayType _nutritionDayType({
    required String? rawType,
    required String? rawDate,
    required DateTime today,
  }) {
    if (rawDate != today.toUtc().toIso8601String()) {
      return NutritionDayType.regular;
    }
    return NutritionDayType.values.firstWhere(
      (dayType) => dayType.name == rawType,
      orElse: () => NutritionDayType.regular,
    );
  }

  String _mealSignature(Meal meal) {
    final items =
        meal.items
            .map((item) => '${item.food.id}:${item.grams.toStringAsFixed(2)}')
            .toList()
          ..sort();
    return '${meal.slot?.name ?? ''}|${meal.label?.trim() ?? ''}|${meal.eatenAt.hour}:${meal.eatenAt.minute}|${items.join(',')}';
  }
}
