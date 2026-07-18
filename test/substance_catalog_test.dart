import 'package:carepilot/core/domain/substance_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('resolves curated German, English, salt, and brand aliases', () {
    expect(SubstanceCatalog.resolve('Sertralin')?.canonicalName, 'sertraline');
    expect(
      SubstanceCatalog.resolve('sertraline hydrochloride')?.canonicalName,
      'sertraline',
    );
    expect(SubstanceCatalog.resolve('Zoloft')?.atcCode, 'N06AB06');
  });

  test('does not guess unknown substances into a safety identity', () {
    expect(SubstanceCatalog.resolve('Sertraline-like herbal mix'), isNull);
  });
}
