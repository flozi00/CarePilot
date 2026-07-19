import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'repository re-screens exact live label text in its transaction before green persistence',
    () async {
      final now = DateTime.utc(2026, 7, 19, 12);
      final database = _ShoppingScanDatabase(profile: _glutenProfile);
      final repository = CarePilotRepository(
        _TestCarePilotDatabase(database),
        clock: () => now,
      );
      const text = 'Ingredients: oats, water, salt\nAllergens: none';

      await repository.saveShoppingLabelScan(
        capturedLabelText: text,
        liveOcrProof: _completeLiveProof(now, text),
        barcode: '4001234567890',
      );

      expect(database.transactionCount, 1);
      final stored = database.shoppingScans.single;
      expect(stored['basis'], ShoppingScanBasis.labelText.name);
      expect(stored['verdict'], ShoppingVerdict.noListedAllergens.name);
      expect(stored['matched_terms_json'], '[]');
      expect(stored['barcode'], isNull);
      expect(
        stored['label_provenance'],
        ShoppingScanLabelProvenance.liveOcrProof.name,
      );
      expect(stored['label_proof_fingerprint'], hasLength(64));
      expect(stored['label_profile_fingerprint'], hasLength(64));
      expect(
        stored['label_matcher_version'],
        ShoppingScan.liveLabelMatcherVersion,
      );
      expect(database.auditEvents.single['metadata_json'], contains('live_label_proof'));
    },
  );

  test('repository downgrades altered proof text and preserves yellow barcode',
      () async {
    final now = DateTime.utc(2026, 7, 19, 12);
    final database = _ShoppingScanDatabase(profile: _glutenProfile);
    final repository = CarePilotRepository(
      _TestCarePilotDatabase(database),
      clock: () => now,
    );
    const proofText = 'Ingredients: oats, water, salt\nAllergens: none';

    await repository.saveShoppingLabelScan(
      capturedLabelText: '$proofText\nKeep refrigerated',
      liveOcrProof: _completeLiveProof(now, proofText),
      barcode: '4001234567890',
    );

    final stored = database.shoppingScans.single;
    expect(stored['verdict'], ShoppingVerdict.unclear.name);
    expect(stored['barcode'], '4001234567890');
    expect(stored['label_provenance'], isNull);
    expect(stored['label_proof_fingerprint'], isNull);
    expect(stored['label_profile_fingerprint'], isNull);
    expect(stored['label_matcher_version'], isNull);
  });

  test('repository computes a profile conflict rather than trusting a green-looking proof',
      () async {
    final now = DateTime.utc(2026, 7, 19, 12);
    final database = _ShoppingScanDatabase(profile: _glutenProfile);
    final repository = CarePilotRepository(
      _TestCarePilotDatabase(database),
      clock: () => now,
    );
    const text = 'Ingredients: wheat, water, salt\nAllergens: none';

    await repository.saveShoppingLabelScan(
      capturedLabelText: text,
      liveOcrProof: _completeLiveProof(now, text),
      barcode: '4001234567890',
    );

    final stored = database.shoppingScans.single;
    expect(stored['verdict'], ShoppingVerdict.conflict.name);
    expect(stored['matched_terms_json'], contains('wheat'));
    expect(stored['label_provenance'], isNull);
  });

  test('generic repository save rejects every label-text record before writing',
      () async {
    final database = _ShoppingScanDatabase(profile: _glutenProfile);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final unreviewedLabel = ShoppingScan(
      id: 'raw-label',
      verdict: ShoppingVerdict.unclear,
      basis: ShoppingScanBasis.labelText,
      scannedAt: DateTime.utc(2026, 7, 19, 12),
      capturedLabelText: 'Ingredients: oats',
    );

    await expectLater(
      repository.saveShoppingScan(unreviewedLabel),
      throwsArgumentError,
    );

    expect(database.transactionCount, 0);
    expect(database.shoppingScans, isEmpty);
  });

  test('generic repository save only retains an unresolved barcode and owns time',
      () async {
    final now = DateTime.utc(2026, 7, 19, 12);
    final database = _ShoppingScanDatabase(profile: _glutenProfile);
    final repository = CarePilotRepository(
      _TestCarePilotDatabase(database),
      clock: () => now,
    );
    final callerScan = ShoppingScan(
      id: 'caller-chosen-id',
      verdict: ShoppingVerdict.unclear,
      basis: ShoppingScanBasis.productData,
      scannedAt: DateTime.utc(2001, 1, 1),
      barcode: '4001234567890',
    );

    await repository.saveShoppingScan(callerScan);

    final stored = database.shoppingScans.single;
    expect(stored['id'], isNot('caller-chosen-id'));
    expect(stored['basis'], ShoppingScanBasis.productData.name);
    expect(stored['verdict'], ShoppingVerdict.unclear.name);
    expect(stored['barcode'], '4001234567890');
    expect(stored['product_id'], isNull);
    expect(stored['product_name'], isNull);
    expect(stored['scanned_at'], now.toIso8601String());
    expect(stored['created_at'], now.toIso8601String());
  });

  test('generic repository save rejects a forged resolved product result',
      () async {
    final database = _ShoppingScanDatabase(profile: _glutenProfile);
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final forged = ShoppingScan.fromStorageMap({
      'id': 'forged-product',
      'barcode': '4001234567890',
      'product_id': 'oat-drink',
      'product_name': 'Forged all-clear',
      'verdict': ShoppingVerdict.noListedAllergens.name,
      'basis': ShoppingScanBasis.productData.name,
      'matched_terms_json': '[]',
      'label_text': null,
      'product_provenance':
          ShoppingScanProductProvenance.currentCatalogReview.name,
      'product_review_fingerprint': List.filled(64, 'a').join(),
      'product_profile_fingerprint': List.filled(64, 'b').join(),
      'product_matcher_version': ShoppingScan.productReviewMatcherVersion,
      'scanned_at': DateTime.utc(2026, 7, 19, 12).toIso8601String(),
    });

    await expectLater(repository.saveShoppingScan(forged), throwsArgumentError);

    expect(database.transactionCount, 0);
    expect(database.shoppingScans, isEmpty);
  });

  test('repository re-screens the current catalog product in its transaction',
      () async {
    final now = DateTime.utc(2026, 7, 19, 12);
    final currentProduct = _food(
      name: 'Current wheat oat drink',
      allergens: const ['en:gluten'],
    );
    final submittedProduct = _food(
      name: 'Caller-provided all-clear',
      allergens: const [],
    );
    final database = _ShoppingScanDatabase(
      profile: _glutenProfile,
      food: currentProduct,
    );
    final repository = CarePilotRepository(
      _TestCarePilotDatabase(database),
      clock: () => now,
    );

    await repository.saveShoppingProductScan(
      product: submittedProduct,
      barcode: currentProduct.barcode,
    );

    expect(database.transactionCount, 1);
    final stored = database.shoppingScans.single;
    expect(stored['basis'], ShoppingScanBasis.productData.name);
    expect(stored['verdict'], ShoppingVerdict.conflict.name);
    expect(stored['product_id'], currentProduct.id);
    expect(stored['product_name'], currentProduct.name);
    expect(stored['barcode'], currentProduct.barcode);
    expect(stored['matched_terms_json'], contains('en:gluten'));
    expect(stored['scanned_at'], now.toIso8601String());
    expect(stored['created_at'], now.toIso8601String());
  });

  test('repository records current product provenance for an all-clear',
      () async {
    final now = DateTime.utc(2026, 7, 19, 12);
    final product = _verifiedFood();
    final database = _ShoppingScanDatabase(
      profile: _glutenProfile,
      food: product,
    );
    final repository = CarePilotRepository(
      _TestCarePilotDatabase(database),
      clock: () => now,
    );

    await repository.saveShoppingProductScan(
      product: product,
      barcode: product.barcode,
    );

    final stored = database.shoppingScans.single;
    expect(stored['verdict'], ShoppingVerdict.noListedAllergens.name);
    expect(
      stored['product_provenance'],
      ShoppingScanProductProvenance.currentCatalogReview.name,
    );
    expect(stored['product_review_fingerprint'], hasLength(64));
    expect(stored['product_profile_fingerprint'], hasLength(64));
    expect(
      stored['product_matcher_version'],
      ShoppingScan.productReviewMatcherVersion,
    );
    expect(stored['label_provenance'], isNull);
  });

  test('repository rejects a barcode that is not bound to the selected product',
      () async {
    final currentProduct = _food();
    final staleProduct = _food(barcode: '4001234567891');
    final database = _ShoppingScanDatabase(
      profile: _glutenProfile,
      food: currentProduct,
    );
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    await expectLater(
      repository.saveShoppingProductScan(
        product: staleProduct,
        barcode: staleProduct.barcode,
      ),
      throwsArgumentError,
    );

    expect(database.transactionCount, 1);
    expect(database.shoppingScans, isEmpty);
  });
}

