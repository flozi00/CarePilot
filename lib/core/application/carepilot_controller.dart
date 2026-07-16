import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/nutrition/data/open_food_facts_catalog.dart';
import '../ai/ai_credential_service.dart';
import '../ai/food_extraction_service.dart';
import '../domain/models.dart';
import '../domain/recommendation_engine.dart';
import '../domain/safety_rules_engine.dart';
import '../native/health_data_adapter.dart';
import '../notifications/reminder_service.dart';
import '../security/backup_service.dart';
import '../security/app_lock_service.dart';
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
    required this.meals,
    required this.nutrition,
    required this.medications,
    required this.intakeStatus,
    required this.safetyAssessments,
    required this.healthSamples,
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
  });

  final UserProfile? profile;
  final List<Food> foods;
  final List<Meal> meals;
  final NutritionSummary nutrition;
  final List<Medication> medications;
  final Map<String, IntakeStatus> intakeStatus;
  final List<SafetyAssessment> safetyAssessments;
  final List<HealthSample> healthSamples;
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

  Future<void> addMeal(List<MealItem> items, {String? label}) async {
    await _repository.addMeal(
      items: items,
      eatenAt: DateTime.now(),
      label: label,
    );
    await refresh();
  }

  Future<void> deleteMeal(Meal meal) async {
    await _repository.deleteMeal(meal.id);
    await refresh();
  }

  Future<void> saveMedication(Medication medication) async {
    await _repository.saveMedication(medication);
    try {
      await ref.read(reminderServiceProvider).schedule(medication);
    } on Object {
      // The schedule remains useful when notification permission is unavailable.
    }
    await refresh();
  }

  Future<void> deleteMedication(Medication medication) async {
    await ref.read(reminderServiceProvider).cancel(medication.id);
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

  Future<Food?> lookupBarcode(String barcode) =>
      ref.read(foodCatalogProvider).lookup(barcode);

  Future<void> saveFood(Food food) async {
    await _repository.saveFood(food);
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
    final normalizedModel = model.trim();
    if (enabled) {
      final uri = Uri.tryParse(normalizedEndpoint);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.fragment.isNotEmpty ||
          normalizedModel.isEmpty ||
          normalizedModel.length > 200) {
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
      try {
        await reminders.schedule(medication);
      } on Object {
        // One unsupported schedule must not suppress other reminders or data.
      }
    }
  }

  Future<AppSnapshot> _load() async {
    final now = DateTime.now();
    final start = localDayStart(now);
    final end = localDayOffset(start, 1);
    final profile = await _repository.getProfile();
    final foods = await _repository.listFoods();
    final meals = await _repository.listMeals(start, end);
    final nutrition = await _repository.nutritionSummary(start, end);
    final medications = await _repository.listMedications();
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
    final availableHealthSources = <HealthMetricType, Set<String>>{};
    for (final sample in allHealth) {
      availableHealthSources
          .putIfAbsent(sample.type, () => {})
          .add(sample.source);
    }
    final assessments = SafetyRulesEngine(
      rules: const [],
      isPackCurrent: false,
    ).assess(medications);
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
      ),
      now,
    );
    if (profile != null) await _repository.saveRecommendations(recommendations);
    return AppSnapshot(
      profile: profile,
      foods: foods,
      meals: meals,
      nutrition: nutrition,
      medications: medications,
      intakeStatus: intakeStatus,
      safetyAssessments: assessments,
      healthSamples: health,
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
}
