import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show protected, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../features/medication/data/dsld_supplement_label_lookup.dart';
import '../../features/medication/data/rxnorm_identity_lookup.dart';
import '../../features/medication/domain/product_barcode.dart';
import '../../features/nutrition/data/open_food_facts_text_search.dart';
import '../../features/nutrition/domain/live_label_ocr_consensus.dart';
import '../../features/nutrition/domain/shopping_guard_same_package_attestation.dart';
import '../ai/ai_credential_service.dart';
import '../ai/food_extraction_service.dart';
import '../catalog/catalog_text.dart';
import '../catalog/catalog_search_models.dart';
import '../catalog/external_catalog_http.dart';
import '../domain/cycle_tracking.dart';
import '../domain/models.dart';
import '../domain/fasting_plan.dart';
import '../domain/food_safety_screening.dart';
import '../domain/logging_consistency.dart';
import '../domain/medication_entry_validation.dart';
import '../domain/medication_supply_reminder.dart';
import '../domain/meal_entry_safety_review.dart';
import '../domain/quick_nutrition_review.dart';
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

part 'rxnorm_identity_transport.dart';
part 'dsld_supplement_label_transport.dart';
part 'open_food_facts_text_search_transport.dart';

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

// Keep the raw requester private: production Open Food Facts text searches
// can only originate from the controller's consent, revocation, cooldown, and
// audit boundary below. The public source-library facade is parser-only.
final _openFoodFactsTextSearchTransportProvider =
    Provider<OpenFoodFactsTextSearchTransport>(
      (_) => _OpenFoodFactsTextSearchTransport(),
    );

// Keep the raw requester private: every app-side lookup must pass through the
// controller's consent, revocation, cooldown, and audit boundary below.
final _rxNormIdentityTransportProvider = Provider<RxNormIdentityTransport>(
  (_) => _RxNormIdentityTransport(),
);

// Keep the DSLD requester private for the same reason as RxNorm: feature code
// only receives the controller action, never an HTTP-capable client that could
// bypass the source-specific consent and revocation gate.
final _dsldSupplementLabelTransportProvider =
    Provider<DsldSupplementLabelTransport>(
      (_) => _DsldSupplementLabelTransport(),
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
    this.foodSearchResults = const [],
    required this.favoriteFoodIds,
    required this.recentFoods,
    this.recentFoodSearchResults = const [],
    this.frequentFoodSearchResults = const [],
    this.recentMealSuggestions = const [],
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
    this.medicationSupplyEstimates = const {},
    this.medicationSupplyReminderEnabled = false,
    required this.medicationObservations,
    required this.labResults,
    required this.intakeStatus,
    this.intakeStatusBySlot = const {},
    required this.safetyAssessments,
    required this.healthSamples,
    this.healthTrendSamples = const [],
    required this.weightHistory,
    required this.bodyMeasurements,
    this.cycleTrackingEnabled = false,
    this.cycleEntries = const [],
    this.cycleCorrelations = const CycleCorrelationSummary.empty(),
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
    this.openFoodFactsTextSearchEnabled = false,
    this.rxNormLookupEnabled = false,
    this.dsldSupplementLookupEnabled = false,
  });

  final UserProfile? profile;

  /// A bounded, ranked on-device browse list (at most 20), not the full food
  /// catalog. Entry flows must use the local search API for arbitrary terms.
  final List<Food> foods;

  /// Preference metadata for [foods], retained separately so Food-only
  /// consumers stay compatible while entry UI can offer an editable last use.
  final List<FoodSearchResult> foodSearchResults;

  final Set<String> favoriteFoodIds;
  final List<Food> recentFoods;

  /// Preference metadata for [recentFoods].
  final List<FoodSearchResult> recentFoodSearchResults;

  /// Local, repeat-use suggestions with confirmed editable amounts.
  final List<FoodSearchResult> frequentFoodSearchResults;

  /// Complete local meals reconstructed from current food records. They only
  /// prefill an editable diary draft and never represent a saved review.
  final List<RecentMealSuggestion> recentMealSuggestions;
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

  /// Local, explicitly documented package-count estimates keyed by plan ID.
  /// A missing entry means supply tracking was not set and no estimate exists.
  final Map<String, MedicationSupplyEstimate> medicationSupplyEstimates;

  /// Device-local opt-in for generic low-supply review notifications.
  final bool medicationSupplyReminderEnabled;
  final List<MedicationObservation> medicationObservations;
  final List<LabResult> labResults;

  /// Legacy one-status-per-plan view, retained for callers that render plans
  /// created before multiple documented daily times were supported.
  final Map<String, IntakeStatus> intakeStatus;

  /// Today's documented intake statuses keyed by medication ID, then stable
  /// schedule-slot ID. A plan can have more than one documented daily time.
  final Map<String, Map<String, IntakeStatus>> intakeStatusBySlot;
  final List<SafetyAssessment> safetyAssessments;
  final List<HealthSample> healthSamples;
  final List<HealthSample> healthTrendSamples;
  final List<HealthSample> weightHistory;
  final List<BodyMeasurement> bodyMeasurements;
  final bool cycleTrackingEnabled;
  final List<CycleEntry> cycleEntries;
  final CycleCorrelationSummary cycleCorrelations;
  final List<ShoppingScan> shoppingScans;
  final List<ManualWorkout> manualWorkouts;
  final Map<HealthMetricType, Set<String>> availableHealthSources;
  final Map<HealthMetricType, String> preferredHealthSources;
  final List<Recommendation> recommendations;
  final WeeklyReport weeklyReport;
  final bool openFoodFactsEnabled;
  final bool openFoodFactsTextSearchEnabled;
  final bool rxNormLookupEnabled;
  final bool dsldSupplementLookupEnabled;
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

Map<String, Map<String, IntakeStatus>> _slotIntakeStatuses(
  Iterable<Medication> medications,
  Map<String, Map<int, IntakeStatus>> statusesByMinute,
) {
  final result = <String, Map<String, IntakeStatus>>{};
  for (final medication in medications) {
    final statuses = statusesByMinute[medication.id];
    if (statuses == null) continue;
    final bySlot = <String, IntakeStatus>{};
    for (final slot in medication.dailyScheduleSlots) {
      final status = statuses[slot.minutesSinceMidnight];
      if (status != null) bySlot[slot.id] = status;
    }
    if (bySlot.isNotEmpty) result[medication.id] = bySlot;
  }
  return result;
}

/// The independently controlled external catalog sources. Their device-local
/// consent is deliberately not included in encrypted CarePilot backups.
enum ExternalCatalogProvider {
  openFoodFactsBarcode(
    settingKey: 'open_food_facts_enabled',
    auditValue: 'open_food_facts_barcode',
  ),
  openFoodFactsTextSearch(
    settingKey: 'open_food_facts_text_search_enabled',
    auditValue: 'open_food_facts_text_search',
  ),
  rxNormIdentity(
    settingKey: 'rxnorm_lookup_enabled',
    auditValue: 'rxnorm_identity',
  ),
  dsldSupplementLabel(
    settingKey: 'dsld_supplement_lookup_enabled',
    auditValue: 'dsld_supplement_label',
  );

  const ExternalCatalogProvider({
    required this.settingKey,
    required this.auditValue,
  });

  final String settingKey;
  final String auditValue;
}

/// Thrown before a remote catalog request when its separate consent is off.
/// The provider and setting key let a caller direct a person to the correct
/// setting without retaining the query or any remote candidate data.
class ExternalCatalogConsentRequired implements Exception {
  const ExternalCatalogConsentRequired(this.provider);

  final ExternalCatalogProvider provider;

  String get settingKey => provider.settingKey;

  @override
  String toString() =>
      'ExternalCatalogConsentRequired(provider: ${provider.auditValue})';
}

/// A provider can process only one user-initiated lookup at a time. Callers
/// should keep the existing result visible instead of starting a second
/// request for the same source.
class ExternalCatalogLookupInProgress implements Exception {
  const ExternalCatalogLookupInProgress(this.provider);

  final ExternalCatalogProvider provider;

  @override
  String toString() =>
      'ExternalCatalogLookupInProgress(provider: ${provider.auditValue})';
}

/// Thrown when a source-specific, device-local request interval has not yet
/// elapsed. It contains no submitted term or remote data.
class ExternalCatalogRateLimited implements Exception {
  const ExternalCatalogRateLimited(
    this.provider, {
    required this.retryAfter,
    this.action,
  });

  final ExternalCatalogProvider provider;
  final Duration retryAfter;

  /// The fixed, non-sensitive action that is cooling down, when available.
  /// It never contains a submitted term, selected identifier, or result data.
  final String? action;

  @override
  String toString() {
    final actionPart = action == null ? '' : ', action: $action';
    return 'ExternalCatalogRateLimited(provider: ${provider.auditValue}'
        '$actionPart, retryAfter: ${retryAfter.inSeconds}s)';
  }
}

/// A receipt for one current-day intake write. It gives the interface a safe
/// short-lived Undo path without allowing it to choose a medication, schedule
/// time, or date independently of the validated write.
final class MedicationIntakeReceipt {
  const MedicationIntakeReceipt._({
    required this.medication,
    required this.slot,
    required this.day,
    required this._eventId,
    required this._previousEvent,
  });

  final Medication medication;
  final MedicationScheduleSlot slot;
  final DateTime day;
  final String _eventId;
  final MedicationIntakePreviousEvent? _previousEvent;

