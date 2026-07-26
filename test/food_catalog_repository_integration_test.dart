import 'dart:convert';

import 'package:carepilot/core/catalog/bundled_bls_food_catalog.dart';
import 'package:carepilot/core/catalog/catalog_search_models.dart';
import 'package:carepilot/core/catalog/bundled_food_catalog.dart';
import 'package:carepilot/core/catalog/bundled_rxnorm_catalog.dart';
import 'package:carepilot/core/catalog/food_catalog_source.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/label_completeness.dart';
import 'package:carepilot/core/domain/medication_supply_reminder.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/core/security/food_allergen_review_record_verifier.dart';
import 'package:carepilot/core/domain/substance_catalog.dart';
import 'package:carepilot/core/security/backup_service.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/food_snapshot_codec.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'initialization retires legacy fixture rows, preserves meal links, and indexes bundled aliases',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      for (final id in _legacyFoodIds) {
        expect(
          database.foods[id]!['source'],
          FoodCatalogSources.retiredStarter,
          reason: 'legacy fixture rows must stay addressable for history only',
        );
      }
      expect(
        database.mealItems['legacy-meal-item']!['food_id'],
        'oats',
        reason: 'retiring a food must not rewrite an existing meal foreign key',
      );
      expect(database.foods.containsKey('oats'), isTrue);
      expect(
        await repository.foodsByIds(['water']),
        isEmpty,
        reason: 'retired foods must be unavailable during entry-time review',
      );
      expect(
        await repository.findFoodSearchResultById('water'),
        isNull,
        reason: 'retired foods must not supply capture-entry suggestions',
      );

      expect(
        database.foods['usda-fndds-11360200']!['source'],
        FoodCatalogSources.starter,
      );
      expect(
        database.foods['usda-fndds-24122131']!['source'],
        FoodCatalogSources.starter,
      );
      expect(
        database.foods['bls4-m713100']!['source'],
        FoodCatalogSources.bls4,
      );

      final oatDrink = await repository.searchFoods('Hafermilch');
      expect(
        oatDrink.map((result) => result.food.id),
        contains('usda-fndds-11360200'),
      );
      final chickenBreast = await repository.searchFoods('Hähnchenbrust');
      expect(
        chickenBreast.map((result) => result.food.id),
        contains('usda-fndds-24122131'),
      );
      final genericFood = await repository.searchFoods('plantain raw');
      expect(
        genericFood.map((result) => result.food.id),
        contains('usda-fndds-71905000'),
        reason:
            'a generic FNDDS row outside the former curated subset must '
            'stay searchable from the local database',
      );
      final magerquark = await repository.searchFoods('Magerquark');
      expect(
        magerquark.map((result) => result.food.id),
        contains('bls4-m713100'),
      );
      final englishBlsName = await repository.searchFoods(
        'oat drink unsweetened',
      );
      expect(
        englishBlsName.map((result) => result.food.id),
        contains('bls4-c660000'),
      );
      final folicAcid = await repository.searchSubstances('Folsäure');
      expect(
        folicAcid.map((result) => (result.id, result.atcCode)),
        contains(('folic-acid', 'B03BB01')),
        reason: 'the curated identity must be seeded into the local database',
      );
      expect(
        database.maximumFoodUpdateWhereArgumentCount,
        lessThanOrEqualTo(201),
        reason: 'catalog reconciliation must keep SQL statements portable',
      );
    },
  );

  test(
    'indexes reviewed plural whole-egg aliases as exact local matches',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      for (final query in const ['Eier', 'eggs']) {
        final exactMatches = (await repository.searchFoods(query, limit: 20))
            .where((result) => result.match == FoodSearchMatch.exact)
            .map((result) => result.food.id);

        expect(
          exactMatches,
          unorderedEquals(const ['usda-fndds-31101010', 'usda-fndds-31103010']),
          reason: query,
        );
      }
    },
  );

  test(
    'keeps personal food names searchable through updates and a full reindex',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      const food = Food(
        id: 'personal-alias-breakfast-bowl',
        name: 'Plain grain bowl',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );

      await repository.initialize();
      await repository.saveFood(food);
      await repository.addFoodUserAlias(food.id, 'Breakfast bowl');
      await repository.addFoodUserAlias(food.id, 'Breakfast-bowl');

      expect(
        await repository.listFoodUserAliases(food.id),
        ['Breakfast bowl'],
        reason: 'normalization collisions must not create duplicate names',
      );
      expect(
        (await repository.searchFoods(
          'breakfast bowl',
        )).singleWhere((result) => result.food.id == food.id).match,
        FoodSearchMatch.exact,
      );

      final renamed = Food.fromMap({
        ...food.toMap(),
        'name': 'Renamed grain bowl',
      });
      await repository.updateFood(renamed);
      expect(
        (await repository.searchFoods(
          'breakfast bowl',
        )).map((result) => result.food.id),
        contains(food.id),
        reason: 'an individual food update must retain its personal names',
      );

      database._settings['food_search_index_version'] = 'stale';
      await repository.initialize();
      expect(
        (await repository.searchFoods(
          'breakfast bowl',
        )).map((result) => result.food.id),
        contains(food.id),
        reason: 'the durable alias must survive rebuilding derived search rows',
      );
    },
  );

  test('returns every active food for a shared personal search name', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    const first = Food(
      id: 'personal-alias-collision-first',
      name: 'First personal food',
      energyKcal: 100,
      proteinG: 4,
      carbsG: 16,
      fatG: 2,
      fiberG: 3,
      confidence: DataConfidence.verified,
      source: 'fixture',
    );
    const second = Food(
      id: 'personal-alias-collision-second',
      name: 'Second personal food',
      energyKcal: 100,
      proteinG: 4,
      carbsG: 16,
      fatG: 2,
      fiberG: 3,
      confidence: DataConfidence.verified,
      source: 'fixture',
    );

    await repository.initialize();
    await repository.saveFood(first);
    await repository.saveFood(second);
    await repository.addFoodUserAlias(first.id, 'Weekday basket');
    await repository.addFoodUserAlias(second.id, 'Weekday basket');

    final matches = await repository.searchFoods('weekday basket', limit: 20);
    expect(
      matches.map((result) => result.food.id),
      unorderedEquals([first.id, second.id]),
      reason: 'a personal name is a selection aid, not a hidden ownership rule',
    );
    expect(
      matches.map((result) => result.match),
      everyElement(FoodSearchMatch.exact),
    );
  });

  test('deleting one personal name reindexes the remaining names', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    const food = Food(
      id: 'personal-alias-removal',
      name: 'Neutral drink',
      energyKcal: 100,
      proteinG: 4,
      carbsG: 16,
      fatG: 2,
      fiberG: 3,
      confidence: DataConfidence.verified,
      source: 'fixture',
    );

    await repository.initialize();
    await repository.saveFood(food);
    await repository.addFoodUserAlias(food.id, 'Tea');
    await repository.addFoodUserAlias(food.id, 'Evening drink');
    expect(
      (await repository.searchFoods('tea')).map((result) => result.food.id),
      contains(food.id),
    );

    await repository.deleteFoodUserAlias(food.id, 'Tea');

    expect(await repository.listFoodUserAliases(food.id), ['Evening drink']);
    expect(
      (await repository.searchFoods('tea')).map((result) => result.food.id),
      isNot(contains(food.id)),
    );
    expect(
      (await repository.searchFoods(
        'evening drink',
      )).map((result) => result.food.id),
      contains(food.id),
      reason: 'replacing derived rows must not drop unrelated personal names',
    );

    await repository.deleteFoodUserAlias(food.id, 'Tea');
    expect(await repository.listFoodUserAliases(food.id), ['Evening drink']);
  });

  test(
    'validates personal food names and rejects retired food ownership',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      const activeFood = Food(
        id: 'personal-alias-validation',
        name: 'Validation food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      const retiredFood = Food(
        id: 'personal-alias-retired',
        name: 'Historical food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: FoodCatalogSources.retiredStarter,
      );

      await repository.initialize();
      await repository.saveFood(activeFood);
      database.foods[retiredFood.id] = retiredFood.toMap();

      await expectLater(
        repository.addFoodUserAlias(activeFood.id, 'x'),
        throwsArgumentError,
      );
      await repository.addFoodUserAlias(activeFood.id, 'Ei');
      for (var index = 1; index < 8; index++) {
        await repository.addFoodUserAlias(activeFood.id, 'Alias $index');
      }
      expect(await repository.listFoodUserAliases(activeFood.id), hasLength(8));
      await expectLater(
        repository.addFoodUserAlias(activeFood.id, 'Alias nine'),
        throwsStateError,
      );
      await expectLater(
        repository.addFoodUserAlias(retiredFood.id, 'Historical name'),
        throwsArgumentError,
      );
      await expectLater(
        repository.listFoodUserAliases(retiredFood.id),
        throwsArgumentError,
      );

      await expectLater(
        repository.importAll({
          'food_user_aliases': [
            {
              'food_id': activeFood.id,
              'normalized_alias': 'mismatch',
              'display_alias': 'Tea',
            },
          ],
        }),
        throwsFormatException,
      );
      expect(
        await repository.listFoodUserAliases(activeFood.id),
        hasLength(8),
        reason:
            'backup validation must fail before it can replace local aliases',
      );
    },
  );

  test(
    'retired BLS rows stay historical but are excluded from local entry paths',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      const retiredBlsFood = Food(
        id: 'bls4-retired-food',
        name: 'Retired BLS food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.generic,
        source: FoodCatalogSources.retiredBls4,
        barcode: '4006381333931',
      );
      database.foods[retiredBlsFood.id] = retiredBlsFood.toMap();
      database._foodPreferences[retiredBlsFood.id] = {
        'food_id': retiredBlsFood.id,
        'is_favorite': 1,
        'last_used_at': '2026-07-19T12:00:00.000Z',
        'use_count': 4,
        'last_amount': 100.0,
      };
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      expect(
        database.foods[retiredBlsFood.id]!['source'],
        FoodCatalogSources.retiredBls4,
      );
      expect(
        await repository.findFoodSearchResultById(retiredBlsFood.id),
        isNull,
      );
      expect(await repository.foodsByIds([retiredBlsFood.id]), isEmpty);
      expect(
        await repository.findFoodByBarcode(retiredBlsFood.barcode!),
        isNull,
      );
      expect(
        (await repository.searchFoods(
          retiredBlsFood.name,
        )).map((result) => result.food.id),
        isNot(contains(retiredBlsFood.id)),
      );
      expect(
        (await repository.listRecentFoodSearchResults()).map(
          (result) => result.food.id,
        ),
        isNot(contains(retiredBlsFood.id)),
      );
      expect(
        (await repository.listFrequentFoodSearchResults()).map(
          (result) => result.food.id,
        ),
        isNot(contains(retiredBlsFood.id)),
      );
      expect(
        await repository.favoriteFoodIds(),
        isNot(contains(retiredBlsFood.id)),
      );
      await expectLater(
        repository.toggleFavoriteFood(retiredBlsFood.id),
        throwsArgumentError,
      );
    },
  );

  test(
    'retires a BLS-source ID collision without handing it to FNDDS',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      const collision = Food(
        id: 'usda-fndds-11360200',
        name: 'BLS collision food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.generic,
        source: FoodCatalogSources.bls4,
      );
      database.foods[collision.id] = collision.toMap();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final stored = Food.fromMap(database.foods[collision.id]!);
      expect(stored.source, FoodCatalogSources.retiredBls4);
      expect(stored.name, collision.name);
      expect(await repository.findFoodSearchResultById(collision.id), isNull);
      expect(
        (await repository.searchFoods(
          collision.name,
        )).map((result) => result.food.id),
        isNot(contains(collision.id)),
      );
      expect(
        (await repository.searchFoods(
          'Hafermilch',
        )).map((result) => result.food.id),
        isNot(contains(collision.id)),
        reason: 'FNDDS aliases must never attach to another source row',
      );
    },
  );

  test(
    'recent food results retain the last confirmed amount metadata',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final usedAt = DateTime.utc(2026, 7, 19, 12);
      const food = Food(
        id: 'recent-oats',
        name: 'Recent oats',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      database.foods[food.id] = food.toMap();
      database._foodPreferences[food.id] = {
        'food_id': food.id,
        'is_favorite': 1,
        'last_used_at': usedAt.toIso8601String(),
        'use_count': 4,
        'last_amount': 180.0,
      };

      final result = (await repository.listRecentFoodSearchResults())
          .singleWhere((candidate) => candidate.food.id == food.id);

      expect(result.isFavorite, isTrue);
      expect(result.lastUsedAt, usedAt);
      expect(result.useCount, 4);
      expect(result.lastAmount, 180);

      final exactResult = await repository.findFoodSearchResultById(food.id);
      expect(exactResult, isNotNull);
      expect(exactResult!.food.id, food.id);
      expect(exactResult.isFavorite, isTrue);
      expect(exactResult.lastUsedAt, usedAt);
      expect(exactResult.useCount, 4);
      expect(exactResult.lastAmount, 180);
    },
  );

  test(
    'frequent food results are local, ordered, and require a valid amount',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      const mostUsed = Food(
        id: 'frequent-most-used',
        name: 'Frequent most used',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      const moreRecent = Food(
        id: 'frequent-more-recent',
        name: 'Frequent more recent',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      const oneTime = Food(
        id: 'frequent-one-time',
        name: 'One time',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      const invalidAmount = Food(
        id: 'frequent-invalid-amount',
        name: 'Invalid amount',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      const malformedDate = Food(
        id: 'frequent-malformed-date',
        name: 'Malformed date',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      const retired = Food(
        id: 'frequent-retired',
        name: 'Retired food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: FoodCatalogSources.retiredStarter,
      );
      for (final food in [
        mostUsed,
        moreRecent,
        oneTime,
        invalidAmount,
        malformedDate,
        retired,
      ]) {
        database.foods[food.id] = food.toMap();
      }
      database._foodPreferences.addAll({
        mostUsed.id: {
          'food_id': mostUsed.id,
          'last_used_at': '2026-07-18T12:00:00.000Z',
          'use_count': 7,
          'last_amount': 240.0,
        },
        moreRecent.id: {
          'food_id': moreRecent.id,
          'last_used_at': '2026-07-19T12:00:00.000Z',
          'use_count': 3,
          'last_amount': 80.0,
        },
        oneTime.id: {
          'food_id': oneTime.id,
          'last_used_at': '2026-07-19T13:00:00.000Z',
          'use_count': 1,
          'last_amount': 100.0,
        },
        invalidAmount.id: {
          'food_id': invalidAmount.id,
          'last_used_at': '2026-07-19T14:00:00.000Z',
          'use_count': 9,
          'last_amount': 0.0,
        },
        malformedDate.id: {
          'food_id': malformedDate.id,
          'last_used_at': 'not-a-date',
          'use_count': 10,
          'last_amount': 100.0,
        },
        retired.id: {
          'food_id': retired.id,
          'last_used_at': '2026-07-19T15:00:00.000Z',
          'use_count': 20,
          'last_amount': 100.0,
        },
      });

      final results = await repository.listFrequentFoodSearchResults(limit: 2);

      expect(
        results.map((result) => result.food.id),
        orderedEquals([mostUsed.id, moreRecent.id]),
      );
      expect(results.first.lastAmount, 240);
      expect(results.last.lastAmount, 80);
    },
  );

  test(
    'batch-hydrates reviewed food authority for local type-ahead paths',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        _foodAuthorityKeyName: base64UrlEncode(_foodAuthorityKeyBytes),
      });
      addTearDown(() => FlutterSecureStorage.setMockInitialValues(const {}));

      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final verified = _reviewedBatchFood(
        id: 'batch-reviewed-valid',
        name: 'Reviewed batch valid',
        barcode: '4001234567891',
      );
      final tampered = _reviewedBatchFood(
        id: 'batch-reviewed-tampered',
        name: 'Reviewed batch tampered',
        barcode: '4001234567884',
      );
      const ordinary = Food(
        id: 'batch-ordinary',
        name: 'Reviewed batch ordinary',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      for (final food in [verified, tampered, ordinary]) {
        database.foods[food.id] = food.toMap();
        database._foodSearchTerms[food.id] = const {
          (kind: 'name', term: 'reviewed batch food'),
          (kind: 'token', term: 'reviewed'),
          (kind: 'token', term: 'batch'),
          (kind: 'token', term: 'food'),
        };
        database._foodPreferences[food.id] = {
          'food_id': food.id,
          'last_used_at': '2026-07-19T12:00:00.000Z',
          'use_count': 2,
          'last_amount': 100.0,
        };
      }
      await _seedSignedReviewedFoodAuthority(database, verified);
      await _seedSignedReviewedFoodAuthority(database, tampered);
      final tamperedKey =
          '${FoodAllergenReviewAuthority.settingKeyPrefix}${tampered.id}';
      final tamperedRecord =
          jsonDecode(database._settings[tamperedKey]!) as Map<String, Object?>;
      database._settings[tamperedKey] = jsonEncode({
        ...tamperedRecord,
        'mac': List<String>.filled(43, 'A').join(),
      });

      Future<void> expectOneVerifiedBatch(
        Future<List<FoodSearchResult>> Function() load,
      ) async {
        database.resetReviewedFoodAuthorityReadCounts();
        final results = await load();
        final byId = {
          for (final result in results) result.food.id: result.food,
        };

        expect(byId[verified.id]!.hasLocalAllergenReviewAuthority, isTrue);
        expect(byId[tampered.id]!.hasLocalAllergenReviewAuthority, isFalse);
        expect(database.reviewedFoodAuthorityBatchReadCount, 1);
        expect(database.reviewedFoodAuthoritySingleReadCount, 0);
        expect(
          database.reviewedFoodAuthorityBatchReadKeys.single,
          unorderedEquals([
            '${FoodAllergenReviewAuthority.settingKeyPrefix}${verified.id}',
            tamperedKey,
          ]),
        );
      }

      await expectOneVerifiedBatch(
        () => repository.searchFoods('reviewed batch'),
      );
      await expectOneVerifiedBatch(() => repository.searchFoods(''));
      await expectOneVerifiedBatch(
        () => repository.listRecentFoodSearchResults(),
      );
      await expectOneVerifiedBatch(
        () => repository.listFrequentFoodSearchResults(),
      );
    },
  );

  test(
    'recent meal suggestions use only complete current local food rows',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      const current = Food(
        id: 'current-food',
        name: 'Current food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      const retired = Food(
        id: 'retired-food',
        name: 'Retired food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: FoodCatalogSources.retiredStarter,
      );
      const malformed = Food(
        id: 'malformed-food',
        name: 'Malformed food',
        energyKcal: 100,
        proteinG: 4,
        carbsG: 16,
        fatG: 2,
        fiberG: 3,
        confidence: DataConfidence.verified,
        source: 'fixture',
      );
      database.foods.addAll({
        current.id: current.toMap(),
        retired.id: retired.toMap(),
        malformed.id: malformed.toMap()..['energy_kcal'] = 1001.0,
      });
      database.portableRows('meals').addAll({
        'valid-meal': {
          'id': 'valid-meal',
          'label': ' Fresh lunch ',
          'eaten_at': '2026-07-19T12:00:00.000Z',
          'metadata_json': '{"slot":"lunch"}',
        },
        'missing-meal': {
          'id': 'missing-meal',
          'eaten_at': '2026-07-19T13:00:00.000Z',
          'metadata_json': '{}',
        },
        'retired-meal': {
          'id': 'retired-meal',
          'eaten_at': '2026-07-19T14:00:00.000Z',
          'metadata_json': '{}',
        },
        'malformed-meal': {
          'id': 'malformed-meal',
          'eaten_at': '2026-07-19T15:00:00.000Z',
          'metadata_json': '{}',
        },
        'invalid-amount-meal': {
          'id': 'invalid-amount-meal',
          'eaten_at': '2026-07-19T16:00:00.000Z',
          'metadata_json': '{}',
        },
      });
      database.mealItems.addAll({
        'valid-item': {
          'id': 'valid-item',
          'meal_id': 'valid-meal',
          'food_id': current.id,
          'grams': 150.0,
          'food_snapshot_json': '{"name":"Stale snapshot"}',
        },
        'missing-item': {
          'id': 'missing-item',
          'meal_id': 'missing-meal',
          'food_id': 'missing-food',
          'grams': 100.0,
          'food_snapshot_json': '{}',
        },
        'retired-item': {
          'id': 'retired-item',
          'meal_id': 'retired-meal',
          'food_id': retired.id,
          'grams': 100.0,
          'food_snapshot_json': '{}',
        },
        'malformed-item': {
          'id': 'malformed-item',
          'meal_id': 'malformed-meal',
          'food_id': malformed.id,
          'grams': 100.0,
          'food_snapshot_json': '{}',
        },
        'invalid-amount-item': {
          'id': 'invalid-amount-item',
          'meal_id': 'invalid-amount-meal',
          'food_id': current.id,
          'grams': 0.0,
          'food_snapshot_json': '{}',
        },
      });

      final suggestions = await repository.listRecentMealSuggestions();

      expect(suggestions, hasLength(1));
      expect(suggestions.single.label, 'Fresh lunch');
      expect(suggestions.single.slot, MealSlot.lunch);
      expect(suggestions.single.items.single.food.name, 'Current food');
      expect(suggestions.single.items.single.grams, 150);
    },
  );

  test(
    'normalizes legacy-retired rows even when the catalog is already seeded',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.setStarterCatalogVersion(await _currentSeedMarker());
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      expect(
        database.foods['water']!['source'],
        FoodCatalogSources.retiredStarter,
      );
      expect(database.foods.containsKey('usda-fndds-11360200'), isFalse);
    },
  );

  test('rebuilds when a legacy seed marker has no content revision', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    database.setStarterCatalogVersion(
      '${BundledFoodCatalog.manifestId}/${BundledFoodCatalog.manifestVersion}',
    );
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    expect(database.foods.containsKey('usda-fndds-11360200'), isTrue);
  });

  test(
    'reconciles managed foods when the reviewed category mapping changes',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final catalog = BundledFoodCatalog.parse(
        await rootBundle.loadString(BundledFoodCatalog.assetPath),
      );
      final coffee = catalog.entries
          .singleWhere((entry) => entry.fnddsFoodCode == '92101000')
          .food;
      database.foods[coffee.id] = coffee.toMap()
        ..['metadata_json'] = jsonEncode({
          'allergenTags': const <String>[],
          'traceTags': const <String>[],
          'ingredientAnalysisTags': const <String>[],
          'safetyCategories': const <String>[],
          'allergenDataAvailable': false,
          'allergenDataVersion': 0,
          'allergenDataExplicitlyReviewed': false,
          'allergenDataSourceArraysComplete': false,
          'reviewedProductGtin': null,
          'servingSize': null,
          'servingQuantity': null,
          'nutriScoreGrade': null,
          'displayNameEn': coffee.englishDisplayName,
        });
      database.setStarterCatalogVersion(
        '${catalog.manifest.id}/${catalog.manifest.version}/'
        '${catalog.manifest.contentRevision}/fndds-identity-v0',
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      expect(Food.fromMap(database.foods[coffee.id]!).safetyCategories, const [
        'caffeine',
      ]);
    },
  );

  test('retires removed starter rows in bounded update chunks', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    for (var index = 0; index < 1000; index++) {
      final food = _staleStarterFood(index);
      database.foods[food.id] = food.toMap();
    }
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    expect(
      database.foods['retired-starter-999']!['source'],
      FoodCatalogSources.retiredStarter,
    );
    expect(
      database.maximumFoodUpdateWhereArgumentCount,
      lessThanOrEqualTo(201),
      reason: 'catalog reconciliation must use bounded SQL variable chunks',
    );
  });

  test(
    'legacy catalog reseed persists English names and keeps them searchable after an update',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      const oatMilkId = 'usda-fndds-11360200';
      final catalog = BundledFoodCatalog.parse(
        await rootBundle.loadString(BundledFoodCatalog.assetPath),
      );
      final currentOatMilk = catalog.entries
          .singleWhere((entry) => entry.food.id == oatMilkId)
          .food;
      final v1Row = Map<String, Object?>.of(currentOatMilk.toMap());
      v1Row['metadata_json'] =
          '{"allergenTags":[],"traceTags":[],"ingredientAnalysisTags":[],"safetyCategories":[],"allergenDataAvailable":false,"allergenDataVersion":0,"servingSize":null,"servingQuantity":null,"nutriScoreGrade":null}';
      database.foods[oatMilkId] = v1Row;
      database.setStarterCatalogVersion(
        '${catalog.manifest.id}/2021-2023-2024-10-v1/'
        '${catalog.manifest.contentRevision}',
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final upgraded = Food.fromMap(database.foods[oatMilkId]!);
      expect(upgraded.englishDisplayName, 'Oat milk');

      // saveFood replaces the derived terms. The alternate display name must
      // survive that path instead of requiring a later full index rebuild.
      await repository.saveFood(upgraded);
      final matches = await repository.searchFoods('oat milk');
      expect(matches.map((result) => result.food.id), contains(oatMilkId));
    },
  );

  test(
    'downgrades cached legacy Open Food Facts allergen completeness',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.foods['legacy-open-food-facts'] = _legacyOpenFoodFactsFood()
          .toMap();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final cached = await repository.findFoodByBarcode('4000000000000');
      expect(cached, isNotNull);
      expect(cached!.allergenTags, contains('en:gluten'));
      expect(cached.traceTags, contains('en:soy'));
      expect(cached.allergenDataAvailable, isFalse);
      expect(cached.allergenDataVersion, FoodAllergenMetadata.currentVersion);
      expect(cached.allergenDataExplicitlyReviewed, isFalse);
      expect(cached.allergenDataSourceArraysComplete, isFalse);
    },
  );

  test(
    'downgrades pre-review v2 Open Food Facts cache after a prior migration',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.foods['current-open-food-facts'] = _currentOpenFoodFactsFood()
          .toMap();
      database._settings['open_food_facts_allergen_metadata_migration_version'] =
          '3';
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final cached = await repository.findFoodByBarcode('4000000000001');
      expect(cached, isNotNull);
      expect(cached!.allergenDataAvailable, isFalse);
      expect(cached.allergenDataVersion, FoodAllergenMetadata.currentVersion);
      expect(cached.allergenDataExplicitlyReviewed, isFalse);
    },
  );

  test('normalizes malformed legacy Open Food Facts metadata', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    final malformed = _legacyOpenFoodFactsFood().toMap()
      ..['id'] = 'malformed-open-food-facts'
      ..['barcode'] = '4000000000002'
      ..['metadata_json'] = '{not-json';
    database.foods['malformed-open-food-facts'] = malformed;
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    final cached = await repository.findFoodByBarcode('4000000000002');
    expect(cached, isNotNull);
    expect(cached!.allergenTags, isEmpty);
    expect(cached.traceTags, isEmpty);
    expect(cached.allergenDataAvailable, isFalse);
    expect(cached.allergenDataVersion, FoodAllergenMetadata.currentVersion);
    expect(cached.allergenDataExplicitlyReviewed, isFalse);
    expect(cached.allergenDataSourceArraysComplete, isFalse);
  });

  test(
    'rejects a forged complete-allergen record before it reaches storage',
    () async {
      final repository = CarePilotRepository(
        _TestCarePilotDatabase(_CatalogDatabase.withLegacyFixture()),
      );

      await expectLater(
        repository.saveFood(
          const Food(
            id: 'forged-allergen-food',
            name: 'Forged food',
            energyKcal: 1,
            proteinG: 1,
            carbsG: 1,
            fatG: 1,
            fiberG: 1,
            confidence: DataConfidence.community,
            source: FoodAllergenMetadata.reviewedOpenFoodFactsTextSearchSource,
            allergenTags: ['en:unmapped-allergen'],
            allergenDataAvailable: true,
            allergenDataVersion: FoodAllergenMetadata.currentVersion,
            allergenDataExplicitlyReviewed: true,
            allergenDataSourceArraysComplete: true,
          ),
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'rejects a review proof that is not bound to the current GTIN',
    () async {
      final repository = CarePilotRepository(
        _TestCarePilotDatabase(_CatalogDatabase.withLegacyFixture()),
      );

      await expectLater(
        repository.saveFood(
          const Food(
            id: 'mismatched-reviewed-gtin',
            name: 'Mismatched review',
            barcode: '4001234567891',
            energyKcal: 1,
            proteinG: 1,
            carbsG: 1,
            fatG: 1,
            fiberG: 1,
            confidence: DataConfidence.community,
            source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
            allergenDataAvailable: true,
            allergenDataVersion: FoodAllergenMetadata.currentVersion,
            allergenDataExplicitlyReviewed: true,
            allergenDataSourceArraysComplete: true,
            reviewedProductGtin: '4001234567884',
          ),
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'generic food saves downgrade a crafted reviewed tuple and clear authority',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final food = _reviewedAllClearFood(
        id: 'generic-reviewed-tuple',
        barcode: '4001234567891',
      );

      await repository.saveFood(food);

      final storedMetadata =
          jsonDecode(database.foods[food.id]!['metadata_json']! as String)
              as Map<String, Object?>;
      expect(storedMetadata['allergenDataAvailable'], isFalse);
      expect(
        database._settings.keys,
        isNot(
          contains(startsWith(FoodAllergenReviewAuthority.settingKeyPrefix)),
        ),
      );
      final reloaded = await repository.findFoodByBarcode(food.barcode!);
      expect(reloaded, isNotNull);
      expect(reloaded!.hasLocalAllergenReviewAuthority, isFalse);
      expect(
        const FoodSafetyScreening()
            .assess(reloaded, _glutenFreeProfile)
            .verdict,
        ShoppingVerdict.unclear,
      );
      final privateKey =
          '${FoodAllergenReviewAuthority.settingKeyPrefix}${food.id}';
      await expectLater(repository.getSetting(privateKey), throwsArgumentError);
      await expectLater(
        repository.setSetting(privateKey, 'forged'),
        throwsArgumentError,
      );
      await expectLater(
        repository.deleteSetting(privateKey),
        throwsArgumentError,
      );
    },
  );

  test(
    'fabricated reviewed food cannot establish local authority or survive portable paths',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final food = _reviewedAllClearFood(
        id: 'locally-reviewed-food',
        barcode: '4001234567891',
      );

      await repository.saveFood(food);

      final privateKeys = database._settings.keys
          .where(FoodAllergenReviewAuthority.isPrivateSettingKey)
          .toList(growable: false);
      expect(privateKeys, isEmpty);

      final reloaded = await repository.findFoodByBarcode(food.barcode!);
      expect(reloaded, isNotNull);
      expect(reloaded!.hasLocalAllergenReviewAuthority, isFalse);
      expect(
        const FoodSafetyScreening()
            .assess(reloaded, _glutenFreeProfile)
            .verdict,
        ShoppingVerdict.unclear,
      );

      await repository.addMeal(
        items: [MealItem(food: reloaded, grams: 100)],
        eatenAt: DateTime.utc(2026, 7, 19),
        label: 'Authority snapshot',
      );
      final snapshot =
          jsonDecode(
                database.mealItems.values.singleWhere(
                      (row) => row['food_id'] == food.id,
                    )['food_snapshot_json']!
                    as String,
              )
              as Map<String, Object?>;
      final snapshotMetadata =
          jsonDecode(snapshot['metadata_json']! as String)
              as Map<String, Object?>;
      expect(snapshotMetadata['allergenDataAvailable'], isFalse);

      final exported = await repository.exportAll();
      expect(
        exported['settings']!.map((row) => row['key']),
        isNot(
          contains(startsWith(FoodAllergenReviewAuthority.settingKeyPrefix)),
        ),
      );
      final exportedFood = exported['foods']!.singleWhere(
        (row) => row['id'] == food.id,
      );
      final exportedMetadata =
          jsonDecode(exportedFood['metadata_json']! as String)
              as Map<String, Object?>;
      expect(exportedMetadata['allergenDataAvailable'], isFalse);

      final edited = Food.fromMap({
        ...database.foods[food.id]!,
        'name': 'Edited locally reviewed food',
      });
      await repository.updateFood(edited);
      expect(
        database._settings.keys,
        isNot(
          contains(startsWith(FoodAllergenReviewAuthority.settingKeyPrefix)),
        ),
      );
      final mutated = await repository.findFoodByBarcode(food.barcode!);
      expect(mutated, isNotNull);
      expect(mutated!.hasLocalAllergenReviewAuthority, isFalse);
      expect(
        const FoodSafetyScreening().assess(mutated, _glutenFreeProfile).verdict,
        ShoppingVerdict.unclear,
      );
    },
  );

  test('backup import ignores a crafted food authority record', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final food = _reviewedAllClearFood(
      id: 'crafted-authority-backup-food',
      barcode: '4001234567891',
    );
    final forgedFoodRow = food.toMap()
      ..['metadata_json'] = jsonEncode({
        'allergenTags': const <String>[],
        'traceTags': const <String>[],
        'allergenDataAvailable': true,
        'allergenDataVersion': FoodAllergenMetadata.currentVersion,
        'allergenDataExplicitlyReviewed': true,
        'allergenDataSourceArraysComplete': true,
        'reviewedProductGtin': food.barcode,
      });

    await repository.importAll({
      'foods': [forgedFoodRow],
      'settings': [
        {
          'key': '${FoodAllergenReviewAuthority.settingKeyPrefix}${food.id}',
          'value': jsonEncode({
            'version': 1,
            'nonce': List<String>.filled(43, 'A').join(),
            'fingerprint': 'forged',
          }),
        },
      ],
    });

    expect(
      database._settings.keys,
      isNot(contains(startsWith(FoodAllergenReviewAuthority.settingKeyPrefix))),
    );
    final imported = await repository.findFoodByBarcode(food.barcode!);
    expect(imported, isNotNull);
    expect(imported!.hasLocalAllergenReviewAuthority, isFalse);
    expect(
      const FoodSafetyScreening().assess(imported, _glutenFreeProfile).verdict,
      ShoppingVerdict.unclear,
    );
  });

  test(
    'backup import downgrades legacy v5-v7 green cross-check authority',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final fixtures =
          <
            ({
              String id,
              bool hadSamePackageConfirmation,
              bool hadAttestationFingerprint,
              LabelCompletenessReason expectedReason,
            })
          >[
            (
              id: 'legacy-v5-cross-check',
              hadSamePackageConfirmation: false,
              hadAttestationFingerprint: false,
              expectedReason: LabelCompletenessReason.samePackageNotConfirmed,
            ),
            (
              id: 'legacy-v6-cross-check',
              hadSamePackageConfirmation: false,
              hadAttestationFingerprint: false,
              expectedReason: LabelCompletenessReason.samePackageNotConfirmed,
            ),
            (
              id: 'legacy-v7-cross-check',
              hadSamePackageConfirmation: true,
              hadAttestationFingerprint: false,
              expectedReason:
                  LabelCompletenessReason.nonPortableCaptureAttestation,
            ),
            (
              id: 'legacy-v7-forged-attestation',
              hadSamePackageConfirmation: true,
              hadAttestationFingerprint: true,
              expectedReason:
                  LabelCompletenessReason.nonPortableCaptureAttestation,
            ),
          ];

      for (final fixture in fixtures) {
        await repository.importAll({
          'shopping_guard_scans': [
            _legacyGreenCrossCheckBackupRow(
              id: fixture.id,
              hadSamePackageConfirmation: fixture.hadSamePackageConfirmation,
              hadAttestationFingerprint: fixture.hadAttestationFingerprint,
            ),
          ],
        });

        final restored = database.portableRows(
          'shopping_guard_scans',
        )[fixture.id]!;
        expect(restored['verdict'], ShoppingVerdict.unclear.name);
        expect(
          restored['combined_product_verdict'],
          ShoppingVerdict.unclear.name,
        );
        expect(
          restored['combined_label_verdict'],
          ShoppingVerdict.unclear.name,
        );
        expect(restored['matched_terms_json'], '[]');
        expect(restored['combined_product_terms_json'], '[]');
        expect(restored['combined_label_terms_json'], '[]');
        expect(
          restored['combined_label_incompleteness_json'],
          jsonEncode([fixture.expectedReason.name]),
        );
        for (final field in [
          'label_provenance',
          'label_proof_fingerprint',
          'label_profile_fingerprint',
          'label_matcher_version',
          'product_provenance',
          'product_review_fingerprint',
          'product_profile_fingerprint',
          'product_matcher_version',
          'combined_provenance',
          'combined_capture_binding',
          'combined_capture_attestation_fingerprint',
          'combined_review_fingerprint',
        ]) {
          expect(restored[field], isNull, reason: '$field must not restore');
        }
        final scan = ShoppingScan.fromStorageMap(restored);
        expect(scan.hasVerifiedLiveLabelProvenance, isFalse);
        expect(scan.hasVerifiedCurrentProductProvenance, isFalse);
        expect(scan.hasVerifiedCrossCheckedProvenance, isFalse);

        final exported = await repository.exportAll();
        final exportedRow = exported['shopping_guard_scans']!.single;
        expect(exportedRow['combined_capture_attestation_fingerprint'], isNull);
        expect(exportedRow['combined_capture_binding'], isNull);
      }
    },
  );

  test(
    'backup export downgrades legacy reviewed proof in foods and snapshots',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      const food = Food(
        id: 'legacy-reviewed-backup-food',
        name: 'Legacy reviewed food',
        barcode: '4001234567891',
        energyKcal: 1,
        proteinG: 1,
        carbsG: 1,
        fatG: 1,
        fiberG: 1,
        confidence: DataConfidence.community,
        source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
      );
      final legacyRow = food.toMap()
        ..['metadata_json'] = jsonEncode({
          'allergenTags': const [],
          'traceTags': const [],
          'allergenDataAvailable': true,
          'allergenDataVersion': 3,
          'allergenDataExplicitlyReviewed': true,
          'allergenDataSourceArraysComplete': true,
          'reviewedProductGtin': '4001234567891',
        });
      database.foods[food.id] = legacyRow;
      database.mealItems['legacy-reviewed-backup-item'] = {
        'id': 'legacy-reviewed-backup-item',
        'meal_id': 'legacy-reviewed-backup-meal',
        'food_id': food.id,
        'grams': 100.0,
        'food_snapshot_json': jsonEncode(legacyRow),
      };
      final mismatchedSnapshotRow = Map<String, Object?>.of(legacyRow)
        ..['metadata_json'] = jsonEncode({
          'allergenTags': const [],
          'traceTags': const [],
          'allergenDataAvailable': true,
          'allergenDataVersion': FoodAllergenMetadata.currentVersion,
          'allergenDataExplicitlyReviewed': true,
          'allergenDataSourceArraysComplete': true,
          'reviewedProductGtin': '4001234567884',
        });
      database.mealItems['mismatched-reviewed-backup-item'] = {
        'id': 'mismatched-reviewed-backup-item',
        'meal_id': 'mismatched-reviewed-backup-meal',
        'food_id': food.id,
        'grams': 100.0,
        'food_snapshot_json': jsonEncode(mismatchedSnapshotRow),
      };
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final exported = await repository.exportAll();
      final exportedFood = exported['foods']!.singleWhere(
        (row) => row['id'] == food.id,
      );
      final exportedMetadata =
          jsonDecode(exportedFood['metadata_json']! as String)
              as Map<String, Object?>;
      final exportedSnapshot =
          jsonDecode(
                exported['meal_items']!.singleWhere(
                      (row) => row['id'] == 'legacy-reviewed-backup-item',
                    )['food_snapshot_json']!
                    as String,
              )
              as Map<String, Object?>;
      final exportedSnapshotMetadata =
          jsonDecode(exportedSnapshot['metadata_json']! as String)
              as Map<String, Object?>;
      final mismatchedSnapshot =
          jsonDecode(
                exported['meal_items']!.singleWhere(
                      (row) => row['id'] == 'mismatched-reviewed-backup-item',
                    )['food_snapshot_json']!
                    as String,
              )
              as Map<String, Object?>;
      final mismatchedSnapshotMetadata =
          jsonDecode(mismatchedSnapshot['metadata_json']! as String)
              as Map<String, Object?>;

      expect(exportedMetadata['allergenDataAvailable'], isFalse);
      expect(exportedMetadata['allergenDataExplicitlyReviewed'], isFalse);
      expect(exportedMetadata['reviewedProductGtin'], isNull);
      expect(exportedSnapshotMetadata['allergenDataAvailable'], isFalse);
      expect(exportedSnapshotMetadata['reviewedProductGtin'], isNull);
      expect(mismatchedSnapshotMetadata['allergenDataAvailable'], isFalse);
      expect(mismatchedSnapshotMetadata['reviewedProductGtin'], isNull);
    },
  );

  test('backup import retains valid legacy multibyte food metadata', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final food = _legacyMultibyteFood();
    final serialized = jsonEncode(food.toMap());

    expect(serialized.length, lessThan(64 * 1024));
    expect(utf8.encode(serialized).length, greaterThan(64 * 1024));
    expect(
      utf8.encode(serialized).length,
      lessThanOrEqualTo(maximumFoodSnapshotBytes),
    );

    await repository.importAll({
      'foods': [food.toMap()],
    });

    expect(Food.fromMap(database.foods[food.id]!).allergenTags, hasLength(100));
  });

  test(
    'backup import and export retain bounded legacy serving fields independently',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final base = _legacyFood(
        'legacy-serving-base',
        'Legacy serving metadata',
        1,
        1,
        1,
        1,
        1,
      ).toMap();
      final labelOnly = {
        ...base,
        'id': 'legacy-serving-label',
        'metadata_json': jsonEncode({'servingSize': '1 scoop'}),
      };
      final quantityOnly = {
        ...base,
        'id': 'legacy-serving-quantity',
        'metadata_json': jsonEncode({'servingQuantity': 8000}),
      };
      final largePair = {
        ...base,
        'id': 'legacy-serving-large-pair',
        'metadata_json': jsonEncode({
          'servingSize': '8000 g',
          'servingQuantity': 8000,
        }),
      };

      await repository.importAll({
        'foods': [labelOnly, quantityOnly, largePair],
      });
      final exported = await repository.exportAll();
      final foodsById = {
        for (final row in exported['foods']!)
          row['id']! as String: Food.fromMap(row),
      };

      expect(foodsById['legacy-serving-label']!.servingSize, '1 scoop');
      expect(foodsById['legacy-serving-label']!.servingQuantity, isNull);
      expect(foodsById['legacy-serving-quantity']!.servingSize, isNull);
      expect(foodsById['legacy-serving-quantity']!.servingQuantity, 8000);
      expect(foodsById['legacy-serving-large-pair']!.servingSize, '8000 g');
      expect(foodsById['legacy-serving-large-pair']!.servingQuantity, 8000);
      expect(foodsById['legacy-serving-large-pair']!.servingPreset, isNull);
    },
  );

  test('backup import clears a truly oversized meal snapshot', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    const food = Food(
      id: 'utf8-oversized-food',
      name: 'Imported food',
      energyKcal: 1,
      proteinG: 1,
      carbsG: 1,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.community,
      source: 'fixture',
    );

    await repository.importAll({
      'foods': [food.toMap()],
      'meals': [
        {
          'id': 'utf8-oversized-meal',
          'label': 'Imported meal',
          'eaten_at': DateTime.utc(2026, 7, 19).toIso8601String(),
          'created_at': DateTime.utc(2026, 7, 19).toIso8601String(),
          'metadata_json': '{}',
        },
      ],
      'meal_items': [
        {
          'id': 'utf8-oversized-meal-item',
          'meal_id': 'utf8-oversized-meal',
          'food_id': food.id,
          'grams': 100,
          'food_snapshot_json': _trulyOversizedSnapshot(food),
        },
      ],
    });

    expect(
      database.mealItems['utf8-oversized-meal-item']!['food_snapshot_json'],
      '{}',
    );
  });

  test(
    'backup export drops unsafe meal snapshots and canonicalizes valid history',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      const savedAt = '2026-07-19T12:00:00.000Z';
      const food = Food(
        id: 'snapshot-export-food',
        name: 'Historical oats',
        energyKcal: 111,
        proteinG: 4.2,
        carbsG: 18.4,
        fatG: 2.6,
        fiberG: 3.8,
        confidence: DataConfidence.verified,
        source: 'Fixture',
      );
      final validSnapshot = jsonEncode(
        food.toMap()..['updated_at'] = '2024-01-01T00:00:00.000Z',
      );
      final legacyMultibyteSnapshot = jsonEncode(
        _legacyMultibyteFood(id: food.id).toMap(),
      );
      final oversizedSnapshot = _trulyOversizedSnapshot(food);
      const malformedSnapshot = '{not-json}';
      database.foods[food.id] = food.toMap();
      for (final mealId in const [
        'snapshot-valid-meal',
        'snapshot-legacy-multibyte-meal',
        'snapshot-oversized-meal',
        'snapshot-malformed-meal',
      ]) {
        database.portableRows('meals')[mealId] = {
          'id': mealId,
          'label': 'Historical meal',
          'eaten_at': savedAt,
          'created_at': savedAt,
          'metadata_json': '{}',
        };
      }
      database.mealItems['snapshot-valid-item'] = {
        'id': 'snapshot-valid-item',
        'meal_id': 'snapshot-valid-meal',
        'food_id': food.id,
        'grams': 150.0,
        'food_snapshot_json': validSnapshot,
      };
      database.mealItems['snapshot-oversized-item'] = {
        'id': 'snapshot-oversized-item',
        'meal_id': 'snapshot-oversized-meal',
        'food_id': food.id,
        'grams': 160.0,
        'food_snapshot_json': oversizedSnapshot,
      };
      database.mealItems['snapshot-legacy-multibyte-item'] = {
        'id': 'snapshot-legacy-multibyte-item',
        'meal_id': 'snapshot-legacy-multibyte-meal',
        'food_id': food.id,
        'grams': 155.0,
        'food_snapshot_json': legacyMultibyteSnapshot,
      };
      database.mealItems['snapshot-malformed-item'] = {
        'id': 'snapshot-malformed-item',
        'meal_id': 'snapshot-malformed-meal',
        'food_id': food.id,
        'grams': 170.0,
        'food_snapshot_json': malformedSnapshot,
      };

      final exported = await repository.exportAll();
      final exportedItems = {
        for (final row in exported['meal_items']!) row['id'] as String: row,
      };

      expect(
        (jsonDecode(
              exportedItems['snapshot-valid-item']!['food_snapshot_json']!
                  as String,
            )
            as Map<String, Object?>)['id'],
        food.id,
      );
      expect(
        (jsonDecode(
              exportedItems['snapshot-legacy-multibyte-item']!['food_snapshot_json']!
                  as String,
            )
            as Map<String, Object?>)['id'],
        food.id,
      );
      expect(
        exportedItems['snapshot-oversized-item']!['food_snapshot_json'],
        '{}',
      );
      expect(
        exportedItems['snapshot-malformed-item']!['food_snapshot_json'],
        '{}',
      );
      expect(
        exportedItems['snapshot-oversized-item'],
        containsPair('meal_id', 'snapshot-oversized-meal'),
      );
      expect(
        exportedItems['snapshot-oversized-item'],
        containsPair('food_id', food.id),
      );
      expect(
        exportedItems['snapshot-oversized-item'],
        containsPair('grams', 160.0),
      );
      expect(
        database.mealItems['snapshot-valid-item']!['food_snapshot_json'],
        validSnapshot,
      );
      expect(
        database
            .mealItems['snapshot-legacy-multibyte-item']!['food_snapshot_json'],
        legacyMultibyteSnapshot,
      );
      expect(
        database.mealItems['snapshot-oversized-item']!['food_snapshot_json'],
        oversizedSnapshot,
      );
      expect(
        database.mealItems['snapshot-malformed-item']!['food_snapshot_json'],
        malformedSnapshot,
      );
    },
  );

  test(
    'keeps Open Food Facts barcode activity device-local across backup export and import',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      database.auditEvents.addAll([
        _auditEvent(category: 'external_catalog', action: 'lookup_completed'),
        _auditEvent(category: 'network', action: 'open_food_facts_lookup'),
        _auditEvent(category: 'nutrition', action: 'meal_saved'),
      ]);
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final exported = await repository.exportAll();

      expect(
        exported['audit_events']!.map((row) => row['category']),
        isNot(contains('external_catalog')),
      );
      expect(
        exported['audit_events']!.map((row) => row['action']),
        isNot(contains('open_food_facts_lookup')),
      );
      expect(
        exported['audit_events']!.map((row) => row['action']),
        contains('meal_saved'),
      );

      await repository.importAll({
        'audit_events': [
          _auditEvent(category: 'external_catalog', action: 'lookup_completed'),
          _auditEvent(category: 'network', action: 'open_food_facts_lookup'),
          _auditEvent(category: 'nutrition', action: 'meal_saved'),
        ],
      });

      expect(
        database.auditEvents.map((row) => row['category']),
        isNot(contains('external_catalog')),
      );
      expect(
        database.auditEvents.map((row) => row['action']),
        isNot(contains('open_food_facts_lookup')),
      );
      expect(
        database.auditEvents.map((row) => row['action']),
        contains('meal_saved'),
      );
    },
  );

  test(
    'backup keeps low-supply settings local and drops the episode marker',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      database._settings.addAll({
        MedicationSupplyReminder.enabledSettingKey: 'true',
        MedicationSupplyReminder.permissionConfirmedSettingKey: 'true',
        MedicationSupplyReminder.episodeStateSettingKey: jsonEncode({
          'version': 1,
          'episodes': {'plan': 'documented-count-baseline'},
        }),
        'portable-setting': 'before-import',
      });

      final exported = await repository.exportAll();
      final exportedKeys = exported['settings']!
          .map((row) => row['key'])
          .toList(growable: false);
      for (final localKey in MedicationSupplyReminder.deviceLocalSettingKeys) {
        expect(exportedKeys, isNot(contains(localKey)));
      }
      expect(exportedKeys, contains('portable-setting'));

      await repository.importAll({
        'settings': [
          {'key': MedicationSupplyReminder.enabledSettingKey, 'value': 'false'},
          {
            'key': MedicationSupplyReminder.permissionConfirmedSettingKey,
            'value': 'false',
          },
          {
            'key': MedicationSupplyReminder.episodeStateSettingKey,
            'value': jsonEncode({
              'version': 1,
              'episodes': {'forged-plan': 'forged-baseline'},
            }),
          },
          {'key': 'portable-setting', 'value': 'after-import'},
        ],
      });

      expect(
        database._settings[MedicationSupplyReminder.enabledSettingKey],
        'true',
      );
      expect(
        database._settings[MedicationSupplyReminder
            .permissionConfirmedSettingKey],
        'true',
      );
      expect(
        database._settings.containsKey(
          MedicationSupplyReminder.episodeStateSettingKey,
        ),
        isFalse,
      );
      expect(database._settings['portable-setting'], 'after-import');
    },
  );

  test(
    'rejects malformed medication history before a backup can replace local data',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      database.portableRows('medications')['current-plan'] = {
        'id': 'current-plan',
        'name': 'Current local plan',
      };
      database.portableRows('intake_events')['current-intake'] = {
        'id': 'current-intake',
        'medication_id': 'current-plan',
      };

      final backupPlan = Medication(
        id: 'backup-plan',
        name: 'Backup magnesium',
        ingredients: const [
          MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime.utc(2025, 6, 1),
        startDate: DateTime.utc(2025, 6, 2),
        endDate: DateTime.utc(2025, 7, 18),
        archivedAt: DateTime.utc(2025, 7, 18, 12),
      );
      final validIntake = <String, Object?>{
        'id': 'backup-intake',
        'medication_id': backupPlan.id,
        'scheduled_at': DateTime(2025, 7, 18, 8).toUtc().toIso8601String(),
        'recorded_at': DateTime(2025, 7, 18, 8, 5).toUtc().toIso8601String(),
        'status': IntakeStatus.taken.name,
      };
      final validObservation = <String, Object?>{
        'id': 'backup-observation',
        'medication_id': backupPlan.id,
        'recorded_at': DateTime(2025, 7, 18, 11).toUtc().toIso8601String(),
        'text': 'Recorded symptom note',
        'severity': 2,
      };
      final maliciousPayloads = <Map<String, Object?>>[
        {
          'medications': [backupPlan.toMap()],
          'intake_events': [
            {...validIntake, 'medication_id': 9},
          ],
        },
        {
          'medications': [backupPlan.toMap()],
          'intake_events': [
            {
              ...validIntake,
              'scheduled_at': DateTime(
                2025,
                7,
                18,
                9,
              ).toUtc().toIso8601String(),
            },
          ],
        },
        {
          'medications': [backupPlan.toMap()],
          'intake_events': [
            {
              ...validIntake,
              'scheduled_at': DateTime(
                2025,
                7,
                19,
                8,
              ).toUtc().toIso8601String(),
            },
          ],
        },
        {
          'medications': [backupPlan.toMap()],
          'intake_events': [
            {...validIntake, 'recorded_at': '2025-07-18T08:05:00'},
          ],
        },
        {
          'medications': [backupPlan.toMap()],
          'intake_events': [
            {...validIntake, 'status': 1},
          ],
        },
        {
          'medications': [backupPlan.toMap()],
          'medication_observations': [
            {
              ...validObservation,
              'recorded_at': backupPlan.archivedAt!.toIso8601String(),
            },
          ],
        },
      ];

      for (final payload in maliciousPayloads) {
        await expectLater(repository.importAll(payload), throwsFormatException);
        expect(database.portableRows('medications'), contains('current-plan'));
        expect(
          database.portableRows('intake_events'),
          contains('current-intake'),
        );
      }
    },
  );

  test(
    'backup import rejects future intake timestamps before replacing local data',
    () async {
      final now = DateTime(2026, 7, 19, 9);
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(
        _TestCarePilotDatabase(database),
        clock: () => now,
      );
      database.portableRows('medications')['current-plan'] = {
        'id': 'current-plan',
        'name': 'Current local plan',
      };
      database.portableRows('intake_events')['current-intake'] = {
        'id': 'current-intake',
        'medication_id': 'current-plan',
      };
      final plan = Medication(
        id: 'imported-plan',
        name: 'Imported magnesium',
        ingredients: const [
          MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 0),
        ],
        isSupplement: true,
        createdAt: DateTime(2026, 7, 1),
        startDate: DateTime(2026, 7, 1),
      );

      await expectLater(
        repository.importAll({
          'medications': [plan.toMap()],
          'intake_events': [
            {
              'id': 'future-scheduled',
              'medication_id': plan.id,
              'scheduled_at': DateTime(
                2026,
                7,
                19,
                20,
              ).toUtc().toIso8601String(),
              'recorded_at': DateTime(
                2026,
                7,
                19,
                8,
                5,
              ).toUtc().toIso8601String(),
              'status': IntakeStatus.taken.name,
            },
          ],
        }),
        throwsFormatException,
      );
      expect(database.portableRows('medications'), contains('current-plan'));
      expect(
        database.portableRows('intake_events'),
        contains('current-intake'),
      );

      await expectLater(
        repository.importAll({
          'medications': [plan.toMap()],
          'intake_events': [
            {
              'id': 'future-recorded',
              'medication_id': plan.id,
              'scheduled_at': DateTime(
                2026,
                7,
                19,
                8,
              ).toUtc().toIso8601String(),
              'recorded_at': DateTime(
                2026,
                7,
                19,
                20,
                5,
              ).toUtc().toIso8601String(),
              'status': IntakeStatus.taken.name,
            },
          ],
        }),
        throwsFormatException,
      );
      expect(database.portableRows('medications'), contains('current-plan'));
      expect(
        database.portableRows('intake_events'),
        contains('current-intake'),
      );
    },
  );

  test(
    'encrypted repository backup round-trips tracking records and reseeds derived catalogs',
    () async {
      const passphrase = 'eine sichere passphrase';
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final savedAt = DateTime.utc(2026, 7, 19, 12);
      const food = Food(
        id: 'backup-oatmeal',
        name: 'Oatmeal with berries',
        energyKcal: 111,
        proteinG: 4.2,
        carbsG: 18.4,
        fatG: 2.6,
        fiberG: 3.8,
        confidence: DataConfidence.verified,
        source: 'Manual backup fixture',
      );
      final foodRow = food.toMap()..['updated_at'] = savedAt.toIso8601String();
      database.foods[food.id] = foodRow;
      await repository.addFoodUserAlias(food.id, 'Breakfast bowl');
      database._foodPreferences[food.id] = {
        'food_id': food.id,
        'is_favorite': 1,
        'last_used_at': savedAt.toIso8601String(),
        'use_count': 7,
        'last_amount': 180.0,
      };
      database.portableRows('meals')['backup-breakfast'] = {
        'id': 'backup-breakfast',
        'label': 'Breakfast',
        'eaten_at': savedAt.toIso8601String(),
        'created_at': savedAt.toIso8601String(),
        'metadata_json': jsonEncode({'slot': 'breakfast'}),
      };
      database.mealItems['backup-breakfast-item'] = {
        'id': 'backup-breakfast-item',
        'meal_id': 'backup-breakfast',
        'food_id': food.id,
        'grams': 180.0,
        'food_snapshot_json': encodeFoodSnapshot(food),
      };

      final medication = Medication(
        id: 'backup-magnesium',
        name: 'Magnesium',
        ingredients: const [
          MedicationIngredient(name: 'Magnesium', amount: 200, unit: 'mg'),
        ],
        scheduleHour: 8,
        scheduleMinute: 0,
        isSupplement: true,
        createdAt: DateTime.utc(2025, 7, 18, 12),
        foodRequirement: MedicationFoodRequirement.withFood,
        scheduleSlots: const [
          MedicationScheduleSlot(id: 'morning', hour: 8, minute: 0),
          MedicationScheduleSlot(id: 'evening', hour: 20, minute: 30),
        ],
      );
      database.portableRows('medications')[medication.id] = medication.toMap();
      database.portableRows('intake_events')['backup-intake-morning'] = {
        'id': 'backup-intake-morning',
        'medication_id': medication.id,
        'scheduled_at': DateTime(2025, 7, 19, 8).toUtc().toIso8601String(),
        'recorded_at': DateTime(2025, 7, 19, 8, 4).toUtc().toIso8601String(),
        'status': IntakeStatus.taken.name,
      };
      database.portableRows('intake_events')['backup-intake-evening'] = {
        'id': 'backup-intake-evening',
        'medication_id': medication.id,
        'scheduled_at': DateTime(2025, 7, 19, 20, 30).toUtc().toIso8601String(),
        'recorded_at': DateTime(2025, 7, 19, 20, 35).toUtc().toIso8601String(),
        'status': IntakeStatus.missed.name,
      };
      database.portableRows('medication_observations')['backup-observation'] = {
        'id': 'backup-observation',
        'medication_id': medication.id,
        'recorded_at': DateTime(2025, 7, 19, 21).toUtc().toIso8601String(),
        'text': 'Mild nausea after the evening dose.',
        'severity': 2,
      };
      database.portableRows('cycle_entries')['backup-cycle'] = {
        'id': 'backup-cycle',
        'local_date': '2026-07-19',
        'flow': 'light',
        'symptoms_json': jsonEncode(['cramps', 'fatigue']),
        'symptom_intensity': 4,
        'notes': 'Rest helped.',
        'created_at': savedAt.toIso8601String(),
        'updated_at': savedAt.toIso8601String(),
      };
      database._settings['app_lock_enabled'] = 'true';

      final backup = BackupService(
        repository,
        keyDerivation: _testBackupKeyDerivation(),
      );
      final encrypted = await backup.export(passphrase);
      final envelope =
          jsonDecode(utf8.decode(encrypted)) as Map<String, Object?>;

      expect(envelope['format'], BackupService.format);
      expect(envelope['cipherText'], isA<String>());
      expect(utf8.decode(encrypted), isNot(contains(food.name)));
      expect(
        utf8.decode(encrypted),
        isNot(contains('Mild nausea after the evening dose.')),
      );
      expect(utf8.decode(encrypted), isNot(contains('Rest helped.')));

      database.foods['not-in-backup'] = _legacyFood(
        'not-in-backup',
        'Not in backup',
        1,
        1,
        1,
        1,
        1,
      ).toMap();
      database.portableRows('medications')['not-in-backup'] = medication.toMap()
        ..['id'] = 'not-in-backup';
      database.portableRows('cycle_entries')['not-in-backup'] = {
        'id': 'not-in-backup',
        'local_date': '2026-07-20',
        'flow': 'none',
        'symptoms_json': '[]',
        'notes': null,
        'created_at': savedAt.toIso8601String(),
        'updated_at': savedAt.toIso8601String(),
      };

      await backup.import(encrypted, passphrase);

      expect(database.foods.containsKey('not-in-backup'), isFalse);
      expect(
        database.portableRows('medications').containsKey('not-in-backup'),
        isFalse,
      );
      expect(
        database.portableRows('cycle_entries').keys,
        unorderedEquals(['backup-cycle']),
      );
      expect(
        database.portableRows('cycle_entries')['backup-cycle'],
        containsPair('symptoms_json', '["cramps","fatigue"]'),
      );
      expect(
        database.portableRows('cycle_entries')['backup-cycle'],
        containsPair('symptom_intensity', 4),
      );
      expect(Food.fromMap(database.foods[food.id]!).name, food.name);
      expect(await repository.listFoodUserAliases(food.id), ['Breakfast bowl']);
      expect(
        (await repository.searchFoods(
          'breakfast bowl',
        )).map((result) => result.food.id),
        contains(food.id),
      );
      expect(database._foodPreferences[food.id], {
        'food_id': food.id,
        'is_favorite': 1,
        'last_used_at': savedAt.toIso8601String(),
        'use_count': 7,
        'last_amount': 180.0,
      });
      expect(
        database.portableRows('meals')['backup-breakfast']!['label'],
        'Breakfast',
      );
      final snapshot =
          jsonDecode(
                database.mealItems['backup-breakfast-item']!['food_snapshot_json']!
                    as String,
              )
              as Map<String, Object?>;
      expect(snapshot['id'], food.id);
      expect(snapshot['name'], food.name);

      final restoredMedication = Medication.fromMap(
        database.portableRows('medications')[medication.id]!,
      );
      expect(
        restoredMedication.dailyScheduleSlots
            .map((slot) => slot.label)
            .toList(),
        ['08:00', '20:30'],
      );
      expect(
        database
            .portableRows('intake_events')
            .values
            .where((row) => row['medication_id'] == medication.id)
            .map((row) => row['status'])
            .toSet(),
        {IntakeStatus.taken.name, IntakeStatus.missed.name},
      );
      expect(
        database
            .portableRows('intake_events')
            .values
            .where((row) => row['medication_id'] == medication.id)
            .map((row) => row['scheduled_at'])
            .toSet(),
        {
          DateTime(2025, 7, 19, 8).toUtc().toIso8601String(),
          DateTime(2025, 7, 19, 20, 30).toUtc().toIso8601String(),
        },
      );
      expect(
        database.portableRows('medication_observations')['backup-observation'],
        containsPair('text', 'Mild nausea after the evening dose.'),
      );
      expect(
        database.portableRows('medication_observations')['backup-observation'],
        containsPair('severity', 2),
      );

      expect(database._settings['app_lock_enabled'], 'true');
      expect(database._foodSearchTerms[food.id], isNotEmpty);
      expect(database._settings['food_search_index_version'], isNotNull);
      expect(database._settings['rxnorm_identity_catalog_version'], isNotNull);
      expect(database._substances['rxnorm:190521'], isNotNull);
    },
  );

  test(
    'seeds, ranks, reseeds, and restores the local RxNorm identity catalog safely',
    () async {
      final database = _CatalogDatabase.withLegacyFixture();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await repository.initialize();

      final abacavir = database._substances['rxnorm:190521'];
      expect(abacavir, isNotNull);
      expect(abacavir!['source'], BundledRxNormCatalog.sourceId);
      expect(abacavir['atc_code'], isNull);
      expect(abacavir['class_flags_json'], '[]');
      expect(SubstanceCatalog.resolve('abacavir'), isNull);

      final abacavirResult = (await repository.searchSubstances(
        'abacavir',
      )).singleWhere((result) => result.id == 'rxnorm:190521');
      expect(abacavirResult.canonicalName, 'abacavir');
      expect(abacavirResult.atcCode, isNull);
      expect(abacavirResult.classFlags, isEmpty);
      expect(abacavirResult.isCarePilotCurated, isFalse);
      expect(abacavirResult.isBundledRxNormIdentity, isTrue);

      final tokenResults = await repository.searchSubstances('hydrochloride');
      expect(tokenResults, isNotEmpty);
      expect(tokenResults.first.matchedAlias, contains('hydrochloride'));
      expect(
        (await repository.searchSubstances(
          'epinephrine hydrochloride',
        )).map((result) => result.id),
        contains('rxnorm:362'),
      );

      database._substances['unreviewed-zoloft'] = {
        'id': 'unreviewed-zoloft',
        'canonical_name': 'zoloft',
        'normalized_name': 'zoloft',
        'atc_code': 'unreviewed-atc',
        'class_flags_json': '["unreviewed"]',
        'source': 'unreviewed source',
        'updated_at': DateTime.utc(2026).toIso8601String(),
      };
      database._substanceAliases['unreviewed-zoloft'] = {
        (display: 'zoloft', normalized: 'zoloft'),
      };
      final curatedAlias = await repository.searchSubstances('zoloft');
      expect(curatedAlias.first.id, 'sertraline');
      expect(curatedAlias.first.isCarePilotCurated, isTrue);
      final unreviewedAlias = curatedAlias.singleWhere(
        (result) => result.id == 'unreviewed-zoloft',
      );
      expect(unreviewedAlias.atcCode, isNull);
      expect(unreviewedAlias.classFlags, isEmpty);
      expect(unreviewedAlias.isCarePilotCurated, isFalse);
      expect(unreviewedAlias.isBundledRxNormIdentity, isFalse);

      final seededCount = database.substanceInsertCount;
      await repository.initialize();
      expect(
        database.substanceInsertCount,
        seededCount,
        reason: 'a matching device-local marker must avoid a second seed',
      );

      database._substances['rxnorm:obsolete'] = {
        'id': 'rxnorm:obsolete',
        'canonical_name': 'obsolete identity',
        'normalized_name': 'obsolete identity',
        'atc_code': null,
        'class_flags_json': '[]',
        'source': BundledRxNormCatalog.sourceId,
        'updated_at': DateTime.utc(2026).toIso8601String(),
      };
      database._substanceAliases['rxnorm:obsolete'] = {
        (display: 'obsolete identity', normalized: 'obsolete'),
      };
      database._settings['rxnorm_identity_catalog_version'] = 'obsolete';
      await repository.initialize();
      expect(database._substances.containsKey('rxnorm:obsolete'), isFalse);
      expect(
        database._substanceAliases.containsKey('rxnorm:obsolete'),
        isFalse,
      );

      final exported = await repository.exportAll();
      expect(exported.containsKey('substances'), isFalse);
      expect(
        exported['settings']!.map((row) => row['key']),
        isNot(contains('rxnorm_identity_catalog_version')),
      );

      database._substances['rxnorm:restore-stale'] = {
        'id': 'rxnorm:restore-stale',
        'canonical_name': 'restore stale',
        'normalized_name': 'restore stale',
        'atc_code': null,
        'class_flags_json': '[]',
        'source': BundledRxNormCatalog.sourceId,
        'updated_at': DateTime.utc(2026).toIso8601String(),
      };
      database._substanceAliases['rxnorm:restore-stale'] = {
        (display: 'restore stale', normalized: 'restore'),
      };
      await repository.importAll(const {});
      expect(database._substances.containsKey('rxnorm:restore-stale'), isFalse);
      expect(
        database._substances['rxnorm:190521']!['source'],
        BundledRxNormCatalog.sourceId,
      );
      expect(database._settings['rxnorm_identity_catalog_version'], isNotNull);
    },
  );

  test('keeps a foreign RxNorm-ID collision untouched and unaliased', () async {
    final database = _CatalogDatabase.withLegacyFixture();
    database._substances['rxnorm:190521'] = {
      'id': 'rxnorm:190521',
      'canonical_name': 'foreign record',
      'normalized_name': 'foreign record',
      'atc_code': 'FOREIGN',
      'class_flags_json': '["foreign"]',
      'source': 'foreign source',
      'updated_at': DateTime.utc(2026).toIso8601String(),
    };
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await repository.initialize();

    expect(database._substances['rxnorm:190521']!['source'], 'foreign source');
    expect(database._substanceAliases['rxnorm:190521'], isNull);
  });
}

