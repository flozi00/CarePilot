import 'dart:convert';

import 'package:carepilot/core/application/carepilot_controller.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_text_search.dart';
import 'package:carepilot/features/nutrition/data/open_food_facts_product_metadata.dart';
import 'package:carepilot/features/nutrition/presentation/manual_food_dialog.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('an unreceipted candidate cannot expose reviewed metadata', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) =>
                reviewedOpenFoodFactsBarcodeDialog(context, _candidate),
          ),
        ),
      ),
    );

    expect(find.byType(ManualFoodDialog), findsOneWidget);
    expect(find.text('Review online values with package'), findsOneWidget);
    expect(
      find.byKey(const Key('manual-food-source-disclosure')),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const Key('manual-food-online-product-metadata'),
        skipOffstage: false,
      ),
      findsNothing,
    );
    expect(
      find.byKey(
        const Key('manual-food-online-product-metadata-review'),
        skipOffstage: false,
      ),
      findsNothing,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
      reason: 'remote data cannot save until the visible reviews are confirmed',
    );
  });

  testWidgets(
    'a live barcode review retries a failed authority write and reloads green',
    (tester) async {
      final database = _ReviewedFoodAuthorityDatabase(
        failAuthorityWriteOnce: true,
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final client = _ReviewedFoodAuthorityClient();
      final catalog = OpenFoodFactsCatalog(repository, client: client);
      final container = ProviderContainer(
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          foodCatalogProvider.overrideWithValue(catalog),
          carePilotControllerProvider.overrideWith(
            _ReviewedFoodAuthorityController.new,
          ),
        ],
      );
      addTearDown(() {
        catalog.close();
        container.dispose();
      });

      final lookup = await tester.runAsync(
        () => container
            .read(carePilotControllerProvider.notifier)
            .lookupBarcode(_liveBarcode),
      );
      expect(lookup, isA<OpenFoodFactsBarcodeLookup>());
      expect(client.requests, hasLength(1));
      expect(database.auditEvents, hasLength(1));
      expect(
        jsonDecode(database.auditEvents.single['metadata_json']! as String),
        {
          'provider': 'open_food_facts_barcode',
          'action': 'lookup_barcode',
          'result_count': 1,
        },
      );
      final candidate = (lookup! as OpenFoodFactsBarcodeLookup).candidate;

      Food? saved;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  key: const Key('open-reviewed-food-dialog'),
                  onPressed: () async {
                    saved = await showDialog<Food>(
                      context: context,
                      builder: (dialogContext) =>
                          reviewedOpenFoodFactsBarcodeDialog(
                            dialogContext,
                            candidate,
                          ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open-reviewed-food-dialog')));
      await tester.pumpAndSettle();
      final metadataReview = find.byKey(
        const Key('manual-food-online-product-metadata-review'),
      );
      await tester.ensureVisible(metadataReview);
      tester.widget<CheckboxListTile>(metadataReview).onChanged!(true);
      await tester.pump();
      final currentPackageReview = find.byKey(const Key('manual-food-review'));
      await tester.dragUntilVisible(
        currentPackageReview,
        find.byType(SingleChildScrollView),
        const Offset(0, -200),
      );
      tester.widget<CheckboxListTile>(currentPackageReview).onChanged!(true);
      await tester.pump();

      final save = find.widgetWithText(FilledButton, 'Save locally');
      await tester.ensureVisible(save);
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      await tester.runAsync(
        () async =>
            await (tester.widget<FilledButton>(save).onPressed! as dynamic)(),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ManualFoodDialog), findsOneWidget);
      expect(database.authorityWriteAttempts, 1);
      expect(database.foods, isEmpty);
      expect(
        database.settings.keys.where(
          FoodAllergenReviewAuthority.isPrivateSettingKey,
        ),
        isEmpty,
      );

      await tester.runAsync(
        () async =>
            await (tester.widget<FilledButton>(save).onPressed! as dynamic)(),
      );
      await tester.pumpAndSettle();
      await tester.pump();

      expect(database.authorityWriteAttempts, 2);
      expect(saved, isNotNull);
      expect(saved!.hasLocalAllergenReviewAuthority, isTrue);
      final stored = Food.fromMap(database.foods.values.single);
      expect(stored.hasLocalAllergenReviewAuthority, isFalse);
      final reloaded = await repository.findFoodByBarcode(_liveBarcode);
      expect(reloaded, isNotNull);
      expect(reloaded!.hasLocalAllergenReviewAuthority, isTrue);
      expect(
        const FoodSafetyScreening().assess(reloaded, _glutenProfile).verdict,
        ShoppingVerdict.noListedAllergens,
      );
      final sidecar =
          jsonDecode(
                database.settings.entries
                    .singleWhere(
                      (entry) =>
                          FoodAllergenReviewAuthority.isPrivateSettingKey(
                            entry.key,
                          ),
                    )
                    .value,
              )
              as Map<String, Object?>;
      expect(sidecar['version'], 2);
      expect(sidecar['mac'], isA<String>());
    },
  );
}

final _candidate = OpenFoodFactsBarcodeCandidate(
  barcode: '4001234567891',
  name: 'Oat drink',
  energyKcal: 42,
  proteinG: 1,
  carbsG: 7,
  fatG: 1,
  fiberG: 1,
  servingSize: '250 ml',
  servingQuantity: 250,
  nutriScoreGrade: 'b',
  productMetadata: OpenFoodFactsProductMetadata.parse({
    'code': '4001234567891',
    'allergens_tags': ['en:milk'],
    'traces_tags': ['en:soy'],
    'ingredients_analysis_tags': ['en:vegan'],
    'categories_tags': ['en:plant-based-foods'],
  }, sourceGtin: '4001234567891')!,
);

const _liveBarcode = '4006381333931';

const _glutenProfile = UserProfile(
  id: 'gluten-profile',
  goal: 'maintenance',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: true,
  completed: true,
  allergies: ['gluten'],
);

class _ReviewedFoodAuthorityController extends CarePilotController {
  @override
  Future<AppSnapshot> build() async => _emptySnapshot();

  @override
  Future<void> refresh() async {}
}

AppSnapshot _emptySnapshot() => AppSnapshot(
  profile: null,
  foods: const [],
  favoriteFoodIds: const {},
  recentFoods: const [],
  meals: const [],
  nutrition: const NutritionSummary(),
  fortnightNutrition: const NutritionSummary(),
  waterIntakeMl: 0,
  waterReminderEnabled: false,
  waterReminderHour: 9,
  waterReminderMinute: 0,
  mealLoggingReminderEnabled: false,
  mealLoggingReminderHour: 19,
  mealLoggingReminderMinute: 0,
  weighInReminderEnabled: false,
  weighInReminderWeekday: 1,
  weighInReminderHour: 8,
  weighInReminderMinute: 0,
  fastingPlan: null,
  loggingConsistency: null,
  consistencyOverviewEnabled: false,
  nutritionDayType: NutritionDayType.regular,
  recipes: const [],
  pantryItems: const [],
  medications: const [],
  medicationObservations: const [],
  labResults: const [],
  intakeStatus: const {},
  safetyAssessments: const [],
  healthSamples: const [],
  weightHistory: const [],
  bodyMeasurements: const [],
  shoppingScans: const [],
  manualWorkouts: const [],
  availableHealthSources: const {},
  preferredHealthSources: const {},
  recommendations: const [],
  weeklyReport: WeeklyReport(
    start: DateTime.utc(2026, 7, 11),
    end: DateTime.utc(2026, 7, 18),
    averageEnergy: 0,
    averageProtein: 0,
    averageFiber: 0,
    adherencePercent: 0,
    adherenceAssessable: false,
    mealDays: 0,
    priorities: const [],
    limitations: const [],
  ),
  openFoodFactsEnabled: false,
  appLockEnabled: false,
  externalAiEnabled: false,
  externalAiEndpoint: '',
  externalAiModel: '',
  hasExternalAiCredential: false,
  safetyPackVerifierConfigured: false,
  safetyPackCurrent: false,
  safetyRuleCount: 0,
  safetyPackVersion: null,
);

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _ReviewedFoodAuthorityDatabase extends Fake implements Database {
  _ReviewedFoodAuthorityDatabase({required this.failAuthorityWriteOnce}) {
    settings['open_food_facts_enabled'] = 'true';
  }

  final foods = <String, Map<String, Object?>>{};
  final settings = <String, String>{};
  final foodSearchTerms = <Map<String, Object?>>[];
  final auditEvents = <Map<String, Object?>>[];
  bool failAuthorityWriteOnce;
  var authorityWriteAttempts = 0;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    final foodsBefore = {
      for (final entry in foods.entries)
        entry.key: Map<String, Object?>.of(entry.value),
    };
    final settingsBefore = Map<String, String>.of(settings);
    final searchTermsBefore = foodSearchTerms
        .map(Map<String, Object?>.of)
        .toList(growable: false);
    try {
      return await action(_ReviewedFoodAuthorityTransaction(this));
    } on Object {
      foods
        ..clear()
        ..addAll(foodsBefore);
      settings
        ..clear()
        ..addAll(settingsBefore);
      foodSearchTerms
        ..clear()
        ..addAll(searchTermsBefore);
      rethrow;
    }
  }

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) => _query(table, where: where, whereArgs: whereArgs, limit: limit);

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _insert(table, values, conflictAlgorithm: conflictAlgorithm);

  Future<List<Map<String, Object?>>> _query(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    int? limit,
  }) async {
    switch (table) {
      case 'foods':
        Iterable<Map<String, Object?>> rows = foods.values;
        if (where?.contains('id = ?') == true) {
          rows = rows.where((row) => row['id'] == whereArgs!.first);
        } else if (where?.contains('barcode = ?') == true) {
          rows = rows.where((row) => row['barcode'] == whereArgs!.first);
        }
        return _copyRows(limit == null ? rows : rows.take(limit));
      case 'settings':
        if (where == 'key = ?') {
          final key = whereArgs!.single;
          final value = key is String ? settings[key] : null;
          return value == null
              ? const []
              : [
                  <String, Object?>{'value': value},
                ];
        }
        return [
          for (final entry in settings.entries)
            <String, Object?>{'key': entry.key, 'value': entry.value},
        ];
      case 'food_preferences':
      case 'food_user_aliases':
        return const [];
      default:
        throw UnsupportedError('Unexpected database query: $table');
    }
  }

  Future<int> _insert(
    String table,
    Map<String, Object?> values, {
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    switch (table) {
      case 'foods':
        final id = values['id'];
        if (id is! String) throw UnsupportedError('Food id is required');
        foods[id] = Map<String, Object?>.of(values);
        return 1;
      case 'food_search_terms':
        foodSearchTerms.add(Map<String, Object?>.of(values));
        return 1;
      case 'settings':
        final key = values['key'];
        final value = values['value'];
        if (key is! String || value is! String) {
          throw UnsupportedError('Invalid setting write');
        }
        if (FoodAllergenReviewAuthority.isPrivateSettingKey(key)) {
          authorityWriteAttempts++;
          if (failAuthorityWriteOnce) {
            failAuthorityWriteOnce = false;
            throw StateError('Simulated reviewed-food authority write failure');
          }
        }
        settings[key] = value;
        return 1;
      case 'audit_events':
        auditEvents.add(Map<String, Object?>.of(values));
        return 1;
      default:
        throw UnsupportedError('Unexpected database insert: $table');
    }
  }

  Future<int> _delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    switch (table) {
      case 'food_search_terms':
        final id = whereArgs?.single;
        final before = foodSearchTerms.length;
        foodSearchTerms.removeWhere((row) => row['food_id'] == id);
        return before - foodSearchTerms.length;
      case 'settings':
        final key = whereArgs?.single;
        return key is String && settings.remove(key) != null ? 1 : 0;
      default:
        throw UnsupportedError('Unexpected database delete: $table');
    }
  }

  List<Map<String, Object?>> _copyRows(Iterable<Map<String, Object?>> rows) =>
      rows.map(Map<String, Object?>.of).toList(growable: false);
}

