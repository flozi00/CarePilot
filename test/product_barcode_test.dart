import 'package:carepilot/features/medication/domain/product_barcode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizes validated UPC, EAN, and GS1 AI 01 values', () {
    final upc = ProductBarcode.tryParse('074312021008');
    final ean = ProductBarcode.tryParse('4006381333931');
    final gs1 = ProductBarcode.tryParse(
      ']d201003614145678941725123110LOT\u001d21SERIAL',
    );

    expect(upc?.gtin, '00074312021008');
    expect(upc?.displayValue, '074312021008');
    expect(ean?.gtin, '04006381333931');
    expect(ean?.displayValue, '4006381333931');
    expect(gs1?.gtin, '00361414567894');
  });

  test('rejects malformed text and a failed GTIN check digit', () {
    expect(ProductBarcode.tryParse('https://example.com/01/123'), isNull);
    expect(ProductBarcode.tryParse('074312021009'), isNull);
    expect(ProductBarcode.tryParse('12345'), isNull);
  });

  test('derives every legal CMS NDC candidate from a pharmaceutical GTIN', () {
    final barcode = ProductBarcode.tryParse('00361414567894');

    expect(barcode?.ndc11Candidates, [
      '06141456789',
      '61414056789',
      '61414567809',
    ]);
    expect(ProductBarcode.tryParse('074312021008')?.ndc11Candidates, isEmpty);
  });

  test('expands a validated UPC-E scan before lookup', () {
    final barcode = ProductBarcode.tryParse('04210007', isUpcE: true);

    expect(barcode?.displayValue, '042000001007');
  });
}