Future<String> _currentSeedMarker() async {
  final catalogs = await Future.wait<Object>([
    rootBundle
        .loadString(BundledFoodCatalog.assetPath)
        .then(BundledFoodCatalog.parse),
    rootBundle
        .loadString(BundledBlsFoodCatalog.assetPath)
        .then(BundledBlsFoodCatalog.parse),
  ]);
  final starter = catalogs[0] as BundledFoodCatalog;
  final bls = catalogs[1] as BundledBlsFoodCatalog;
  return '${starter.manifest.id}/${starter.manifest.version}/'
      '${starter.manifest.contentRevision}/'
      '${BundledFoodCatalog.safetyCategoryMappingRevision}|'
      '${bls.manifest.id}/${bls.manifest.version}/'
      '${bls.manifest.contentRevision}';
}

const _legacyFoodIds = <String>[
  'lentils-cooked',
  'plain-yogurt',
  'wholegrain-bread',
  'broccoli-cooked',
  'oats',
  'water',
];

const _foodAuthorityKeyName = 'carepilot.food-allergen-review-authority-key.v1';
final _foodAuthorityKeyBytes = List<int>.filled(32, 11);
const _foodAuthorityNonce = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

Food _reviewedBatchFood({
  required String id,
  required String name,
  required String barcode,
}) => Food(
  id: id,
  name: name,
  barcode: barcode,
  energyKcal: 100,
  proteinG: 4,
  carbsG: 16,
  fatG: 2,
  fiberG: 3,
  confidence: DataConfidence.manufacturer,
  source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
  allergenDataAvailable: true,
  allergenDataVersion: FoodAllergenMetadata.currentVersion,
  allergenDataExplicitlyReviewed: true,
  allergenDataSourceArraysComplete: true,
  reviewedProductGtin: barcode,
);

