import 'package:carepilot/core/catalog/catalog_text.dart';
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

  test('resolves vitamin D3 only to its reviewed local identity', () {
    final vitaminD = SubstanceCatalog.resolve('Vitamin D3');

    expect(vitaminD?.canonicalName, 'colecalciferol');
    expect(vitaminD?.atcCode, 'A11CC05');
    expect(vitaminD?.classFlags, contains('vitamin-d'));
    expect(
      SubstanceCatalog.resolve('Vitamin D-3')?.canonicalName,
      'colecalciferol',
    );
    expect(SubstanceCatalog.resolve('Vitamin D'), isNull);
    expect(SubstanceCatalog.resolve('Vitamin D3 herbal blend'), isNull);
  });

  test('resolves only explicitly named B-vitamin forms', () {
    expect(
      SubstanceCatalog.resolve('cyanocobalamin')?.atcCode,
      'B03BA01',
    );
    expect(
      SubstanceCatalog.resolve('Vitamin B12 (cyanocobalamin)')?.atcCode,
      'B03BA01',
    );
    expect(SubstanceCatalog.resolve('Vitamin B12'), isNull);
    expect(SubstanceCatalog.resolve('B12'), isNull);
    expect(SubstanceCatalog.resolve('Folsäure')?.atcCode, 'B03BB01');
    expect(SubstanceCatalog.resolve('folate'), isNull);
    expect(SubstanceCatalog.resolve('Vitamin B9'), isNull);
  });

  test('resolves mineral salts without guessing the underlying mineral', () {
    expect(SubstanceCatalog.resolve('Zinksulfat')?.atcCode, 'A12CB01');
    expect(SubstanceCatalog.resolve('zinc gluconate')?.atcCode, 'A12CB02');
    expect(SubstanceCatalog.resolve('Zinc'), isNull);
    expect(SubstanceCatalog.resolve('KCl')?.atcCode, 'A12BA01');
    expect(SubstanceCatalog.resolve('Kaliumcitrat')?.atcCode, 'A12BA02');
    expect(SubstanceCatalog.resolve('Potassium'), isNull);
  });

  test('strictly normalizes typed WHO ATC hierarchy subjects', () {
    expect(SubstanceCatalog.normalizeAtcCode('n06ab06'), 'N06AB06');
    expect(SubstanceCatalog.isValidAtcCode('B03AA'), isTrue);
    expect(SubstanceCatalog.isValidAtcCode('N0'), isFalse);
    expect(SubstanceCatalog.isValidAtcCode('X99'), isFalse);
    expect(SubstanceCatalog.normalizeAtcSubject('ATC:n06ab'), 'atc:N06AB');
    expect(SubstanceCatalog.normalizeSafetySubject('ATC:n06ab'), 'atc:N06AB');
    expect(SubstanceCatalog.normalizeAtcSubject('atc: N06AB'), isNull);
    expect(SubstanceCatalog.normalizeAtcSubject('atc:N06AB061'), isNull);
  });

  test('matches ATC subjects only through valid hierarchy prefixes', () {
    expect(
      SubstanceCatalog.atcCodeMatchesSubject('N06AB06', 'atc:N06A'),
      isTrue,
    );
    expect(
      SubstanceCatalog.atcCodeMatchesSubject('N06AB06', 'atc:N06AB06'),
      isTrue,
    );
    expect(
      SubstanceCatalog.atcCodeMatchesSubject('N06AB06', 'atc:N06AB07'),
      isFalse,
    );
    expect(
      SubstanceCatalog.atcCodeMatchesSubject('N06AB06', 'atc:N0'),
      isFalse,
    );
    expect(
      SubstanceCatalog.atcSubjectsOverlap('atc:N06AB', 'atc:N06AB06'),
      isTrue,
    );
  });

  test('every bundled substance has a stable searchable canonical alias', () {
    for (final entry in SubstanceCatalog.entries) {
      final normalized = CatalogText.normalizeSearchTerm(entry.canonicalName);

      expect(normalized, isNotEmpty, reason: entry.id);
      expect(entry.normalizedAliases, contains(normalized), reason: entry.id);
    }
  });

  test('curated aliases cannot identify two different substances', () {
    final ownerByAlias = <String, String>{};

    for (final entry in SubstanceCatalog.entries) {
      for (final alias in entry.normalizedAliases) {
        expect(
          ownerByAlias.putIfAbsent(alias, () => entry.id),
          entry.id,
          reason: 'ambiguous alias: $alias',
        );
      }
    }
  });
}
