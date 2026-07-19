import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/food_allergen_metadata.dart';
import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:carepilot/features/nutrition/domain/live_label_ocr_consensus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'reviewed product scan records current catalog provenance for an all-clear',
    () {
      const product = Food(
        id: 'food-1',
        name: 'Haferdrink',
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
      final scan = ShoppingScan.reviewedProductData(
        id: 'scan-1',
        scannedAt: DateTime.utc(2026, 7, 18, 10),
        product: product,
        profile: _glutenProfile,
        barcode: product.barcode!,
      );

      final restored = ShoppingScan.fromStorageMap(scan.toStorageMap());

      expect(restored.verdict, ShoppingVerdict.noListedAllergens);
      expect(restored.basis, ShoppingScanBasis.productData);
      expect(restored.matchedTerms, isEmpty);
      expect(restored.capturedLabelText, isNull);
      expect(
        restored.productProvenance,
        ShoppingScanProductProvenance.currentCatalogReview,
      );
      expect(restored.productReviewFingerprint, hasLength(64));
      expect(restored.productProfileFingerprint, hasLength(64));
      expect(
        restored.productMatcherVersion,
        ShoppingScan.productReviewMatcherVersion,
      );
      expect(restored.hasVerifiedCurrentProductProvenance, isTrue);
    },
  );

  test('label text needs an explicit label-text basis', () {
    expect(
      () => ShoppingScan(
        id: 'scan-1',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 18),
        barcode: '4001234567890',
        capturedLabelText: 'Zutaten: Hafer',
      ),
      throwsArgumentError,
    );

    final scan = ShoppingScan(
      id: 'scan-2',
      verdict: ShoppingVerdict.unclear,
      basis: ShoppingScanBasis.labelText,
      scannedAt: DateTime.utc(2026, 7, 18),
      capturedLabelText: 'Zutaten:\nHafer',
    );

    expect(scan.capturedLabelText, 'Zutaten:\nHafer');
  });

  test('raw callers cannot construct a green label-text history record', () {
    expect(
      () => ShoppingScan(
        id: 'forged-green-label',
        verdict: ShoppingVerdict.noListedAllergens,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        capturedLabelText: 'Ingredients: oats\nAllergens: none',
      ),
      throwsArgumentError,
    );
  });

  test('raw callers cannot construct a green product-data history record', () {
    expect(
      () => ShoppingScan(
        id: 'forged-green-product',
        verdict: ShoppingVerdict.noListedAllergens,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 19, 12),
        barcode: '4001234567890',
        productId: 'oat-drink',
        productName: 'Forged all-clear',
      ),
      throwsArgumentError,
    );
  });

  test('stored green product data rejects missing review provenance', () {
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'legacy-product-green',
        'verdict': ShoppingVerdict.noListedAllergens.name,
        'basis': ShoppingScanBasis.productData.name,
        'scanned_at': '2026-07-19T12:00:00.000Z',
        'barcode': '4001234567890',
        'product_id': 'oat-drink',
        'product_name': 'Legacy oat drink',
        'matched_terms_json': '[]',
        'label_text': null,
      }),
      throwsFormatException,
    );
  });

  test(
    'only a fresh exact live proof creates a provenance-bearing label all-clear',
    () {
      final capturedAt = DateTime.utc(2026, 7, 19, 12);
      final proof = _completeLiveProof(capturedAt);
      const text = 'Ingredients: oats, water, salt\nAllergens: none';

      final saved = ShoppingScan.reviewedLiveLabelText(
        id: 'live-green-label',
        scannedAt: capturedAt,
        capturedLabelText: text,
        profile: _glutenProfile,
        liveOcrProof: proof,
        barcode: '4001234567890',
      );

      expect(saved.verdict, ShoppingVerdict.noListedAllergens);
      expect(saved.hasVerifiedLiveLabelProvenance, isTrue);
      expect(saved.labelProvenance, ShoppingScanLabelProvenance.liveOcrProof);
      expect(saved.labelProofFingerprint, hasLength(64));
      expect(saved.labelProfileFingerprint, hasLength(64));
      expect(saved.labelMatcherVersion, ShoppingScan.liveLabelMatcherVersion);
      // Until a barcode/product result is cross-checked with this exact label,
      // the green history record remains label-only.
      expect(saved.barcode, isNull);

      final restored = ShoppingScan.fromStorageMap(saved.toStorageMap());
      expect(restored.verdict, ShoppingVerdict.noListedAllergens);
      expect(restored.hasVerifiedLiveLabelProvenance, isTrue);
    },
  );

  test('an edited or stale live proof saves a label review yellow', () {
    final capturedAt = DateTime.utc(2026, 7, 19, 12);
    final proof = _completeLiveProof(capturedAt);
    const text = 'Ingredients: oats, water, salt\nAllergens: none';

    final edited = ShoppingScan.reviewedLiveLabelText(
      id: 'edited-live-label',
      scannedAt: capturedAt,
      capturedLabelText: '$text\nKeep refrigerated',
      profile: _glutenProfile,
      liveOcrProof: proof,
      barcode: '4001234567890',
    );
    final stale = ShoppingScan.reviewedLiveLabelText(
      id: 'stale-live-label',
      scannedAt: capturedAt.add(ShoppingScan.maximumLiveProofAge).add(
        const Duration(seconds: 1),
      ),
      capturedLabelText: text,
      profile: _glutenProfile,
      liveOcrProof: proof,
      barcode: '4001234567890',
    );

    for (final scan in [edited, stale]) {
      expect(scan.verdict, ShoppingVerdict.unclear);
      expect(scan.hasVerifiedLiveLabelProvenance, isFalse);
      expect(scan.labelProofFingerprint, isNull);
      expect(scan.barcode, '4001234567890');
    }
  });

  test('stored label all-clear rejects missing provenance fields', () {
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'legacy-label-green',
        'verdict': 'noListedAllergens',
        'basis': 'labelText',
        'scanned_at': '2026-07-19T12:00:00.000Z',
        'barcode': null,
        'product_id': null,
        'product_name': null,
        'matched_terms_json': '[]',
        'label_text': 'Ingredients: oats, water, salt\nAllergens: none',
      }),
      throwsFormatException,
    );
  });

  test('rejects text controls that could spoof a stored review', () {
    expect(
      () => ShoppingScan(
        id: 'scan-1',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: 'Zutaten\u202e: Milch',
      ),
      throwsArgumentError,
    );
    expect(
      () => ShoppingScan(
        id: 'scan-2',
        verdict: ShoppingVerdict.conflict,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 18),
        barcode: '4001234567890',
        productName: 'Hafer\u202eMilch',
      ),
      throwsArgumentError,
    );
    expect(
      () => ShoppingScan(
        id: 'scan-c1',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: 'Zutaten\u0085Milch',
      ),
      throwsArgumentError,
    );
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'scan-3',
        'verdict': 'conflict',
        'basis': 'productData',
        'scanned_at': '2026-07-18T00:00:00.000Z',
        'barcode': '4001234567890',
        'product_id': null,
        'product_name': null,
        'matched_terms_json': '["milk\\u202e"]',
        'label_text': null,
      }),
      throwsFormatException,
    );
  });

  test('rejects malformed or unbounded persisted scan history', () {
    expect(
      () => ShoppingScan.fromStorageMap({
        'id': 'scan-4',
        'verdict': 'noListedAllergens',
        'basis': 'productData',
        'scanned_at': '2026-07-18T00:00:00.000Z',
        'barcode': '4001234567890',
        'product_id': null,
        'product_name': null,
        'matched_terms_json': '{"not":"a list"}',
        'label_text': null,
      }),
      throwsFormatException,
    );
    expect(
      () => ShoppingScan(
        id: 'scan-5',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.labelText,
        scannedAt: DateTime.utc(2026, 7, 18),
        capturedLabelText: List.filled(
          ShoppingScan.maximumLabelCharacters + 1,
          'x',
        ).join(),
      ),
      throwsArgumentError,
    );
  });

  test('normalizes storage rows to a canonical identifier', () {
    final scan = ShoppingScan.fromStorageMap({
      'id': ' scan-6 ',
      'verdict': 'unclear',
      'basis': 'productData',
      'scanned_at': '2026-07-18T00:00:00.000Z',
      'barcode': ' 4001234567890 ',
      'product_id': null,
      'product_name': ' Haferdrink ',
      'matched_terms_json': '[]',
      'label_text': null,
    });

    final storage = scan.toStorageMap();

    expect(storage['id'], 'scan-6');
    expect(storage['barcode'], '4001234567890');
    expect(storage['product_name'], 'Haferdrink');
    expect(() => ShoppingScan.validateId('scan\u202e-6'), throwsArgumentError);
  });

  test('history exposes more than the legacy 50-entry window before clear', () {
    final scans = List.generate(
      51,
      (index) => ShoppingScan(
        id: 'scan-$index',
        verdict: ShoppingVerdict.unclear,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 18).add(Duration(minutes: index)),
        barcode: '4001234567$index',
      ),
    );

    final visible = ShoppingScanHistory.newestFirst(scans);

    expect(visible, hasLength(51));
    expect(visible.first.id, 'scan-50');
  });
}

const _glutenProfile = UserProfile(
  id: 'gluten-profile',
  goal: 'wellbeing',
  diet: 'gluten-free',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

LiveLabelOcrProof _completeLiveProof(DateTime capturedAt) {
  final consensus = LiveLabelOcrConsensus(
    now: () => capturedAt,
    sessionId: 'test-live-session',
  );
  const text = 'Ingredients: oats, water, salt\nAllergens: none';
  consensus.addFrame(text);
  return consensus.addFrame(text).completenessProof!;
}