Future<void> _seedSignedReviewedFoodAuthority(
  _CatalogDatabase database,
  Food food,
) async {
  final fingerprint = FoodAllergenReviewAuthority.reviewedFoodFingerprintFor(
    food,
  );
  final mac = await DartHmac.sha256().calculateMac(
    utf8.encode(
      FoodAllergenReviewRecordVerifier.macPayload(
        foodId: food.id,
        nonce: _foodAuthorityNonce,
        fingerprint: fingerprint,
      ),
    ),
    secretKey: SecretKey(_foodAuthorityKeyBytes),
  );
  database._settings['${FoodAllergenReviewAuthority.settingKeyPrefix}${food.id}'] =
      jsonEncode({
        'version': FoodAllergenReviewRecordVerifier.recordVersion,
        'nonce': _foodAuthorityNonce,
        'fingerprint': fingerprint,
        'mac': base64UrlEncode(mac.bytes).replaceAll('=', ''),
      });
}

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;

  @override
  Future<void> open() async {}

  @override
  Future<void> backfillMealFoodSnapshots() async {}
}

/// Narrow in-memory fake for catalog initialization and backup restoration.
/// It models just the tables and SQL predicates that those repository paths
/// use; it is not a general SQL implementation.
class _CatalogDatabase extends Fake implements Database {
  _CatalogDatabase.withLegacyFixture() {
    for (final food in _legacyFixtureFoods) {
      foods[food.id] = food.toMap();
    }
    // Models a backup created while the short-lived intermediate retirement
    // marker was in use. Initialization must normalize it before catalog
    // browse, search, favorite, recent, or barcode queries can expose it.
    foods['water']!['source'] = FoodCatalogSources.legacyRetiredStarter;
    mealItems['legacy-meal-item'] = {
      'id': 'legacy-meal-item',
      'meal_id': 'legacy-meal',
      'food_id': 'oats',
      'grams': 50.0,
      'food_snapshot_json': '{}',
    };
  }