  /// Whether Undo will restore an earlier documented state instead of removing
  /// the newly created record.
  bool get restoresPreviousStatus => _previousEvent != null;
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

/// An opaque, controller-validated product query for one Open Food Facts
/// result refresh. Its constructor is private so callers cannot pass arbitrary
/// meal, profile, medication, or health text to [searchOnlineFoods].
final class OpenFoodFactsProductQuery {
  const OpenFoodFactsProductQuery._(this.value);

  /// The normalized product phrase that the controller gives its transport.
  /// It is display-safe and carries no profile or diary state.
  final String value;
}

class CarePilotController extends AsyncNotifier<AppSnapshot> {
  /// Uses device time in production while allowing deterministic copy-history
  /// boundary tests to provide one fixed local clock.
  ///
  /// Test transports are accepted only while assertions are enabled for
  /// controller-boundary tests. Release builds always use controller-owned
  /// production transports.
  CarePilotController({
    DateTime Function()? mealCopyClock,
    @visibleForTesting
    OpenFoodFactsTextSearchTransport? openFoodFactsTextSearchTransport,
    @visibleForTesting RxNormIdentityTransport? rxNormIdentityTransport,
    @visibleForTesting
    DsldSupplementLabelTransport? dsldSupplementLabelTransport,
  }) : _mealCopyClock = mealCopyClock ?? DateTime.now,
       _debugOpenFoodFactsTextSearchTransport =
           _debugOnlyOpenFoodFactsTextSearchTransport(
             openFoodFactsTextSearchTransport,
           ),
       _debugRxNormIdentityTransport = _debugOnlyRxNormIdentityTransport(
         rxNormIdentityTransport,
       ),
       _debugDsldSupplementLabelTransport =
           _debugOnlyDsldSupplementLabelTransport(dsldSupplementLabelTransport);

  // Open Food Facts documents a 10-searches-per-minute-per-IP limit. Keep
  // explicit barcode and text actions below it without persisting search
  // history or terms.
  static const _openFoodFactsLookupMinimumInterval = Duration(seconds: 6);
  static const _maximumOpenFoodFactsProductQueryTerms = 4;
  static final _openFoodFactsProductQueryStartsWithNumber = RegExp(r'^\d');
  static const _schaerBrandSpellings = <String>{'schaer', 'schar', 'scheer'};
  static const _openFoodFactsNonProductTerms = <String>{
    'a',
    'allergie',
    'allergien',
    'allergies',
    'allergy',
    'also',
    'an',
    'ate',
    'behandeln',
    'beschwerden',
    'can',
    'celiac',
    'coeliac',
    'could',
    'cup',
    'cups',
    'diabetes',
    'diabetic',
    'diabetiker',
    'do',
    'does',
    'drug',
    'drugs',
    'eat',
    'eaten',
    'eating',
    'ein',
    'eine',
    'einem',
    'einen',
    'einer',
    'eins',
    'essen',
    'esse',
    'g',
    'gegessen',
    'gesund',
    'gesundheit',
    'glas',
    'gram',
    'gramm',
    'grams',
    'habe',
    'had',
    'has',
    'have',
    'health',
    'heute',
    'how',
    'ich',
    'in',
    'interaktion',
    'interaction',
    'interactions',
    'intolerance',
    'intolerances',
    'ist',
    'kann',
    'kg',
    'l',
    'liter',
    'litre',
    'mahlzeit',
    'meal',
    'medication',
    'medical',
    'medikament',
    'medizin',
    'mein',
    'meine',
    'ml',
    'my',
    'niere',
    'one',
    'please',
    'pregnancy',
    'pregnant',
    'renal',
    'risk',
    'risiko',
    'safe',
    'safety',
    'search',
    'schwanger',
    'schwangerschaft',
    'sicher',
    'sicherheit',
    'suche',
    'symptom',
    'symptoms',
    'tasse',
    'tbsp',
    'teaspoon',
    'therapy',
    'therapie',
    'tl',
    'today',
    'treatment',
    'want',
    'was',
    'wechselwirkung',
    'what',
    'which',
    'wie',
    'will',
    'would',
    'why',
    'you',
    'your',
  };

  // RxNav permits up to 20 requests per second per IP address. One explicit
  // identity action can make a bounded set of property requests, so keep
  // completed user actions one second apart. DSLD does not publish an
  // equivalent public quota; use the same conservative local interval there.
  // These timers reject rapid repeat actions rather than queueing or retrying
  // anything in the background.
  static const _rxNormIdentityActionMinimumInterval = Duration(seconds: 1);
  static const _rxNormApproximateActionMinimumInterval = Duration(seconds: 1);
  static const _rxNormBarcodeActionMinimumInterval = Duration(seconds: 1);
  static const _dsldSearchActionMinimumInterval = Duration(seconds: 1);
  static const _dsldSelectedLabelActionMinimumInterval = Duration(seconds: 1);
  static const _dsldBarcodeActionMinimumInterval = Duration(seconds: 1);
  static const _externalCatalogConsentReadTimeout = Duration(seconds: 5);
  static const _medicationSupplyEpisodeStateVersion = 1;
  static const _maximumMedicationSupplyEpisodeStateBytes = 256 * 1024;
  static const _maximumMedicationSupplyReminderEpisodes = 1000;
  static const _maximumMedicationIdLength = 255;
  static const _maximumMedicationSupplyEpisodeFingerprintLength = 255;

  CarePilotRepository get _repository => ref.read(repositoryProvider);
  final _externalCatalogLookupsInFlight = <ExternalCatalogProvider>{};
  final _externalCatalogConsentRevoked = <ExternalCatalogProvider>{};
  final _externalCatalogConsentRequests = <ExternalCatalogProvider, bool>{};
  final _externalCatalogConsentVersions = <ExternalCatalogProvider, int>{};
  final _externalCatalogConsentWriteTails =
      <ExternalCatalogProvider, Future<void>>{};
  final _externalCatalogCooldowns =
      <(ExternalCatalogProvider, String), Stopwatch>{};
  final _medicationLifecycleTails = <String, Future<void>>{};
  Future<void> _medicationSupplyReminderTail = Future<void>.value();
  final DateTime Function() _mealCopyClock;
  final OpenFoodFactsTextSearchTransport?
  _debugOpenFoodFactsTextSearchTransport;
  final RxNormIdentityTransport? _debugRxNormIdentityTransport;
  final DsldSupplementLabelTransport? _debugDsldSupplementLabelTransport;

  OpenFoodFactsTextSearchTransport get _openFoodFactsTextSearchTransport =>
      _debugOpenFoodFactsTextSearchTransport ??
      ref.read(_openFoodFactsTextSearchTransportProvider);

  RxNormIdentityTransport get _rxNormIdentityTransport =>
      _debugRxNormIdentityTransport ??
      ref.read(_rxNormIdentityTransportProvider);

  DsldSupplementLabelTransport get _dsldSupplementLabelTransport =>
      _debugDsldSupplementLabelTransport ??
      ref.read(_dsldSupplementLabelTransportProvider);

  static OpenFoodFactsTextSearchTransport?
  _debugOnlyOpenFoodFactsTextSearchTransport(
    OpenFoodFactsTextSearchTransport? transport,
  ) {
    OpenFoodFactsTextSearchTransport? debugTransport;
    assert(() {
      debugTransport = transport;
      return true;
    }());
    return debugTransport;
  }

  static RxNormIdentityTransport? _debugOnlyRxNormIdentityTransport(
    RxNormIdentityTransport? transport,
  ) {
    RxNormIdentityTransport? debugTransport;
    assert(() {
      debugTransport = transport;
      return true;
    }());
    return debugTransport;
  }

  static DsldSupplementLabelTransport? _debugOnlyDsldSupplementLabelTransport(
    DsldSupplementLabelTransport? transport,
  ) {
    DsldSupplementLabelTransport? debugTransport;
    assert(() {
      debugTransport = transport;
      return true;
    }());
    return debugTransport;
  }

  /// Bounds one local consent read before an external catalog request.
  ///
  /// Storage normally completes immediately; subclasses may shorten this in
  /// deterministic boundary tests.
  Duration get externalCatalogConsentReadTimeout =>
      _externalCatalogConsentReadTimeout;

  /// Validates one isolated product phrase before a live, consent-gated
  /// Open Food Facts result refresh. This rejects known
  /// personal-health, medication, tracking, quantity, and narrative terms
  /// rather than trying to remove them from text that could leave the device.
  /// Ordinary descriptors such as "gluten-free" remain searchable.
  OpenFoodFactsProductQuery? createOpenFoodFactsProductQuery(String value) {
    final String normalized;
    try {
      normalized = _canonicalizeOpenFoodFactsProductPhrase(
        OpenFoodFactsTextSearch.normalizeQuery(value),
      );
    } on FormatException {
      return null;
    }
    final terms = normalized.split(' ');
    if (terms.length > _maximumOpenFoodFactsProductQueryTerms ||
        terms.any(
          (term) =>
              term.runes.length < 2 ||
              _openFoodFactsProductQueryStartsWithNumber.hasMatch(term) ||
              _openFoodFactsNonProductTerms.contains(
                CatalogText.normalizeSearchTerm(term),
              ),
        )) {
      return null;
    }
    return OpenFoodFactsProductQuery._(normalized);
  }

  /// Keeps a small set of known package-name spellings searchable without
  /// changing ordinary product words. Open Food Facts commonly indexes the
  /// brand as `Schaer`, while German packaging uses `Schär`; the common
  /// `Scheer` spelling should reach the same product. The compound bread-roll
  /// name is split into the provider's two indexed words.
  static String _canonicalizeOpenFoodFactsProductPhrase(String value) {
    final terms = value.split(' ');
    final canonical = <String>[];
    for (var index = 0; index < terms.length; index++) {
      final term = terms[index];
      final normalized = CatalogText.normalizeSearchTerm(term);
      final followsDoctorBrandPrefix =
          index > 0 &&
          CatalogText.normalizeSearchTerm(terms[index - 1]) == 'dr';
      if (followsDoctorBrandPrefix &&
          _schaerBrandSpellings.contains(normalized)) {
        canonical.add('Schaer');
      } else if (normalized == 'kaisersemmeln') {
        canonical.addAll(const ['Kaiser', 'Semmeln']);
      } else {
        canonical.add(term);
      }
    }
    return canonical.join(' ');
  }