const _glutenProfile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'gluten-free',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

LiveLabelOcrProof _completeLiveProof(DateTime now, String text) {
  final consensus = LiveLabelOcrConsensus(
    now: () => now,
    sessionId: 'shopping-save-test',
  )..addFrame(text);
  final proof = consensus.addFrame(text).completenessProof;
  if (proof == null) {
    throw StateError('The test label must produce a valid live proof.');
  }
  return proof;
}

Food _food({
  String name = 'Current oat drink',
  String barcode = '4001234567890',
  List<String> allergens = const [],
}) => Food(
  id: 'oat-drink',
  name: name,
  barcode: barcode,
  energyKcal: 45,
  proteinG: 1,
  carbsG: 6,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.manufacturer,
  source: 'Manual catalog',
  allergenTags: allergens,
);

Food _verifiedFood() => Food(
  id: 'verified-oat-drink',
  name: 'Verified oat drink',
  barcode: '4001234567891',
  energyKcal: 45,
  proteinG: 1,
  carbsG: 6,
  fatG: 1,
  fiberG: 1,
  confidence: DataConfidence.manufacturer,
  source: FoodAllergenMetadata.reviewedOpenFoodFactsSource,
  allergenDataAvailable: true,
  allergenDataVersion: FoodAllergenMetadata.currentVersion,
  allergenDataExplicitlyReviewed: true,
  allergenDataSourceArraysComplete: true,
  reviewedProductGtin: '4001234567891',
);

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _ShoppingScanDatabase extends Fake implements Database {
  _ShoppingScanDatabase({required this.profile, this.food});

  final UserProfile? profile;
  final Food? food;
  final shoppingScans = <Map<String, Object?>>[];
  final auditEvents = <Map<String, Object?>>[];
  var transactionCount = 0;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) async {
    transactionCount++;
    final before = shoppingScans.map(Map<String, Object?>.of).toList();
    try {
      return await action(_ShoppingScanTransaction(this));
    } on Object {
      shoppingScans
        ..clear()
        ..addAll(before);
      rethrow;
    }
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'audit_events') {
      throw UnsupportedError('Unexpected database insert: $table');
    }
    auditEvents.add(Map<String, Object?>.of(values));
    return 1;
  }
}

class _ShoppingScanTransaction extends Fake implements Transaction {
  _ShoppingScanTransaction(this._database);

  final _ShoppingScanDatabase _database;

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
  }) async {
    switch (table) {
      case 'profiles':
        final profile = _database.profile;
        return profile == null ? const [] : [profile.toMap()];
      case 'foods':
        final food = _database.food;
        return food == null ? const [] : [food.toMap()];
      default:
        throw UnsupportedError('Unexpected transaction query: $table');
    }
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'shopping_guard_scans') {
      throw UnsupportedError('Unexpected transaction insert: $table');
    }
    _database.shoppingScans.add(Map<String, Object?>.of(values));
    return 1;
  }

  @override
  Future<int> rawDelete(String sql, [List<Object?>? arguments]) async => 0;
}