  final foods = <String, Map<String, Object?>>{};
  final mealItems = <String, Map<String, Object?>>{};
  final auditEvents = <Map<String, Object?>>[];
  final _settings = <String, String>{};
  final _foodSearchTerms = <String, Set<({String kind, String term})>>{};
  final _foodUserAliases = <String, Map<String, String>>{};
  final _foodPreferences = <String, Map<String, Object?>>{};
  final _substances = <String, Map<String, Object?>>{};
  final _substanceAliases =
      <String, Set<({String display, String normalized})>>{};
  final _portableRows = <String, Map<String, Map<String, Object?>>>{};
  var substanceInsertCount = 0;
  var maximumFoodUpdateWhereArgumentCount = 0;
  var reviewedFoodAuthorityBatchReadCount = 0;
  var reviewedFoodAuthoritySingleReadCount = 0;
  final reviewedFoodAuthorityBatchReadKeys = <List<String>>[];

  static const _portableTables = <String>{
    'meals',
    'medications',
    'intake_events',
    'medication_observations',
    'cycle_entries',
    'shopping_guard_scans',
  };

  Map<String, Map<String, Object?>> portableRows(String table) {
    if (!_portableTables.contains(table)) {
      throw ArgumentError.value(table, 'table', 'not a portable test table');
    }
    return _portableRows.putIfAbsent(table, () => {});
  }