  @override
  Future<AppSnapshot> build() async {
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
    state = await AsyncValue.guard(loadSnapshot);
  }

  @protected
  Future<AppSnapshot> loadSnapshot() => _load();

  Future<void> saveProfile(UserProfile profile) async {
    await _repository.saveProfile(profile);
    await refresh();
  }

  Future<void> addMeal(
    List<MealItem> items, {
    String? label,
    MealSlot? slot,
    DateTime? eatenAt,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    final recordedAt = _pastOrPresentMealTime(eatenAt ?? DateTime.now());
    final current = await _reviewMealEntryAgainstCurrentData(items);
    MealEntryPersistenceGate.requireCurrentAcknowledgement(
      current.review,
      acknowledgement,
    );
    await _repository.addMeal(
      items: current.items,
      eatenAt: recordedAt,
      label: label,
      slot: slot,
      acknowledgement:
          acknowledgement ?? MealEntryAcknowledgement.forReview(current.review),
    );
    await refresh();
  }

  /// Replaces one meal's editable details while preserving its durable ID.
  ///
  /// The food/profile review is repeated immediately before the repository
  /// transaction, so an acknowledgement cannot survive a catalog or profile
  /// change while an edit sheet is open.
  Future<void> updateMeal(
    String mealId, {
    required List<MealItem> items,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    MealEntryAcknowledgement? acknowledgement,
  }) async {
    final recordedAt = _pastOrPresentMealTime(eatenAt);
    final current = await _reviewMealEntryAgainstCurrentData(items);
    MealEntryPersistenceGate.requireCurrentAcknowledgement(
      current.review,
      acknowledgement,
    );
    await _repository.updateMeal(
      id: mealId,
      items: current.items,
      eatenAt: recordedAt,
      label: label,
      slot: slot,
      acknowledgement:
          acknowledgement ?? MealEntryAcknowledgement.forReview(current.review),
    );
    await refresh();
  }

  /// Records an explicitly known nutrition total without inventing a food.
  ///
  /// The acknowledgement is tied to the exact values, timestamp, label and
  /// meal slot. This controller check makes stale or missing confirmation fail
  /// before a repository write; the repository repeats it in its transaction.
  Future<void> addQuickNutritionEntry(
    QuickNutritionEntry entry, {
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    QuickNutritionAcknowledgement? acknowledgement,
  }) async {
    final recordedAt = _pastOrPresentMealTime(eatenAt);
    final review = await reviewQuickNutritionEntry(
      entry,
      eatenAt: recordedAt,
      label: label,
      slot: slot,
    );
    QuickNutritionPersistenceGate.requireCurrentAcknowledgement(
      review,
      acknowledgement,
    );
    await _repository.addQuickNutritionEntry(
      entry: entry,
      eatenAt: recordedAt,
      label: label,
      slot: slot,
      acknowledgement:
          acknowledgement ?? QuickNutritionAcknowledgement.forReview(review),
    );
    await refresh();
  }

  /// Updates only an existing non-itemized nutrition-total entry.
  ///
  /// It cannot convert an itemized meal into a quick entry; that invariant is
  /// enforced again by the repository before its transaction commits.
  Future<void> updateQuickNutritionEntry(
    String mealId, {
    required QuickNutritionEntry entry,
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
    QuickNutritionAcknowledgement? acknowledgement,
  }) async {
    final recordedAt = _pastOrPresentMealTime(eatenAt);
    final review = await reviewQuickNutritionEntry(
      entry,
      eatenAt: recordedAt,
      label: label,
      slot: slot,
    );
    QuickNutritionPersistenceGate.requireCurrentAcknowledgement(
      review,
      acknowledgement,
    );
    await _repository.updateQuickNutritionEntry(
      id: mealId,
      entry: entry,
      eatenAt: recordedAt,
      label: label,
      slot: slot,
      acknowledgement:
          acknowledgement ?? QuickNutritionAcknowledgement.forReview(review),
    );
    await refresh();
  }

  /// Returns meals for one calendar date in the device's local time zone.
  ///
  /// The diary deliberately treats [day]'s local date components as the
  /// selection. A UTC timestamp passed by an integration is first converted
  /// to local time, so an entry is never shown under the wrong local day.
  /// This is a read-only history query; it does not replace the current-day
  /// snapshot used by the rest of the app.
  Future<List<Meal>> loadMealsForLocalDay(DateTime day) {
    final start = localDayStart(day.toLocal());
    if (start.year < 2000) {
      throw ArgumentError.value(
        day,
        'day',
        'Meal history is available from 2000 onwards',
      );
    }
    if (start.isAfter(localDayStart(DateTime.now()))) {
      throw ArgumentError.value(
        day,
        'day',
        'Meal history cannot be loaded for a future day',
      );
    }
    return _repository.listMeals(start, localDayOffset(start, 1));
  }

  DateTime _pastOrPresentMealTime(DateTime eatenAt) {
    if (eatenAt.isAfter(DateTime.now())) {
      throw ArgumentError.value(
        eatenAt,
        'eatenAt',
        'Meal entries cannot be recorded in the future',
      );
    }
    return eatenAt;
  }

  /// Reads current persisted profile and product data for a confirmation UI.
  /// Meal creation and editing repeat the same check immediately before
  /// writing.
  Future<MealEntrySafetyReview> reviewMealEntry(List<MealItem> items) async =>
      (await _reviewMealEntryAgainstCurrentData(items)).review;

  /// Reads the persisted profile for the dedicated quick-total boundary.
  ///
  /// Unlike an itemized meal review, this deliberately cannot inspect foods,
  /// ingredients, allergens, fibre, micronutrients, or medication-food
  /// compatibility. The supplied diary details are part of the fingerprint so
  /// a confirmation cannot be reused after moving or relabeling an entry.
  Future<QuickNutritionReview> reviewQuickNutritionEntry(
    QuickNutritionEntry entry, {
    required DateTime eatenAt,
    String? label,
    MealSlot? slot,
  }) async {
    final recordedAt = _pastOrPresentMealTime(eatenAt);
    return const QuickNutritionReviewService().assess(
      entry: entry,
      profile: await _repository.getProfile(),
      eatenAt: recordedAt.toUtc(),
      slot: slot,
      label: label,
    );
  }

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

  /// Enables or disables one generic, device-local reminder for documented
  /// package counts that reach an explicitly selected local threshold. It
  /// never predicts a refill or recommends changing a medication plan.
  Future<bool> configureMedicationSupplyReminder({
    required bool enabled,
  }) async {
    if (enabled) {
      final reminders = ref.read(reminderServiceProvider);
      final permissionConfirmed =
          await _repository.getSetting(
            MedicationSupplyReminder.permissionConfirmedSettingKey,
          ) ==
          'true';
      var notificationsAvailable = await reminders
          .isMedicationSupplyReminderAvailable();
      if (!permissionConfirmed || !notificationsAvailable) {
        final permissionGranted = await _requestReminderPermission(
          rearmMedicationSupply: true,
        );
        notificationsAvailable = permissionGranted
            ? await reminders.isMedicationSupplyReminderAvailable()
            : false;
      }
      if (!notificationsAvailable) {
        await _repository.setSetting(
          MedicationSupplyReminder.enabledSettingKey,
          'false',
        );
        await _reconcileMedicationSupplyReminder();
        await refresh();
        return false;
      }
    }
    await _repository.setSetting(
      MedicationSupplyReminder.enabledSettingKey,
      enabled.toString(),
    );
    await _reconcileMedicationSupplyReminder();
    await refresh();
    return true;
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
    await _repository.addMeals(
      currentCopy.meals,
      acknowledgement:
          acknowledgement ?? MealEntryAcknowledgement.forReview(current.review),
    );
    await refresh();
    return currentCopy.meals.length;
  }

  Future<_PendingMealCopy?> _pendingYesterdayMealCopy() async {
    final now = _mealCopyClock();
    final today = localDayStart(now);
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
      // Aggregate totals have no food identities to copy into a new food
      // entry. They remain visible in history but require a fresh, explicit
      // quick-total record on the target day.
      if (meal.isQuickNutrition || meal.items.isEmpty) continue;
      final copiedAt = DateTime(
        today.year,
        today.month,
        today.day,
        meal.eatenAt.hour,
        meal.eatenAt.minute,
      );
      // Copying a later slot from yesterday must not make a future diary
      // entry today. It is still available to copy once that local time has
      // passed, and the repository independently enforces the same limit.
      if (copiedAt.isAfter(now)) continue;
      if (!existing.add(_mealSignature(meal))) continue;
      copies.add((
        items: meal.items,
        eatenAt: copiedAt,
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
      for (final food in await _repository.foodsByIds(
        items.map((item) => item.food.id),
      ))
        food.id: food,
    };
    final unavailableFoodIds = <String>{};
    final currentItems = <MealItem>[];
    for (final item in items) {
      final currentFood = currentFoods[item.food.id];
      if (currentFood == null) {
        unavailableFoodIds.add(item.food.id);
        currentItems.add(item);
      } else {
        currentItems.add(
          MealItem(
            food: currentFood,
            grams: item.grams,
            mealItemId: item.mealItemId,
          ),
        );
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

  Future<void> saveMedication(
    Medication medication, {
    required MedicationSaveIntent intent,
  }) => _runMedicationLifecycle(medication.id, () async {
    final normalizedMedication = _validatedMedication(medication);
    var committed = false;
    try {
      await _repository.saveMedication(normalizedMedication, intent: intent);
      committed = true;
    } on MedicationSaveCommittedAuditFailed {
      committed = true;
    } finally {
      if (committed) {
        await _reconcileMedicationReminder(normalizedMedication.id);
        await _reconcileMedicationSupplyReminder();
      }
    }
    await refresh();
  });

  Future<List<SafetyAssessment>> previewMedicationSafety(
    Medication medication,
  ) async {
    final normalizedMedication = _validatedMedication(medication);
    final pack = await _repository.loadSafetyRules();
    final current = await _repository.listMedications();
    final profile = await _repository.getProfile();
    final now = DateTime.now();
    final dayStart = localDayStart(now);
    final todayMeals = await _repository.listMeals(
      dayStart,
      localDayOffset(dayStart, 1),
    );
    final engine = SafetyRulesEngine(
      rules: pack.rules,
      isPackCurrent: pack.isCurrent,
      packSchemaVersion: pack.schemaVersion,
    );
    final todayItems = [for (final meal in todayMeals) ...meal.items];
    final foodCategories = todayItems.expand(
      (item) => item.food.safetyCategories,
    );
    final foodCategoryDataIncomplete = todayMeals.any(
      (meal) => meal.hasIncompleteFoodCategoryContext,
    );
    final before = engine.assess(
      medicationPlansForSafety(current, asOf: now),
      foodCategories: foodCategories,
      foodCategoryDataIncomplete: foodCategoryDataIncomplete,
      conditionFlags: profile?.safetyFlags ?? const [],
    );
    final after = engine.assess(
      medicationPlansForSafety(
        current,
        asOf: now,
        replacement: normalizedMedication,
      ),
      foodCategories: foodCategories,
      foodCategoryDataIncomplete: foodCategoryDataIncomplete,
      conditionFlags: profile?.safetyFlags ?? const [],
    );
    return medicationSafetyPreviewAssessments(
      before,
      after,
      foodCategoryDataIncomplete: foodCategoryDataIncomplete,
    );
  }

  Medication _validatedMedication(Medication medication) {
    final result = const MedicationEntryValidator().validate(medication);
    return switch (result) {
      ValidMedicationEntry(:final normalizedMedication) => normalizedMedication,
      InvalidMedicationEntry(:final issues) => throw ArgumentError.value(
        issues,
        'medication',
        'Invalid medication entry',
      ),
    };
  }

  /// Stops active tracking today while retaining the documented plan, intakes,
  /// observations, and report inputs on this device.
  Future<void> archiveMedication(Medication medication) =>
      _runMedicationLifecycle(medication.id, () async {
        final storedMedication = await _storedMedication(medication.id);
        if (storedMedication == null) {
          throw ArgumentError.value(
            medication.id,
            'medication',
            'Medication plan does not exist',
          );
        }
        try {
          await _repository.archiveMedication(storedMedication.id);
        } finally {
          await _reconcileMedicationReminder(storedMedication.id);
          await _reconcileMedicationSupplyReminder();
        }
        await refresh();
      });

  /// Permanently removes a plan and its related historical records. The UI
  /// calls this only after an explicit destructive confirmation.
  Future<void> permanentlyDeleteMedication(Medication medication) =>
      _runMedicationLifecycle(medication.id, () async {
        try {
          await _repository.permanentlyDeleteMedication(medication.id);
        } finally {
          await _reconcileMedicationReminder(medication.id);
          await _reconcileMedicationSupplyReminder();
        }
        await refresh();
      });

  /// Backward-compatible controller alias. New presentation code must use
  /// [permanentlyDeleteMedication] so its irreversible intent is visible.
  @Deprecated('Use permanentlyDeleteMedication for explicit destructive use.')
  Future<void> deleteMedication(Medication medication) =>
      permanentlyDeleteMedication(medication);

  Future<MedicationIntakeReceipt> recordIntake(
    Medication medication,
    IntakeStatus status, {
    MedicationScheduleSlot? slot,
  }) => _runMedicationLifecycle(medication.id, () async {
    final now = DateTime.now();
    final resolved = await _activeStoredMedicationSlot(
      medication,
      slot,
      day: now,
    );
    final writeResult = await _repository.recordIntakeForSlot(
      medication: resolved.medication,
      slot: resolved.slot,
      day: now,
      status: status,
    );
    await _reconcileMedicationSupplyReminder();
    await refresh();
    return MedicationIntakeReceipt._(
      medication: resolved.medication,
      slot: resolved.slot,
      day: localDayStart(now),
      eventId: writeResult.eventId,
      previousEvent: writeResult.previousEvent,
    );
  });

  /// Restores the actual status captured as part of [receipt]'s database
  /// write. A stale receipt fails closed instead of altering a newer explicit
  /// intake.
  Future<void> restoreIntake(MedicationIntakeReceipt receipt) =>
      _runMedicationLifecycle(receipt.medication.id, () async {
        final now = DateTime.now();
        final today = localDayStart(now);
        if (localDayStart(receipt.day) != today) {
          throw ArgumentError.value(
            receipt.day,
            'receipt',
            'Intake undo is available only on the day it was recorded',
          );
        }
        final resolved = await _activeStoredMedicationSlot(
          receipt.medication,
          receipt.slot,
          day: now,
        );
        final restored = await _repository.restoreIntakeForSlot(
          medication: resolved.medication,
          slot: resolved.slot,
          day: today,
          expectedEventId: receipt._eventId,
          previousEvent: receipt._previousEvent,
        );
        if (!restored) {
          throw StateError(
            'The intake status changed before it could be undone',
          );
        }
        await _reconcileMedicationSupplyReminder();
        await refresh();
      });

  Future<({Medication medication, MedicationScheduleSlot slot})>
  _activeStoredMedicationSlot(
    Medication medication,
    MedicationScheduleSlot? slot, {
    required DateTime day,
  }) async {
    final storedMedication = await _storedMedication(medication.id);
    if (storedMedication == null || !storedMedication.isActiveOn(day)) {
      throw ArgumentError.value(
        medication.id,
        'medication',
        'Medication plan is not active today',
      );
    }
    MedicationScheduleSlot? storedSlot;
    if (slot != null) {
      for (final candidate in storedMedication.dailyScheduleSlots) {
        if (candidate.id == slot.id) {
          storedSlot = candidate;
          break;
        }
      }
      if (storedSlot == null) {
        throw ArgumentError.value(
          slot.id,
          'slot',
          'Schedule slot does not belong to the stored medication plan',
        );
      }
    }
    final scheduleSlot =
        storedSlot ?? storedMedication.dailyScheduleSlots.first;
    return (medication: storedMedication, slot: scheduleSlot);
  }

  Future<Medication?> _storedMedication(String id) async {
    for (final candidate in await _repository.listMedications()) {
      if (candidate.id == id) return candidate;
    }
    return null;
  }

  /// Serializes storage changes and reminder reconciliation for one plan.
  /// Different medication IDs remain independent, while an archive or delete
  /// cannot be overtaken by a stale save that would schedule it again.
  Future<T> _runMedicationLifecycle<T>(
    String medicationId,
    Future<T> Function() action,
  ) {
    final previous =
        _medicationLifecycleTails[medicationId] ?? Future<void>.value();
    final result = previous.then<T>((_) => action());
    final tail = result.then<void>((_) {}, onError: (_, _) {});
    _medicationLifecycleTails[medicationId] = tail;
    unawaited(
      tail.whenComplete(() {
        if (identical(_medicationLifecycleTails[medicationId], tail)) {
          _medicationLifecycleTails.remove(medicationId);
        }
      }),
    );
    return result;
  }

  Future<void> _reconcileMedicationReminder(String medicationId) async {
    try {
      final medication = await _storedMedication(medicationId);
      final reminders = ref.read(reminderServiceProvider);
      if (medication == null ||
          medication.isArchived ||
          _hasEnded(medication, DateTime.now())) {
        await reminders.cancel(medicationId);
      } else {
        await reminders.schedule(medication);
      }
    } on Object {
      // Reconciliation is best effort; durable lifecycle state remains
      // authoritative.
    }
  }

  /// Serializes one global low-supply notification reconciliation. Unlike dose
  /// reminders, this is one non-identifying device notification shared by all
  /// active plans, so concurrent plan edits must not let an older result erase
  /// or recreate a newer episode.
  Future<void> _reconcileMedicationSupplyReminder({
    bool rearmAfterPermissionGrant = false,
  }) {
    final previous = _medicationSupplyReminderTail;
    final result = previous.then<void>((_) async {
      if (rearmAfterPermissionGrant) {
        // An explicit successful permission request may follow a system
        // denial or revocation. Treat it as a deliberate re-arm, rather than
        // leaving a notification episode marked as delivered when the OS
        // could not show it.
        await _repository.setSetting(
          MedicationSupplyReminder.permissionConfirmedSettingKey,
          'true',
        );
        await _clearMedicationSupplyReminderEpisodes();
      }
      await _reconcileMedicationSupplyReminderNow();
    });
    _medicationSupplyReminderTail = result.then<void>(
      (_) {},
      onError: (_, _) {},
    );
    return result;
  }

  Future<void> _reconcileMedicationSupplyReminderNow() async {
    final reminders = ref.read(reminderServiceProvider);
    try {
      final enabled =
          await _repository.getSetting(
            MedicationSupplyReminder.enabledSettingKey,
          ) ==
          'true';
      if (!enabled) {
        await _clearMedicationSupplyReminderEpisodes();
        await reminders.cancelMedicationSupplyReminder();
        return;
      }
      final permissionConfirmed =
          await _repository.getSetting(
            MedicationSupplyReminder.permissionConfirmedSettingKey,
          ) ==
          'true';
      if (!permissionConfirmed) {
        // A restored or legacy preference must not imply that the person has
        // approved notification delivery on this device.
        await _clearMedicationSupplyReminderEpisodes();
        await reminders.cancelMedicationSupplyReminder();
        return;
      }

      final medications = await _repository.listMedications();
      final estimates = await _repository.medicationSupplyEstimates(
        medications,
      );
      final now = DateTime.now();
      final currentEpisodes = <String, String>{};
      for (final medication in medications) {
        final estimate = estimates[medication.id];
        if (!MedicationSupplyReminder.isEligible(
          medication,
          estimate,
          now: now,
        )) {
          continue;
        }
        if (!currentEpisodes.containsKey(medication.id) &&
            currentEpisodes.length >=
                _maximumMedicationSupplyReminderEpisodes) {
          // A malformed or unexpectedly large local dataset must not create
          // unbounded persisted state or repeated generic notifications.
          await _clearMedicationSupplyReminderEpisodes();
          await reminders.cancelMedicationSupplyReminder();
          return;
        }
        currentEpisodes[medication.id] =
            MedicationSupplyReminder.episodeFingerprint(estimate!);
      }
      final previousEpisodes = await _medicationSupplyReminderEpisodes();
      if (currentEpisodes.isEmpty) {
        await _clearMedicationSupplyReminderEpisodes();
        await reminders.cancelMedicationSupplyReminder();
        return;
      }
      if (!await reminders.isMedicationSupplyReminderAvailable()) {
        await _clearMedicationSupplyReminderEpisodes();
        await reminders.cancelMedicationSupplyReminder();
        return;
      }

      final hasNewEpisode = currentEpisodes.entries.any(
        (entry) => previousEpisodes[entry.key] != entry.value,
      );
      if (hasNewEpisode) {
        await reminders.showMedicationSupplyReminder(
          _medicationSupplyReminderNotificationLocale(),
        );
      }
      if (!_sameMedicationSupplyReminderEpisodes(
        previousEpisodes,
        currentEpisodes,
      )) {
        await _saveMedicationSupplyReminderEpisodes(currentEpisodes);
      }
    } on Object {
      // Missing or invalid supply data must never leave a stale low-supply
      // prompt visible. Do not persist an episode after a failed OS display;
      // a later, successful reconciliation can still notify the person.
      try {
        await _clearMedicationSupplyReminderEpisodes();
        await reminders.cancelMedicationSupplyReminder();
      } on Object {
        // Local notifications are optional and cannot block plan updates.
      }
    }
  }

  MedicationSupplyReminderNotificationLocale
  _medicationSupplyReminderNotificationLocale() {
    final languageCode = PlatformDispatcher.instance.locale.languageCode
        .toLowerCase();
    return languageCode == 'de'
        ? MedicationSupplyReminderNotificationLocale.de
        : MedicationSupplyReminderNotificationLocale.en;
  }

  Future<Map<String, String>> _medicationSupplyReminderEpisodes() async {
    final raw = await _repository.getSetting(
      MedicationSupplyReminder.episodeStateSettingKey,
    );
    if (raw == null ||
        raw.length > _maximumMedicationSupplyEpisodeStateBytes ||
        utf8.encode(raw).length > _maximumMedicationSupplyEpisodeStateBytes) {
      return const {};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?> ||
          decoded['version'] != _medicationSupplyEpisodeStateVersion ||
          decoded['episodes'] is! Map<Object?, Object?>) {
        return const {};
      }
      final episodes = decoded['episodes']! as Map<Object?, Object?>;
      if (episodes.length > _maximumMedicationSupplyReminderEpisodes) {
        return const {};
      }
      final result = <String, String>{};
      for (final entry in episodes.entries) {
        final medicationId = entry.key;
        final fingerprint = entry.value;
        if (medicationId is! String ||
            fingerprint is! String ||
            medicationId.isEmpty ||
            medicationId.length > _maximumMedicationIdLength ||
            fingerprint.isEmpty ||
            fingerprint.length >
                _maximumMedicationSupplyEpisodeFingerprintLength) {
          return const {};
        }
        result[medicationId] = fingerprint;
      }
      return Map<String, String>.unmodifiable(result);
    } on Object {
      return const {};
    }
  }

  Future<void> _saveMedicationSupplyReminderEpisodes(
    Map<String, String> episodes,
  ) async {
    if (episodes.length > _maximumMedicationSupplyReminderEpisodes ||
        episodes.entries.any(
          (entry) =>
              entry.key.isEmpty ||
              entry.key.length > _maximumMedicationIdLength ||
              entry.value.isEmpty ||
              entry.value.length >
                  _maximumMedicationSupplyEpisodeFingerprintLength,
        )) {
      throw const FormatException('Invalid medication supply reminder state');
    }
    final serialized = jsonEncode({
      'version': _medicationSupplyEpisodeStateVersion,
      'episodes': episodes,
    });
    if (utf8.encode(serialized).length >
        _maximumMedicationSupplyEpisodeStateBytes) {
      throw const FormatException('Medication supply reminder state is large');
    }
    await _repository.setSetting(
      MedicationSupplyReminder.episodeStateSettingKey,
      serialized,
    );
  }

  Future<void> _clearMedicationSupplyReminderEpisodes() => _repository
      .deleteSetting(MedicationSupplyReminder.episodeStateSettingKey);

  bool _sameMedicationSupplyReminderEpisodes(
    Map<String, String> left,
    Map<String, String> right,
  ) =>
      left.length == right.length &&
      left.entries.every((entry) => right[entry.key] == entry.value);

  Future<void> saveMedicationObservation(
    MedicationObservation observation,
  ) async {
    final storedMedication = await _storedMedication(observation.medicationId);
    if (storedMedication == null) {
      throw ArgumentError.value(
        observation.medicationId,
        'medicationId',
        'Medication plan does not exist',
      );
    }
    if (!storedMedication.allowsObservationAt(observation.recordedAt)) {
      throw MedicationObservationOutsidePlanWindow(observation.medicationId);
    }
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

  Future<void> saveCycleEntry({
    String? id,
    required DateTime date,
    required MenstrualFlow flow,
    Set<CycleSymptom> symptoms = const {},
    int? symptomIntensity,
    String? notes,
  }) async {
    if (await _repository.getSetting(cycleTrackingEnabledSettingKey) !=
        'true') {
      throw StateError('Cycle tracking must be enabled before saving entries');
    }
    await _repository.saveCycleEntry(
      CycleEntry(
        id: id ?? const Uuid().v7(),
        date: date,
        flow: flow,
        symptoms: symptoms,
        symptomIntensity: symptomIntensity,
        notes: notes,
      ),
    );
    await refresh();
  }

  Future<void> deleteCycleEntry(CycleEntry entry) async {
    await _repository.deleteCycleEntry(entry.id);
    await refresh();
  }

  Future<void> setCycleTrackingEnabled(bool enabled) async {
    await _repository.setSetting(
      cycleTrackingEnabledSettingKey,
      enabled.toString(),
    );
    await refresh();
  }

  /// Compatibility entry point for existing Shopping Guard product screens.
  ///
  /// A resolved [product] is re-screened by the repository; [verdict] and
  /// [matchedTerms] are retained only so existing presentation callers do not
  /// need to construct a second request shape. Without a product, this API
  /// accepts only an unresolved yellow barcode scan. Label text deliberately
  /// cannot use this API.
  Future<void> saveShoppingScan({
    required ShoppingVerdict verdict,
    required ShoppingScanBasis basis,
    String? barcode,
    Food? product,
    Iterable<String> matchedTerms = const [],
    String? capturedLabelText,
  }) async {
    if (basis != ShoppingScanBasis.productData || capturedLabelText != null) {
      throw ArgumentError.value(
        basis,
        'basis',
        'label-text scans require saveShoppingLabelScan',
      );
    }
    if (product != null) {
      // The caller's assessment remains display-only. The repository binds
      // this save to the current catalog record and profile transactionally.
      await saveShoppingProductScan(product: product, barcode: barcode);
      return;
    }
    if (verdict != ShoppingVerdict.unclear ||
        matchedTerms.isNotEmpty ||
        barcode == null) {
      throw ArgumentError(
        'Raw Shopping Guard saves may only be unresolved yellow barcodes',
      );
    }
    await saveUnresolvedShoppingBarcodeScan(barcode: barcode);
  }

  /// Saves a catalog-bound product review that the repository re-screens
  /// against the profile current at commit time.
  Future<void> saveShoppingProductScan({
    required Food product,
    String? barcode,
  }) async {
    await _repository.saveShoppingProductScan(
      product: product,
      barcode: barcode,
    );
    await refresh();
  }

  /// Saves one repository-owned cross-check of the current catalog product
  /// and exact live label. Callers supply no verdict, source evidence, or
  /// provenance: the repository reads current state and derives all of them
  /// in its transaction.
  Future<void> saveShoppingCrossCheckedScan({
    required Food product,
    required String barcode,
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    ShoppingGuardSamePackageAttestation? samePackageAttestation,
  }) async {
    await _repository.saveShoppingCrossCheckedScan(
      product: product,
      barcode: barcode,
      capturedLabelText: capturedLabelText,
      liveOcrProof: liveOcrProof,
      samePackageAttestation: samePackageAttestation,
    );
    await refresh();
  }

  /// Saves only an unresolved yellow barcode. No caller-selected verdict or
  /// product metadata crosses this boundary.
  Future<void> saveUnresolvedShoppingBarcodeScan({
    required String barcode,
  }) async {
    await _repository.saveUnresolvedShoppingBarcodeScan(barcode: barcode);
    await refresh();
  }

  /// Saves a Shopping Guard label review from exact text and an optional
  /// opaque live OCR proof.
  ///
  /// Neither UI state nor callers select the verdict: the repository
  /// re-screens the current profile and exact text in its transaction. A
  /// static, changed, stale, or absent proof can still record red/yellow
  /// history, but can never produce a label-text all-clear.
  Future<void> saveShoppingLabelScan({
    required String capturedLabelText,
    LiveLabelOcrProof? liveOcrProof,
    String? barcode,
  }) async {
    await _repository.saveShoppingLabelScan(
      capturedLabelText: capturedLabelText,
      liveOcrProof: liveOcrProof,
      barcode: barcode,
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
    final cycleTrackingEnabled =
        await _repository.getSetting(cycleTrackingEnabledSettingKey) == 'true';
    final cycleEntries = cycleTrackingEnabled
        ? await _repository.listCycleEntries(normalizedStart, normalizedEnd)
        : const <CycleEntry>[];
    return const CsvExportService().build(
      meals: meals,
      weights: weights,
      labs: labs,
      bodyMeasurements: measurements,
      cycleEntries: cycleEntries,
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
    final cycleTrackingEnabled =
        await _repository.getSetting(cycleTrackingEnabledSettingKey) == 'true';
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
      cycleEntries: cycleTrackingEnabled
          ? await _repository.listCycleEntries(normalizedStart, normalizedEnd)
          : const [],
    );
  }

  Future<void> deleteManualWorkout(ManualWorkout workout) async {
    await _repository.deleteManualWorkout(workout.id);
    await refresh();
  }

  /// Resolves an on-device barcode without any network consent. A missing
  /// local product crosses the remote boundary only through the controller's
  /// consent, revocation, pacing, and audit path.
  Future<BarcodeFoodLookup?> lookupBarcode(String barcode) async {
    if (!RegExp(r'^\d{8,14}$').hasMatch(barcode)) {
      throw const FormatException('Ungültiger Barcode');
    }
    final local = await _repository.findFoodByBarcode(barcode);
    if (local != null) return LocalBarcodeFoodLookup(local);
    if (!CatalogText.isValidGtin(barcode)) return null;
    return _runExternalCatalogLookup(
      provider: ExternalCatalogProvider.openFoodFactsBarcode,
      action: 'lookup_barcode',
      minimumInterval: _openFoodFactsLookupMinimumInterval,
      lookup: (beforeRequest) => ref
          .read(foodCatalogProvider)
          .lookup(barcode, beforeRequest: beforeRequest),
      resultCount: (lookup) => lookup is OpenFoodFactsBarcodeLookup ? 1 : 0,
    );
  }

  /// Searches only the on-device food catalog. The UI renders independently
  /// consented online results as a separate source.
  Future<List<Food>> searchFoods(String query) async =>
      (await _repository.searchFoods(
        query,
        limit: 20,
      )).map((result) => result.food).toList(growable: false);

  /// Returns local food matches together with local preference metadata. The
  /// metadata is a convenience hint only; the user still confirms the item
  /// and can edit its amount before saving.
  Future<List<FoodSearchResult>> searchFoodResults(String query) =>
      _repository.searchFoods(query, limit: 20);

  /// Returns one active local food with its preference metadata. Capture
  /// flows use this exact lookup instead of depending on a name-search match.
  Future<FoodSearchResult?> findFoodSearchResultById(String foodId) =>
      _repository.findFoodSearchResultById(foodId);

  /// Personal food names stay local to the selected card. These methods do
  /// not refresh the full snapshot, so editing a name cannot unmount an
  /// in-progress meal draft.
  Future<List<String>> listFoodUserAliases(String foodId) =>
      _repository.listFoodUserAliases(foodId);

  Future<void> addFoodUserAlias(String foodId, String displayAlias) =>
      _repository.addFoodUserAlias(foodId, displayAlias);

  Future<void> deleteFoodUserAlias(String foodId, String displayAlias) =>
      _repository.deleteFoodUserAlias(foodId, displayAlias);

  /// Searches the local curated substance catalog. Results are identity
  /// suggestions; they never choose a dose, schedule, or safety conclusion.
  Future<List<SubstanceSearchResult>> searchSubstances(
    String query, {
    int limit = 12,
  }) => _repository.searchSubstances(query, limit: limit);

  /// Returns local names from previously documented plans as a spelling aid.
  /// The repository intentionally exposes no source plan, dose, schedule, or
  /// safety identity through this path.
  Future<List<String>> searchPersonalMedicationNames(
    String query, {
    required PersonalMedicationSearchKind kind,
    int limit = 6,
  }) => _repository.searchPersonalMedicationNames(
    query,
    kind: kind,
    limit: limit,
  );

  /// Performs one consent-gated, paced Open Food Facts product-result refresh.
  /// The remote client receives only a
  /// controller-validated product term; it never receives a profile, diary,
  /// medication, or schedule. Returned candidates remain transient.
  Future<List<OpenFoodFactsTextSearchCandidate>> searchOnlineFoods(
    OpenFoodFactsProductQuery query,
  ) => _runExternalCatalogLookup(
    provider: ExternalCatalogProvider.openFoodFactsTextSearch,
    action: 'search',
    minimumInterval: _openFoodFactsLookupMinimumInterval,
    lookup: (beforeRequest) => _openFoodFactsTextSearchTransport
        .searchExplicitly(query.value, beforeRequest: beforeRequest),
    resultCount: (candidates) => candidates.length,
  );

  /// Performs one user-initiated U.S. RxNorm identity lookup. It never
  /// confirms an identity or derives dose, schedule, or clinical advice.
  Future<List<RxNormIdentityCandidate>> searchRxNormIdentity(
    String query, {
    bool includeApproximateCandidates = false,
  }) => _runExternalCatalogLookup(
    provider: ExternalCatalogProvider.rxNormIdentity,
    action: includeApproximateCandidates
        ? 'search_identity_with_approximate'
        : 'search_identity',
    // The optional close-name pass is part of the same submitted identity
    // lookup, so it must not create a second pacing bucket.
    cooldownAction: 'search_identity',
    minimumInterval: _rxNormIdentityActionMinimumInterval,
    lookup: (beforeRequest) => _rxNormIdentityTransport.searchIdentity(
      query,
      includeApproximateCandidates: includeApproximateCandidates,
      beforeRequest: beforeRequest,
    ),
    resultCount: (candidates) => candidates.length,
  );

  /// Performs an explicitly requested RxNorm close-name fallback for a
  /// misspelled or near ingredient term. It remains consent-gated and returns
  /// manual-review identity suggestions only; callers must never invoke it
  /// while someone types.
  Future<List<RxNormIdentityCandidate>> searchRxNormApproximateIdentity(
    String query,
  ) => _runExternalCatalogLookup(
    provider: ExternalCatalogProvider.rxNormIdentity,
    action: 'search_approximate_identity',
    minimumInterval: _rxNormApproximateActionMinimumInterval,
    lookup: (beforeRequest) => _rxNormIdentityTransport
        .searchApproximateIdentity(query, beforeRequest: beforeRequest),
    resultCount: (candidates) => candidates.length,
  );

  /// Resolves an explicitly scanned U.S. medication barcode through active
  /// RxNorm NDC associations. The result remains an editable transcription aid.
  Future<List<RxNormProductBarcodeCandidate>> lookupRxNormMedicationBarcode(
    ProductBarcode barcode,
  ) => _runExternalCatalogLookup(
    provider: ExternalCatalogProvider.rxNormIdentity,
    action: 'lookup_medication_barcode',
    minimumInterval: _rxNormBarcodeActionMinimumInterval,
    lookup: (beforeRequest) => _rxNormIdentityTransport.lookupBarcode(
      barcode,
      beforeRequest: beforeRequest,
    ),
    resultCount: (candidates) => candidates.length,
  );

  /// Performs one user-initiated NIH DSLD product-label search. It returns
  /// U.S. label candidates only, not a current-product or clinical check.
  Future<List<DsldLabelSearchCandidate>> searchDsldSupplementLabels(
    String query,
  ) => _runExternalCatalogLookup(
    provider: ExternalCatalogProvider.dsldSupplementLabel,
    action: 'search_labels',
    minimumInterval: _dsldSearchActionMinimumInterval,
    lookup: (beforeRequest) => _dsldSupplementLabelTransport.searchLabels(
      query,
      beforeRequest: beforeRequest,
    ),
    resultCount: (candidates) => candidates.length,
  );

  /// Retrieves only a label result a person explicitly selected. The returned
  /// facts are still manual-review data and never become an intake plan.
  Future<DsldSupplementLabel?> lookupDsldSupplementLabel(String labelId) =>
      _runExternalCatalogLookup(
        provider: ExternalCatalogProvider.dsldSupplementLabel,
        action: 'lookup_selected_label',
        minimumInterval: _dsldSelectedLabelActionMinimumInterval,
        lookup: (beforeRequest) => _dsldSupplementLabelTransport.lookupLabel(
          labelId,
          beforeRequest: beforeRequest,
        ),
        resultCount: (label) => label == null ? 0 : 1,
      );

  /// Resolves an explicitly scanned UPC/GTIN and returns only DSLD labels whose
  /// stored barcode was fetched and compared exactly.
  Future<List<DsldSupplementLabel>> lookupDsldSupplementBarcode(
    ProductBarcode barcode,
  ) => _runExternalCatalogLookup(
    provider: ExternalCatalogProvider.dsldSupplementLabel,
    action: 'lookup_supplement_barcode',
    minimumInterval: _dsldBarcodeActionMinimumInterval,
    lookup: (beforeRequest) => _dsldSupplementLabelTransport.lookupBarcode(
      barcode,
      beforeRequest: beforeRequest,
    ),
    resultCount: (labels) => labels.length,
  );

  Future<void> saveFood(Food food) async {
    await _repository.saveFood(food);
    await refresh();
  }

  /// Persists an explicitly reviewed Open Food Facts product only when the
  /// review flow supplies its opaque, source-bound receipt. Ordinary manual
  /// and imported food saves remain conservative.
  Future<Food> saveReviewedOpenFoodFactsFood(
    Food food,
    OpenFoodFactsReviewReceipt receipt,
  ) async {
    final saved = await _repository.saveReviewedOpenFoodFactsFood(
      food,
      receipt,
    );
    await refresh();
    return saved;
  }

  Future<void> toggleFoodFavorite(String foodId) async {
    await _repository.toggleFavoriteFood(foodId);
    await refresh();
  }

  Future<void> setOpenFoodFactsEnabled(bool enabled) =>
      _setExternalCatalogConsent(
        ExternalCatalogProvider.openFoodFactsBarcode,
        enabled,
      );

  /// Records local consent only. It intentionally does not start a lookup,
  /// prefetch data, or persist any remote search result.
  Future<void> setOpenFoodFactsTextSearchEnabled(bool enabled) =>
      _setExternalCatalogConsent(
        ExternalCatalogProvider.openFoodFactsTextSearch,
        enabled,
      );

  /// Records local consent only. It intentionally does not start a lookup,
  /// prefetch data, or persist any remote search result.
  Future<void> setRxNormLookupEnabled(bool enabled) =>
      _setExternalCatalogConsent(
        ExternalCatalogProvider.rxNormIdentity,
        enabled,
      );

  /// Records local consent only. It intentionally does not start a lookup,
  /// prefetch data, or persist any remote search result.
  Future<void> setDsldSupplementLookupEnabled(bool enabled) =>
      _setExternalCatalogConsent(
        ExternalCatalogProvider.dsldSupplementLabel,
        enabled,
      );

  Future<void> _setExternalCatalogConsent(
    ExternalCatalogProvider provider,
    bool enabled,
  ) async {
    // Fail closed as soon as an opt-out starts, rather than waiting for the
    // asynchronous settings write to finish. An in-flight client rechecks this
    // marker immediately before every request.
    final version = (_externalCatalogConsentVersions[provider] ?? 0) + 1;
    _externalCatalogConsentVersions[provider] = version;
    _externalCatalogConsentRequests[provider] = enabled;
    if (!enabled) _externalCatalogConsentRevoked.add(provider);
    try {
      await _enqueueExternalCatalogConsentWrite(provider, enabled);
      if (_externalCatalogConsentVersions[provider] == version) {
        if (enabled) {
          _externalCatalogConsentRevoked.remove(provider);
        } else {
          _externalCatalogConsentRevoked.add(provider);
        }
      }
    } on Object {
      // A failed enable must not open the network boundary. A failed opt-out
      // remains blocked for this controller lifetime, which is privacy safer
      // than falling back to the stored value.
      if (_externalCatalogConsentVersions[provider] == version) {
        _externalCatalogConsentRevoked.add(provider);
      }
      rethrow;
    }
    await refresh();
  }

  Future<void> _enqueueExternalCatalogConsentWrite(
    ExternalCatalogProvider provider,
    bool enabled,
  ) {
    final previous =
        _externalCatalogConsentWriteTails[provider] ?? Future<void>.value();
    final write = previous
        .catchError((_) {})
        .then<void>(
          (_) => ref
              .read(repositoryProvider)
              .setSetting(provider.settingKey, enabled.toString()),
        );
    _externalCatalogConsentWriteTails[provider] = write;
    return write.whenComplete(() {
      if (identical(_externalCatalogConsentWriteTails[provider], write)) {
        _externalCatalogConsentWriteTails.remove(provider);
      }
    });
  }

  Future<void> _requireCurrentExternalCatalogConsent(
    ExternalCatalogProvider provider,
  ) async {
    final repository = ref.read(repositoryProvider);
    if (_isExternalCatalogConsentBlocked(provider)) {
      throw ExternalCatalogConsentRequired(provider);
    }
    final storedConsent = await _readExternalCatalogConsent(
      repository,
      provider,
    );
    if (storedConsent != 'true' || _isExternalCatalogConsentBlocked(provider)) {
      throw ExternalCatalogConsentRequired(provider);
    }
  }

  /// Binds one lookup to the exact local-consent generation it started with.
  ///
  /// A current `true` setting alone is not enough after an opt-out: a person
  /// may revoke and then re-enable consent while an earlier network response
  /// is still pending. That earlier response must stay discarded rather than
  /// being mistaken for a request made under the new consent.
  Future<int> _requireStableExternalCatalogConsent(
    ExternalCatalogProvider provider, {
    int? expectedGeneration,
  }) async {
    final generationBefore = _externalCatalogConsentVersions[provider] ?? 0;
    if (expectedGeneration != null && generationBefore != expectedGeneration) {
      throw ExternalCatalogConsentRequired(provider);
    }
    await _requireCurrentExternalCatalogConsent(provider);
    final generationAfter = _externalCatalogConsentVersions[provider] ?? 0;
    if (generationAfter != generationBefore ||
        (expectedGeneration != null && generationAfter != expectedGeneration)) {
      throw ExternalCatalogConsentRequired(provider);
    }
    return generationAfter;
  }

  bool _isExternalCatalogConsentBlocked(ExternalCatalogProvider provider) =>
      _externalCatalogConsentRevoked.contains(provider) ||
      _externalCatalogConsentRequests[provider] == false;

  Future<String?> _readExternalCatalogConsent(
    CarePilotRepository repository,
    ExternalCatalogProvider provider,
  ) async {
    final timeout = externalCatalogConsentReadTimeout;
    if (timeout <= Duration.zero) {
      throw StateError('External catalog consent timeout must be positive.');
    }
    final setting = Future<String?>.sync(
      () => repository.getSetting(provider.settingKey),
    );
    final deadline = Completer<String?>();
    final timer = Timer(timeout, () {
      if (!deadline.isCompleted) {
        deadline.completeError(
          TimeoutException('External catalog consent check timed out.'),
        );
      }
    });
    final deadlineFuture = deadline.future;
    // Both futures remain observed after the other wins. In particular, a
    // delayed storage failure after this lookup timed out must not become an
    // unhandled asynchronous error.
    unawaited(setting.catchError((_) => null));
    unawaited(deadlineFuture.catchError((_) => null));
    try {
      return await Future.any<String?>([setting, deadlineFuture]);
    } finally {
      timer.cancel();
    }
  }

  Future<T> _runExternalCatalogLookup<T>({
    required ExternalCatalogProvider provider,
    required String action,
    String? cooldownAction,
    Duration? minimumInterval,
    required Future<T> Function(ExternalCatalogRequestGate beforeRequest)
    lookup,
    required int Function(T result) resultCount,
  }) async {
    final repository = ref.read(repositoryProvider);
    final consentGeneration = await _requireStableExternalCatalogConsent(
      provider,
    );
    if (!_externalCatalogLookupsInFlight.add(provider)) {
      throw ExternalCatalogLookupInProgress(provider);
    }
    try {
      var hasStartedRequest = false;
      Future<void> beforeRequest() async {
        await _requireStableExternalCatalogConsent(
          provider,
          expectedGeneration: consentGeneration,
        );
        // A multi-request provider action (for example, RxNorm properties)
        // must retain its consent re-check before every HTTP send, but it must
        // not throttle its own documented follow-ups. The interval applies to
        // the next explicit user action only.
        if (minimumInterval != null && !hasStartedRequest) {
          _startExternalCatalogCooldown(
            provider,
            cooldownAction ?? action,
            minimumInterval,
          );
          hasStartedRequest = true;
        }
      }

      final result = await lookup(beforeRequest);
      // A request may already be in flight when a person withdraws consent.
      // Never expose, audit, or retain its response after that opt-out, even
      // if the person has since enabled a new consent generation.
      await _requireStableExternalCatalogConsent(
        provider,
        expectedGeneration: consentGeneration,
      );
      await repository.audit('external_catalog', 'lookup_completed', {
        'provider': provider.auditValue,
        'action': action,
        'result_count': resultCount(result),
      });
      await _requireStableExternalCatalogConsent(
        provider,
        expectedGeneration: consentGeneration,
      );
      return result;
    } finally {
      _externalCatalogLookupsInFlight.remove(provider);
    }
  }

  void _startExternalCatalogCooldown(
    ExternalCatalogProvider provider,
    String action,
    Duration minimumInterval,
  ) {
    final key = (provider, action);
    final cooldown = _externalCatalogCooldowns[key];
    if (cooldown != null && cooldown.elapsed < minimumInterval) {
      throw ExternalCatalogRateLimited(
        provider,
        retryAfter: minimumInterval - cooldown.elapsed,
        action: action,
      );
    }
    (_externalCatalogCooldowns[key] ??= Stopwatch())
      ..reset()
      ..start();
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
      if (uri == null) {
        throw const FormatException('Ungültige Vision-KI-Konfiguration');
      }
      FoodExtractionService.validateEndpoint(uri);
      if (!FoodExtractionService.isLocalEndpoint(uri) &&
          (apiKey == null || apiKey.trim().isEmpty) &&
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
      throw StateError('Vision-KI ist nicht aktiviert');
    }
    final endpointUri = Uri.parse(endpoint);
    final localEndpoint = FoodExtractionService.isLocalEndpoint(endpointUri);
    final estimates = await ref
        .read(foodExtractionServiceProvider)
        .extract(
          endpoint: endpointUri,
          model: model,
          jpegBytes: Uint8List.fromList(imageBytes),
          recognizedText: recognizedText,
        );
    await _repository.audit(
      'network',
      localEndpoint ? 'local_ai_photo_analysis' : 'external_ai_photo_analysis',
      {
        'execution_route': localEndpoint ? 'local' : 'external',
        'image_bytes': imageBytes.length,
        'ocr_characters': recognizedText.length.clamp(0, 4000),
        'candidate_count': estimates.length,
      },
    );
    return estimates;
  }

  /// Requests general notification access without changing a low-supply
  /// reminder episode. The dedicated low-supply toggle opts into re-arming
  /// that feature explicitly after a successful request.
  Future<bool> requestReminderPermission() => _requestReminderPermission();

  Future<bool> _requestReminderPermission({
    bool rearmMedicationSupply = false,
  }) async {
    try {
      final granted = await ref
          .read(reminderServiceProvider)
          .requestPermission();
      if (!granted) return false;
      if (rearmMedicationSupply) {
        await _reconcileMedicationSupplyReminder(
          rearmAfterPermissionGrant: true,
        );
      }
      return true;
    } on Object {
      // The optional OS API must not make a local medication plan unusable.
      return false;
    }
  }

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
      await _runMedicationLifecycle<void>(
        medication.id,
        () => _reconcileMedicationReminder(medication.id),
      );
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
    await _reconcileMedicationSupplyReminder();
  }

  Future<AppSnapshot> _load() async {
    final now = DateTime.now();
    final start = localDayStart(now);
    final end = localDayOffset(start, 1);
    final profile = await _repository.getProfile();
    final foodSearchResults = await _repository.searchFoods('', limit: 20);
    final foods = foodSearchResults
        .map((result) => result.food)
        .toList(growable: false);
    final favoriteFoodIds = await _repository.favoriteFoodIds();
    final recentFoodSearchResults = await _repository
        .listRecentFoodSearchResults();
    final recentFoods = recentFoodSearchResults
        .map((result) => result.food)
        .toList(growable: false);
    final frequentFoodSearchResults = await _repository
        .listFrequentFoodSearchResults();
    final recentMealSuggestions = await _repository.listRecentMealSuggestions();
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
    final medicationSupplyEstimates = await _repository
        .medicationSupplyEstimates(medications);
    final medicationSupplyReminderEnabled =
        await _repository.getSetting(
          MedicationSupplyReminder.enabledSettingKey,
        ) ==
        'true';
    final activeMedications = medicationPlansForSafety(medications, asOf: now);
    final medicationObservations = await _repository
        .listMedicationObservations();
    final labResults = await _repository.listLabResults();
    final intakeStatus = await _repository.intakeStatusForDay(start);
    final intakeStatusByMinute = await _repository
        .intakeStatusByScheduledMinuteForDay(start);
    final intakeStatusBySlot = _slotIntakeStatuses(
      medications,
      intakeStatusByMinute,
    );
    final allHealth = await _repository.listHealthSamples(
      localDayOffset(start, -13),
      end,
      canonicalOnly: false,
    );
    final healthTrendSamples = allHealth
        .where(
          (sample) =>
              sample.canonicalId == null || sample.canonicalId == sample.id,
        )
        .toList(growable: false);
    final health = healthTrendSamples
        .where(
          (sample) => sample.start.isBefore(end) && !sample.end.isBefore(start),
        )
        .toList(growable: false);
    final recentHealthHistory = await _repository.listHealthSamples(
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
    final cycleTrackingEnabled =
        await _repository.getSetting(cycleTrackingEnabledSettingKey) == 'true';
    final cycleEntries = cycleTrackingEnabled
        ? await _repository.listCycleEntries(localDayOffset(start, -365), end)
        : const <CycleEntry>[];
    var cycleCorrelations = const CycleCorrelationSummary.empty();
    if (cycleTrackingEnabled) {
      final cycleCorrelationStart = localDayOffset(start, -89);
      cycleCorrelations = const CycleCorrelationService().build(
        entries: cycleEntries
            .where((entry) => !entry.date.isBefore(cycleCorrelationStart))
            .toList(growable: false),
        meals: await _repository.listMeals(cycleCorrelationStart, end),
        workouts: await _repository.listManualWorkouts(
          cycleCorrelationStart,
          end,
        ),
        healthSamples: recentHealthHistory,
      );
    }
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
          packSchemaVersion: safetyPack.schemaVersion,
        ).assess(
          activeMedications,
          foodCategories: meals
              .expand((meal) => meal.items)
              .expand((item) => item.food.safetyCategories),
          foodCategoryDataIncomplete: meals.any(
            (meal) => meal.hasIncompleteFoodCategoryContext,
          ),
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
    final due = dueMedicationSlotCount(
      medications: activeMedications,
      intakeStatusBySlot: intakeStatusBySlot,
      now: now,
    );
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
      foodSearchResults: foodSearchResults,
      favoriteFoodIds: favoriteFoodIds,
      recentFoods: recentFoods,
      recentFoodSearchResults: recentFoodSearchResults,
      frequentFoodSearchResults: frequentFoodSearchResults,
      recentMealSuggestions: recentMealSuggestions,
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
      medicationSupplyEstimates: medicationSupplyEstimates,
      medicationSupplyReminderEnabled: medicationSupplyReminderEnabled,
      medicationObservations: medicationObservations,
      labResults: labResults,
      intakeStatus: intakeStatus,
      intakeStatusBySlot: intakeStatusBySlot,
      safetyAssessments: assessments,
      healthSamples: health,
      healthTrendSamples: healthTrendSamples,
      weightHistory: recentHealthHistory
          .where((sample) => sample.type == HealthMetricType.weight)
          .toList(growable: false),
      bodyMeasurements: bodyMeasurements,
      cycleTrackingEnabled: cycleTrackingEnabled,
      cycleEntries: cycleEntries,
      cycleCorrelations: cycleCorrelations,
      shoppingScans: shoppingScans,
      manualWorkouts: manualWorkouts,
      availableHealthSources: availableHealthSources,
      preferredHealthSources: await _preferredHealthSources(),
      recommendations: recommendations,
      weeklyReport: await _repository.weeklyReport(now),
      openFoodFactsEnabled:
          await _repository.getSetting('open_food_facts_enabled') == 'true',
      openFoodFactsTextSearchEnabled:
          await _repository.getSetting(
            ExternalCatalogProvider.openFoodFactsTextSearch.settingKey,
          ) ==
          'true',
      rxNormLookupEnabled:
          await _repository.getSetting(
            ExternalCatalogProvider.rxNormIdentity.settingKey,
          ) ==
          'true',
      dsldSupplementLookupEnabled:
          await _repository.getSetting(
            ExternalCatalogProvider.dsldSupplementLabel.settingKey,
          ) ==
          'true',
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

/// Selects the medication plans that can affect a safety assessment on [asOf].
///
/// A [replacement] is substituted by stable ID before filtering, so editing a
/// plan cannot make the preview assess both its old and new versions.
List<Medication> medicationPlansForSafety(
  Iterable<Medication> medications, {
  required DateTime asOf,
  Medication? replacement,
}) {
  final replacementId = replacement?.id;
  return [
    for (final medication in medications)
      if (medication.id != replacementId && medication.isActiveOn(asOf))
        medication,
    if (replacement != null && replacement.isActiveOn(asOf)) replacement,
  ];
}

/// Counts documented plan times that are due locally at [now]. Archived,
/// future, and ended plans are excluded even if callers provide the full plan
/// list rather than a pre-filtered active list.
int dueMedicationSlotCount({
  required Iterable<Medication> medications,
  required Map<String, Map<String, IntakeStatus>> intakeStatusBySlot,
  required DateTime now,
}) => medications
    .where((medication) => medication.isActiveOn(now))
    .expand(
      (medication) => medication.dailyScheduleSlots.map(
        (slot) => (medication: medication, slot: slot),
      ),
    )
    .where((scheduledSlot) {
      final scheduled = DateTime(
        now.year,
        now.month,
        now.day,
        scheduledSlot.slot.hour,
        scheduledSlot.slot.minute,
      );
      return !scheduled.isAfter(now) &&
          intakeStatusBySlot[scheduledSlot.medication.id]?[scheduledSlot
                  .slot
                  .id] ==
              null;
    })
    .length;

/// Returns new medication findings while retaining an incomplete historical
/// food-data warning: it remains relevant to every proposed medication.
List<SafetyAssessment> medicationSafetyPreviewAssessments(
  Iterable<SafetyAssessment> before,
  Iterable<SafetyAssessment> after, {
  required bool foodCategoryDataIncomplete,
}) {
  final existing = {
    for (final assessment in before)
      '${assessment.ruleId}|${assessment.severity.name}|${assessment.title}',
  };
  return after
      .where(
        (assessment) =>
            (foodCategoryDataIncomplete &&
                SafetyRulesEngine.isIncompleteFoodCategoryDataAssessment(
                  assessment,
                )) ||
            !existing.contains(
              '${assessment.ruleId}|${assessment.severity.name}|${assessment.title}',
            ),
      )
      .toList(growable: false);
}