class _ReviewedFoodAuthorityTransaction extends Fake implements Transaction {
  _ReviewedFoodAuthorityTransaction(this._database);

  final _ReviewedFoodAuthorityDatabase _database;

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) =>
      _database._query(table, where: where, whereArgs: whereArgs, limit: limit);

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _database._insert(table, values, conflictAlgorithm: conflictAlgorithm);

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _database._delete(table, where: where, whereArgs: whereArgs);
}

class _ReviewedFoodAuthorityClient extends http.BaseClient {
  final requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final bytes = utf8.encode(
      jsonEncode({
        'product': {
          'code': _liveBarcode,
          'product_name_de': 'Haferdrink',
          'product_name': 'Oat drink',
          'nutriments': {
            'energy-kcal_100g': 42,
            'proteins_100g': 1,
            'carbohydrates_100g': 7,
            'fat_100g': 1,
            'fiber_100g': 1,
          },
          'allergens_tags': const <String>[],
          'traces_tags': const <String>[],
          'ingredients_analysis_tags': const <String>[],
          'categories_tags': const <String>[],
        },
      }),
    );
    return http.StreamedResponse(
      Stream.value(bytes),
      200,
      contentLength: bytes.length,
      headers: const {'content-type': 'application/json'},
    );
  }
}