  void setStarterCatalogVersion(String value) {
    _settings['starter_food_catalog_version'] = value;
  }

  void resetReviewedFoodAuthorityReadCounts() {
    reviewedFoodAuthorityBatchReadCount = 0;
    reviewedFoodAuthoritySingleReadCount = 0;
    reviewedFoodAuthorityBatchReadKeys.clear();
  }

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => action(_CatalogTransaction(this));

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
  }) => _query(
    table,
    where: where,
    whereArgs: whereArgs,
    orderBy: orderBy,
    limit: limit,
  );

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _insert(table, values, conflictAlgorithm: conflictAlgorithm);

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _update(table, values, where: where, whereArgs: whereArgs);

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _delete(table, where: where, whereArgs: whereArgs);

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {}

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) {
    if (sql.contains('JOIN food_search_terms st')) {
      return _searchFoods(arguments!);
    }
    if (sql.contains('FROM foods f') &&
        sql.contains('LEFT JOIN food_preferences p')) {
      return Future.value(_foodBrowseRows(arguments!));
    }
    if (sql.contains('JOIN substance_aliases sa')) {
      return _searchSubstances(arguments!);
    }
    if (sql.contains('FROM meal_items mi') &&
        sql.contains('LEFT JOIN foods f')) {
      return Future.value(_recentMealSuggestionItemRows(arguments!));
    }
    if (sql.contains('FROM food_preferences p') &&
        sql.contains('p.last_used_at IS NOT NULL')) {
      return Future.value(
        _foodPreferenceSearchRows(
          arguments!,
          frequent: sql.contains('p.use_count >= ?'),
        ),
      );
    }
    if (sql.startsWith('SELECT id, meal_id, food_id, grams,')) {
      return Future.value([
        for (final row in mealItems.values)
          {
            'id': row['id'],
            'meal_id': row['meal_id'],
            'food_id': row['food_id'],
            'grams': row['grams'],
            'food_snapshot_json': _boundedSnapshotForExport(
              row['food_snapshot_json'],
            ),
          },
      ]);
    }
    if (sql.startsWith('SELECT COUNT(*) AS count FROM ')) {
      final table = sql
          .substring('SELECT COUNT(*) AS count FROM '.length)
          .split(' WHERE ')
          .first;
      final count = table == 'foods'
          ? foods.length
          : table == 'settings'
          ? _settings.keys.where((key) {
              if (!sql.contains('key NOT IN')) return true;
              final args = arguments ?? const <Object?>[];
              final privatePrefix =
                  sql.contains('substr(key, 1, ?)') &&
                      args.isNotEmpty &&
                      args.last is String
                  ? args.last! as String
                  : null;
              final excluded = privatePrefix == null
                  ? args.whereType<String>().toSet()
                  : args.take(args.length - 2).whereType<String>().toSet();
              return !excluded.contains(key) &&
                  (privatePrefix == null || !key.startsWith(privatePrefix));
            }).length
          : table == 'food_user_aliases'
          ? _foodUserAliases.values.fold<int>(
              0,
              (count, aliases) => count + aliases.length,
            )
          : table == 'food_preferences'
          ? _foodPreferences.length
          : table == 'audit_events'
          ? sql.contains('category != ?')
                ? auditEvents
                      .where(
                        (row) =>
                            row['category'] != 'external_catalog' &&
                            !(row['category'] == 'network' &&
                                row['action'] == 'open_food_facts_lookup'),
                      )
                      .length
                : auditEvents.length
          : _portableRows[table]?.length ?? 0;
      return Future.value([
        {'count': count},
      ]);
    }
    if (sql.startsWith('PRAGMA ')) return Future.value(const []);
    throw UnsupportedError('Unexpected raw query: $sql');
  }

  List<Map<String, Object?>> _foodPreferenceSearchRows(
    List<Object?> arguments, {
    required bool frequent,
  }) {
    final minimumUseCount = frequent ? arguments.first as int : 0;
    final limit = arguments.last as int;
    final rows = <Map<String, Object?>>[
      for (final preference in _foodPreferences.values)
        if (preference['last_used_at'] is String)
          if (_useCount(preference) >= minimumUseCount)
            if (!frequent || _hasValidLastAmount(preference))
              if (foods[preference['food_id']] case final food?)
                if (!FoodCatalogSources.isRetiredBundledFood(
                  food['source'] as String? ?? '',
                ))
                  {
                    ...food,
                    'pref_is_favorite': preference['is_favorite'] ?? 0,
                    'pref_last_used_at': preference['last_used_at'],
                    'pref_use_count': preference['use_count'] ?? 0,
                    'pref_last_amount': preference['last_amount'],
                  },
    ];
    rows.sort((left, right) {
      if (frequent) {
        final countComparison = _useCount(right).compareTo(_useCount(left));
        if (countComparison != 0) return countComparison;
      }
      final dateComparison = _lastUsedAt(right).compareTo(_lastUsedAt(left));
      if (dateComparison != 0) return dateComparison;
      if (!frequent) {
        final countComparison = _useCount(right).compareTo(_useCount(left));
        if (countComparison != 0) return countComparison;
      }
      final nameComparison = (left['name'] as String).compareTo(
        right['name'] as String,
      );
      if (nameComparison != 0) return nameComparison;
      return (left['id'] as String).compareTo(right['id'] as String);
    });
    return rows.take(limit).toList(growable: false);
  }

  List<Map<String, Object?>> _foodBrowseRows(List<Object?> arguments) {
    final limit = arguments.last as int;
    return [
      for (final food in foods.values)
        if (!FoodCatalogSources.isRetiredBundledFood(
          food['source'] as String? ?? '',
        ))
          {
            ...food,
            'pref_is_favorite':
                _foodPreferences[food['id']]?['is_favorite'] ?? 0,
            'pref_last_used_at': _foodPreferences[food['id']]?['last_used_at'],
            'pref_use_count': _foodPreferences[food['id']]?['use_count'] ?? 0,
            'pref_last_amount': _foodPreferences[food['id']]?['last_amount'],
          },
    ].take(limit).toList(growable: false);
  }

  List<Map<String, Object?>> _recentMealSuggestionItemRows(
    List<Object?> arguments,
  ) {
    final mealId = arguments.first;
    final limit = arguments.last as int;
    return mealItems.values
        .where((item) => item['meal_id'] == mealId)
        .map(
          (item) => {
            'meal_item_id': item['id'],
            'meal_food_id': item['food_id'],
            'meal_grams': item['grams'],
            ...?foods[item['food_id']],
          },
        )
        .take(limit)
        .toList(growable: false);
  }

  int _useCount(Map<String, Object?> row) =>
      (row['pref_use_count'] as num?)?.toInt() ??
      (row['use_count'] as num?)?.toInt() ??
      0;

  String _lastUsedAt(Map<String, Object?> row) =>
      row['pref_last_used_at'] as String? ??
      row['last_used_at'] as String? ??
      '';

  bool _hasValidLastAmount(Map<String, Object?> row) {
    final amount = row['last_amount'] as num?;
    return amount != null && amount.isFinite && amount > 0 && amount <= 5000;
  }

  Object _boundedSnapshotForExport(Object? value) {
    if (value is! String || !isFoodSnapshotWithinSizeLimit(value)) {
      return '{}';
    }
    return value;
  }

  Future<List<Map<String, Object?>>> _query(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
    int? limit,
  }) async {
    switch (table) {
      case 'settings':
        if (where == null) {
          return _settings.entries
              .map((entry) => {'key': entry.key, 'value': entry.value})
              .toList(growable: false);
        }
        if (where.startsWith('key NOT IN')) {
          final rawArgs = whereArgs ?? const <Object?>[];
          final args = rawArgs.whereType<String>().toList();
          final privatePrefix =
              where.contains('substr(key, 1, ?)') &&
                  rawArgs.isNotEmpty &&
                  rawArgs.last is String
              ? rawArgs.last! as String
              : null;
          final excluded = privatePrefix == null
              ? args.toSet()
              : rawArgs.take(rawArgs.length - 2).whereType<String>().toSet();
          return _settings.entries
              .where(
                (entry) =>
                    !excluded.contains(entry.key) &&
                    (privatePrefix == null ||
                        !entry.key.startsWith(privatePrefix)),
              )
              .map((entry) => {'key': entry.key, 'value': entry.value})
              .toList(growable: false);
        }
        if (where.startsWith('key IN')) {
          final included = whereArgs?.whereType<String>().toSet() ?? const {};
          final authorityKeys = included
              .where(FoodAllergenReviewAuthority.isPrivateSettingKey)
              .toList(growable: false);
          if (authorityKeys.isNotEmpty) {
            reviewedFoodAuthorityBatchReadCount++;
            reviewedFoodAuthorityBatchReadKeys.add(authorityKeys);
          }
          return _settings.entries
              .where((entry) => included.contains(entry.key))
              .map((entry) => {'key': entry.key, 'value': entry.value})
              .toList(growable: false);
        }
        final key = whereArgs?.single;
        if (key is String &&
            FoodAllergenReviewAuthority.isPrivateSettingKey(key)) {
          reviewedFoodAuthoritySingleReadCount++;
        }
        if (key is! String || !_settings.containsKey(key)) return const [];
        return [
          {'key': key, 'value': _settings[key]!},
        ];
      case 'foods':
        final rows = foods.values.where((row) {
          if (where == null) return true;
          if (where.startsWith('id IN')) {
            if (where.contains('source NOT IN')) {
              final retiredSourceCount =
                  FoodCatalogSources.retiredBundledFoodSources.length;
              final args = whereArgs!;
              final ids = args.sublist(0, args.length - retiredSourceCount);
              final retiredSources = args.sublist(
                args.length - retiredSourceCount,
              );
              return ids.contains(row['id']) &&
                  !retiredSources.contains(row['source']);
            }
            return whereArgs!.contains(row['id']);
          }
          if (where == 'source = ?') {
            return row['source'] == whereArgs!.single;
          }
          if (where.startsWith('source IN')) {
            return whereArgs!.contains(row['source']);
          }
          if (where.contains('id = ?')) {
            return row['id'] == whereArgs!.first &&
                _matchesFoodSourcePredicate(row, where, whereArgs);
          }
          if (where.contains('barcode = ?')) {
            return row['barcode'] == whereArgs!.first &&
                _matchesFoodSourcePredicate(row, where, whereArgs);
          }
          throw UnsupportedError('Unexpected foods predicate: $where');
        });
        return _copyRows(rows);
      case 'food_preferences':
        if (where == null) return _copyRows(_foodPreferences.values);
        final id = whereArgs?.single;
        final row = id is String ? _foodPreferences[id] : null;
        return row == null ? const [] : [Map<String, Object?>.of(row)];
      case 'food_user_aliases':
        final rows =
            <Map<String, Object?>>[
                  for (final foodAliases in _foodUserAliases.entries)
                    for (final alias in foodAliases.value.entries)
                      {
                        'food_id': foodAliases.key,
                        'normalized_alias': alias.key,
                        'display_alias': alias.value,
                      },
                ]
                .where((row) {
                  if (where == null) return true;
                  if (where == 'food_id = ?') {
                    return row['food_id'] == whereArgs!.single;
                  }
                  throw UnsupportedError(
                    'Unexpected food-user-alias predicate: $where',
                  );
                })
                .toList(growable: false);
        if (orderBy == 'display_alias COLLATE NOCASE, normalized_alias') {
          rows.sort((left, right) {
            final display = (left['display_alias'] as String)
                .toLowerCase()
                .compareTo((right['display_alias'] as String).toLowerCase());
            if (display != 0) return display;
            return (left['normalized_alias'] as String).compareTo(
              right['normalized_alias'] as String,
            );
          });
        }
        return _copyRows(limit == null ? rows : rows.take(limit));
      case 'food_preferences p':
        if (where?.contains('p.is_favorite = 1') != true) {
          throw UnsupportedError(
            'Unexpected food-preferences predicate: $where',
          );
        }
        final excludedSources =
            whereArgs?.whereType<String>().toSet() ?? const <String>{};
        return [
          for (final preference in _foodPreferences.values)
            if (preference['is_favorite'] == 1)
              if (foods[preference['food_id']] case final food?)
                if (!excludedSources.contains(food['source']))
                  {'food_id': preference['food_id']},
        ];
      case 'meal_items':
        final rows = mealItems.values.where((row) {
          if (where == null) return true;
          if (where == 'meal_id = ?') {
            return row['meal_id'] == whereArgs!.single;
          }
          throw UnsupportedError('Unexpected meal-items predicate: $where');
        });
        return _copyRows(rows);
      case 'substances':
        final rows = _substances.values.where((row) {
          if (where == null) return true;
          if (where.startsWith('id IN')) {
            return whereArgs!.contains(row['id']);
          }
          if (where.contains('source = ?')) {
            return row['source'] == whereArgs!.single;
          }
          if (where.contains('id = ?')) {
            return row['id'] == whereArgs!.single;
          }
          throw UnsupportedError('Unexpected substances predicate: $where');
        });
        return _copyRows(rows);
      case 'substance_aliases':
        final id = whereArgs?.single;
        if (id is! String) return const [];
        return [
          for (final alias in _substanceAliases[id] ?? const {})
            {
              'substance_id': id,
              'normalized_alias': alias.normalized,
              'display_alias': alias.display,
            },
        ];
      case 'audit_events':
        final rows = auditEvents.where((row) {
          if (where == null) return true;
          if (where.contains('category != ?')) {
            return row['category'] != 'external_catalog' &&
                !(row['category'] == 'network' &&
                    row['action'] == 'open_food_facts_lookup');
          }
          throw UnsupportedError('Unexpected audit predicate: $where');
        });
        return _copyRows(rows);
      default:
        if (!_portableTables.contains(table)) return const [];
        final rows = portableRows(table).values
            .where((row) {
              if (where == null) return true;
              if (where == 'id = ?') return row['id'] == whereArgs!.single;
              throw UnsupportedError('Unexpected $table predicate: $where');
            })
            .toList(growable: false);
        if (table == 'meals' && orderBy == 'eaten_at DESC, id') {
          rows.sort((left, right) {
            final dateComparison = (right['eaten_at'] as String? ?? '')
                .compareTo(left['eaten_at'] as String? ?? '');
            if (dateComparison != 0) return dateComparison;
            return (left['id'] as String? ?? '').compareTo(
              right['id'] as String? ?? '',
            );
          });
        }
        return _copyRows(limit == null ? rows : rows.take(limit));
    }
  }

  Future<int> _insert(
    String table,
    Map<String, Object?> values, {
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    switch (table) {
      case 'settings':
        _settings[values['key']! as String] = values['value']! as String;
        break;
      case 'foods':
        final id = values['id']! as String;
        if (conflictAlgorithm == ConflictAlgorithm.ignore &&
            foods.containsKey(id)) {
          return 0;
        }
        foods[id] = Map<String, Object?>.of(values);
        break;
      case 'food_search_terms':
        final id = values['food_id']! as String;
        _foodSearchTerms.putIfAbsent(id, () => {}).add((
          kind: values['term_kind']! as String,
          term: values['normalized_term']! as String,
        ));
        break;
      case 'food_user_aliases':
        final foodId = values['food_id']! as String;
        final normalizedAlias = values['normalized_alias']! as String;
        final displayAlias = values['display_alias']! as String;
        final aliases = _foodUserAliases.putIfAbsent(foodId, () => {});
        if (conflictAlgorithm == ConflictAlgorithm.ignore &&
            aliases.containsKey(normalizedAlias)) {
          return 0;
        }
        aliases[normalizedAlias] = displayAlias;
        break;
      case 'food_preferences':
        _foodPreferences[values['food_id']! as String] =
            Map<String, Object?>.of(values);
        break;
      case 'meal_items':
        mealItems[values['id']! as String] = Map<String, Object?>.of(values);
        break;
      case 'substances':
        _substances[values['id']! as String] = Map<String, Object?>.of(values);
        substanceInsertCount++;
        break;
      case 'substance_aliases':
        final id = values['substance_id']! as String;
        _substanceAliases.putIfAbsent(id, () => {}).add((
          normalized: values['normalized_alias']! as String,
          display: values['display_alias']! as String,
        ));
        break;
      case 'audit_events':
        auditEvents.add(Map<String, Object?>.of(values));
        break;
      default:
        if (_portableTables.contains(table)) {
          final rowId = values['id'];
          if (rowId is! String) {
            throw UnsupportedError('Portable $table row requires a string id');
          }
          final rows = portableRows(table);
          if (conflictAlgorithm == ConflictAlgorithm.ignore &&
              rows.containsKey(rowId)) {
            return 0;
          }
          rows[rowId] = Map<String, Object?>.of(values);
        }
        break;
    }
    return 1;
  }

  Future<int> _update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    if (table == 'foods') {
      if ((whereArgs?.length ?? 0) > maximumFoodUpdateWhereArgumentCount) {
        maximumFoodUpdateWhereArgumentCount = whereArgs!.length;
      }
      final rows = foods.values.where((row) {
        if (where == 'id = ?') return row['id'] == whereArgs!.single;
        if (where == 'source = ?') {
          return row['source'] == whereArgs!.single;
        }
        if (where != null && where.startsWith('source = ? AND id IN')) {
          return row['source'] == whereArgs!.first &&
              whereArgs.skip(1).contains(row['id']);
        }
        if (where != null && where.startsWith('source = ? AND id NOT IN')) {
          return row['source'] == whereArgs!.first &&
              !whereArgs.skip(1).contains(row['id']);
        }
        throw UnsupportedError('Unexpected foods update predicate: $where');
      });
      for (final row in rows) {
        row.addAll(values);
      }
      return 1;
    }
    if (table == 'food_preferences') {
      final row = _foodPreferences[whereArgs!.single as String];
      row?.addAll(values);
      return row == null ? 0 : 1;
    }
    if (table == 'substances') {
      final id = whereArgs!.first as String;
      final row = _substances[id];
      if (row == null) return 0;
      if (where != null &&
          where.contains('source = ?') &&
          row['source'] != whereArgs.last) {
        return 0;
      }
      row.addAll(values);
      return 1;
    }
    if (_portableTables.contains(table) && where == 'id = ?') {
      final row = portableRows(table)[whereArgs!.single];
      row?.addAll(values);
      return row == null ? 0 : 1;
    }
    return 0;
  }

  Future<int> _delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    switch (table) {
      case 'food_search_terms':
        if (whereArgs == null) {
          _foodSearchTerms.clear();
        } else {
          _foodSearchTerms.remove(whereArgs.single);
        }
        break;
      case 'food_user_aliases':
        if (where == null) {
          _foodUserAliases.clear();
          break;
        }
        if (where == 'food_id = ? AND normalized_alias = ?') {
          final foodId = whereArgs![0] as String;
          final normalizedAlias = whereArgs[1] as String;
          final aliases = _foodUserAliases[foodId];
          final removed = aliases?.remove(normalizedAlias) != null;
          if (aliases != null && aliases.isEmpty) {
            _foodUserAliases.remove(foodId);
          }
          return removed ? 1 : 0;
        }
        if (where == 'food_id = ?') {
          return _foodUserAliases.remove(whereArgs!.single) == null ? 0 : 1;
        }
        throw UnsupportedError('Unexpected food-user-alias delete: $where');
      case 'settings':
        if (whereArgs == null) {
          _settings.clear();
        } else {
          _settings.remove(whereArgs.single);
        }
        break;
      case 'substance_aliases':
        if (whereArgs == null) {
          _substanceAliases.clear();
        } else {
          _substanceAliases.remove(whereArgs.single);
        }
        break;
      case 'substances':
        final rows = _substances.entries
            .where((entry) {
              if (where == null) return true;
              if (where.contains('source = ?')) {
                return entry.value['source'] == whereArgs!.single;
              }
              if (where.contains('id = ?')) {
                return entry.key == whereArgs!.single;
              }
              throw UnsupportedError('Unexpected substances delete: $where');
            })
            .map((entry) => entry.key)
            .toList(growable: false);
        for (final id in rows) {
          _substances.remove(id);
          _substanceAliases.remove(id);
        }
        break;
      case 'foods':
        if (where == null) {
          foods.clear();
          _foodUserAliases.clear();
        }
        break;
      case 'food_preferences':
        if (where == null) _foodPreferences.clear();
        break;
      case 'meal_items':
        if (where == null) mealItems.clear();
        break;
      case 'audit_events':
        if (where == null) auditEvents.clear();
        break;
      default:
        if (_portableTables.contains(table)) {
          final rows = portableRows(table);
          if (where == null) {
            rows.clear();
          } else if (where == 'id = ?') {
            rows.remove(whereArgs!.single);
          } else {
            throw UnsupportedError('Unexpected $table delete: $where');
          }
        }
        break;
    }
    return 1;
  }

  Future<List<Map<String, Object?>>> _searchFoods(
    List<Object?> arguments,
  ) async {
    final normalized = arguments.first as String;
    final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
    final rows = <Map<String, Object?>>[];
    for (final row in foods.values) {
      if (FoodCatalogSources.isRetiredBundledFood(
        row['source'] as String? ?? '',
      )) {
        continue;
      }
      final terms = _foodSearchTerms[row['id']] ?? const {};
      if (!plan.hasTokenCoverage(terms.map((term) => term.term))) continue;
      final fullTerms = terms.where((term) => term.kind != 'token');
      final matchRank = fullTerms.any((term) => term.term == normalized)
          ? 3
          : fullTerms.any((term) => term.term.startsWith(normalized))
          ? 2
          : 1;
      final preference = _foodPreferences[row['id']] ?? const {};
      rows.add({
        ...row,
        'pref_is_favorite': preference['is_favorite'] ?? 0,
        'pref_last_used_at': preference['last_used_at'],
        'pref_use_count': preference['use_count'] ?? 0,
        'pref_last_amount': preference['last_amount'],
        'match_rank': matchRank,
      });
    }
    return rows;
  }

  bool _matchesFoodSourcePredicate(
    Map<String, Object?> row,
    String where,
    List<Object?> whereArgs,
  ) {
    if (!where.contains('source NOT IN')) return true;
    final retiredSourceCount =
        FoodCatalogSources.retiredBundledFoodSources.length;
    final retiredSources = whereArgs.sublist(
      whereArgs.length - retiredSourceCount,
    );
    return !retiredSources.contains(row['source']);
  }

  Future<List<Map<String, Object?>>> _searchSubstances(
    List<Object?> arguments,
  ) async {
    final normalized = arguments.first as String;
    final plan = LocalCatalogSearchPlan.fromNormalized(normalized);
    final rows = <Map<String, Object?>>[];
    for (final row in _substances.values) {
      final id = row['id'];
      if (id is! String) continue;
      final aliases = _substanceAliases[id] ?? const {};
      if (!plan.hasTokenCoverage(aliases.map((alias) => alias.normalized))) {
        continue;
      }
      final exactAliases =
          aliases
              .where((alias) => alias.normalized == normalized)
              .map((alias) => alias.display)
              .toList(growable: false)
            ..sort();
      final prefixAliases =
          aliases
              .where((alias) => alias.normalized.startsWith(normalized))
              .map((alias) => alias.display)
              .toList(growable: false)
            ..sort();
      final displayAliases =
          aliases.map((alias) => alias.display).toList(growable: false)..sort();
      final matchRank = exactAliases.isNotEmpty
          ? 3
          : prefixAliases.isNotEmpty
          ? 2
          : 1;
      rows.add({
        ...row,
        'exact_alias': exactAliases.firstOrNull,
        'prefix_alias': prefixAliases.firstOrNull,
        'token_alias': displayAliases.firstOrNull,
        'match_rank': matchRank,
        'curated_rank': row['source'] == 'CarePilot curated starter catalog'
            ? 1
            : 0,
      });
    }
    rows.sort((left, right) {
      final rank = (right['match_rank'] as int).compareTo(
        left['match_rank'] as int,
      );
      if (rank != 0) return rank;
      final curated = (right['curated_rank'] as int).compareTo(
        left['curated_rank'] as int,
      );
      if (curated != 0) return curated;
      final name = (left['canonical_name'] as String).compareTo(
        right['canonical_name'] as String,
      );
      if (name != 0) return name;
      return (left['id'] as String).compareTo(right['id'] as String);
    });
    final limit = arguments.last as int;
    return rows.take(limit).toList(growable: false);
  }

  List<Map<String, Object?>> _copyRows(Iterable<Map<String, Object?>> rows) =>
      rows.map(Map<String, Object?>.of).toList(growable: false);
}

