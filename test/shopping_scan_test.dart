import 'package:carepilot/core/domain/food_safety_screening.dart';
import 'package:carepilot/core/domain/shopping_scan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'product-data scan preserves the displayed verdict and bounded identity',
    () {
      final scan = ShoppingScan(
        id: 'scan-1',
        verdict: ShoppingVerdict.noListedAllergens,
        basis: ShoppingScanBasis.productData,
        scannedAt: DateTime.utc(2026, 7, 18, 10),
        barcode: '4001234567890',
        productId: 'food-1',
        productName: 'Haferdrink',
        matchedTerms: const ['trace:milk', 'milk'],
      );

      final restored = ShoppingScan.fromStorageMap(scan.toStorageMap());

      expect(restored.verdict, ShoppingVerdict.noListedAllergens);
      expect(restored.basis, ShoppingScanBasis.productData);
      expect(restored.matchedTerms, const ['milk', 'trace:milk']);
      expect(restored.capturedLabelText, isNull);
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
        capturedLabelText: 'x' * (ShoppingScan.maximumLabelCharacters + 1),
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