class _CatalogTransaction extends Fake implements Transaction {
  _CatalogTransaction(this._database);

  final _CatalogDatabase _database;

  @override
  Database get database => _database;

  @override
  Batch batch() => _CatalogBatch(_database);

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
  }) => _database._query(
    table,
    where: where,
    whereArgs: whereArgs,
    orderBy: orderBy,
    limit: limit,
  );

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _database._insert(table, values, conflictAlgorithm: conflictAlgorithm);

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _database._update(table, values, where: where, whereArgs: whereArgs);

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _database._delete(table, where: where, whereArgs: whereArgs);

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) => _database.rawQuery(sql, arguments);

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) =>
      _database.execute(sql, arguments);
}

class _CatalogBatch extends Fake implements Batch {
  _CatalogBatch(this._database);

  final _CatalogDatabase _database;
  final _operations = <Future<void> Function()>[];

  @override
  int get length => _operations.length;

  @override
  void insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    final copy = Map<String, Object?>.of(values);
    _operations.add(() async {
      await _database._insert(
        table,
        copy,
        conflictAlgorithm: conflictAlgorithm,
      );
    });
  }

  @override
  void update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    final copy = Map<String, Object?>.of(values);
    _operations.add(() async {
      await _database._update(table, copy, where: where, whereArgs: whereArgs);
    });
  }

  @override
  Future<List<Object?>> commit({
    bool? exclusive,
    bool? noResult,
    bool? continueOnError,
  }) async {
    for (final operation in _operations) {
      await operation();
    }
    return const [];
  }
}

final _legacyFixtureFoods = <Food>[
  _legacyFood('lentils-cooked', 'Linsen, gekocht', 116, 9, 20.1, 0.4, 7.9),
  _legacyFood('plain-yogurt', 'Naturjoghurt', 61, 3.5, 4.7, 3.3, 0),
  _legacyFood('wholegrain-bread', 'Vollkornbrot', 247, 8.5, 41, 3.3, 7),
  _legacyFood('broccoli-cooked', 'Brokkoli, gegart', 35, 2.4, 7.2, 0.4, 3.3),
  _legacyFood('oats', 'Haferflocken', 372, 13.5, 58.7, 7, 10),
  _legacyFood('water', 'Wasser', 0, 0, 0, 0, 0),
];

Food _legacyFood(
  String id,
  String name,
  double energyKcal,
  double proteinG,
  double carbsG,
  double fatG,
  double fiberG,
) => Food(
  id: id,
  name: name,
  energyKcal: energyKcal,
  proteinG: proteinG,
  carbsG: carbsG,
  fatG: fatG,
  fiberG: fiberG,
  confidence: DataConfidence.generic,
  source: FoodCatalogSources.legacyStarter,
);

Food _staleStarterFood(int index) => Food(
  id: 'retired-starter-$index',
  name: 'Entfernte Katalogzeile $index',
  energyKcal: 0,
  proteinG: 0,
  carbsG: 0,
  fatG: 0,
  fiberG: 0,
  confidence: DataConfidence.generic,
  source: FoodCatalogSources.starter,
);

Food _legacyMultibyteFood({String id = 'utf8-oversized-food'}) {
  final payload = List<String>.filled(117, '食').join();
  final tags = List<String>.generate(
    100,
    (index) => '${index.toString().padLeft(3, '0')}$payload',
  );
  return Food(
    id: id,
    name: 'Übergröße',
    energyKcal: 1,
    proteinG: 1,
    carbsG: 1,
    fatG: 1,
    fiberG: 1,
    confidence: DataConfidence.community,
    source: 'fixture',
    allergenTags: tags,
    traceTags: tags,
    ingredientAnalysisTags: tags,
  );
}

String _trulyOversizedSnapshot(Food food) {
  final snapshot = food.toMap()
    ..['legacy_padding'] = List<String>.filled(64 * 1024, '食').join();
  final encoded = jsonEncode(snapshot);
  assert(utf8.encode(encoded).length > maximumFoodSnapshotBytes);
  return encoded;
}

Map<String, Object?> _auditEvent({
  required String category,
  required String action,
}) => {
  'category': category,
  'action': action,
  'created_at': DateTime.utc(2026, 7, 19).toIso8601String(),
  'metadata_json': '{}',
};

Map<String, Object?> _legacyGreenCrossCheckBackupRow({
  required String id,
  required bool hadSamePackageConfirmation,
  required bool hadAttestationFingerprint,
}) => {
  'id': id,
  'barcode': '4001234567890',
  'product_id': 'legacy-oat-drink',
  'product_name': 'Legacy oat drink',
  'verdict': ShoppingVerdict.noListedAllergens.name,
  'basis': ShoppingScanBasis.crossCheckedProductAndLabel.name,
  'matched_terms_json': '[]',
  'label_text': 'Ingredients: oats, water\nAllergens: none',
  'label_provenance': ShoppingScanLabelProvenance.liveOcrProof.name,
  'label_proof_fingerprint': _sha256Fixture('a'),
  'label_profile_fingerprint': _sha256Fixture('b'),
  'label_matcher_version': ShoppingScan.liveLabelMatcherVersion,
  'product_provenance': ShoppingScanProductProvenance.currentCatalogReview.name,
  'product_review_fingerprint': _sha256Fixture('c'),
  'product_profile_fingerprint': _sha256Fixture('d'),
  'product_matcher_version': ShoppingScan.productReviewMatcherVersion,
  'combined_product_verdict': ShoppingVerdict.noListedAllergens.name,
  'combined_label_verdict': ShoppingVerdict.noListedAllergens.name,
  'combined_product_terms_json': '[]',
  'combined_label_terms_json': '[]',
  'combined_label_incompleteness_json': '[]',
  'combined_provenance':
      ShoppingScanCombinedProvenance.transactionallyReScreened.name,
  'combined_capture_binding': hadSamePackageConfirmation
      ? ShoppingScanCombinedCaptureBinding.userAttestedSamePackage.name
      : null,
  if (hadAttestationFingerprint)
    'combined_capture_attestation_fingerprint': _sha256Fixture('e'),
  'combined_review_fingerprint': _sha256Fixture('f'),
  'scanned_at': '2026-07-19T12:00:00.000Z',
  'created_at': '2026-07-19T12:00:00.000Z',
};

String _sha256Fixture(String character) => List.filled(64, character).join();

Argon2id _testBackupKeyDerivation() =>
    Argon2id(parallelism: 1, memory: 16 * 1024, iterations: 1, hashLength: 32);

const _glutenFreeProfile = UserProfile(
  id: 'gluten-free-profile',
  goal: 'wellbeing',
  diet: 'Glutenfrei',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

Food _reviewedAllClearFood({required String id, required String barcode}) =>
    Food(
      id: id,
      name: 'Reviewed all-clear food',
      barcode: barcode,
      energyKcal: 100,
      proteinG: 1,
      carbsG: 1,
      fatG: 1,
      fiberG: 1,
      confidence: DataConfidence.manufacturer,
      source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
      allergenDataAvailable: true,
      allergenDataVersion: FoodAllergenMetadata.currentVersion,
      allergenDataExplicitlyReviewed: true,
      allergenDataSourceArraysComplete: true,
      reviewedProductGtin: barcode,
    );

Food _legacyOpenFoodFactsFood() => const Food(
  id: 'legacy-open-food-facts',
  name: 'Legacy product',
  barcode: '4000000000000',
  energyKcal: 100,
  proteinG: 1,
  carbsG: 10,
  fatG: 2,
  fiberG: 1,
  confidence: DataConfidence.community,
  source: 'Open Food Facts API v3',
  allergenTags: ['en:gluten'],
  traceTags: ['en:soy'],
  allergenDataAvailable: true,
);

Food _currentOpenFoodFactsFood() => const Food(
  id: 'current-open-food-facts',
  name: 'Current product',
  barcode: '4000000000001',
  energyKcal: 100,
  proteinG: 1,
  carbsG: 10,
  fatG: 2,
  fiberG: 1,
  confidence: DataConfidence.community,
  source: 'Open Food Facts API v3',
  allergenTags: ['en:gluten'],
  traceTags: [],
  allergenDataAvailable: true,
  allergenDataVersion: 2,
);
