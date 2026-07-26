import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// SQLCipher has no FFI database factory in this project's dev dependencies.
/// Keep the v26 derived-index and names-only UI boundary explicit until a
/// device-level migration suite is available.
void main() {
  final databaseSource = File(
    'lib/core/storage/carepilot_database.dart',
  ).readAsStringSync();
  final repositorySource = File(
    'lib/core/storage/carepilot_repository.dart',
  ).readAsStringSync();
  final dialogSource = File(
    'lib/features/medication/presentation/add_medication_dialog.dart',
  ).readAsStringSync();
  final screenSource = File(
    'lib/features/medication/presentation/medication_screen.dart',
  ).readAsStringSync();

  test('v26 makes personal medication terms derived and cascade-bound', () {
    final migration = _section(
      databaseSource,
      'const _v26MedicationPersonalSearchTables',
      '/// Personal food names',
    );
    final upgrade = _section(
      databaseSource,
      'if (oldVersion < 26) {',
      '          },\n        ),',
    );

    expect(databaseSource, contains('static const schemaVersion = 27;'));
    expect(
      migration,
      contains('CREATE TABLE medication_personal_search_terms'),
    );
    expect(migration, contains('REFERENCES medications(id) ON DELETE CASCADE'));
    expect(
      migration,
      contains("name_kind IN ('ingredient', 'supplement_product')"),
    );
    expect(migration, contains("term_kind IN ('name', 'token')"));
    expect(migration, contains('normalized_term'));
    expect(
      migration,
      contains(
        'PRIMARY KEY (medication_id, name_kind, normalized_name, term_kind, normalized_term)',
      ),
    );
    expect(migration, contains('medication_personal_search_terms_lookup_idx'));
    expect(
      upgrade,
      contains('for (final statement in _v26MedicationPersonalSearchTables)'),
    );
  });

  test('derived personal terms rebuild locally and never cross backups', () {
    final allowedTables = _section(
      repositorySource,
      'const _allowedTables',
      'const _deviceLocalSettingKeys',
    );
    final importOrder = _section(
      repositorySource,
      'const _importOrder',
      'Map<String, Object?> _healthSampleToMap',
    );
    final exportTables = _section(
      repositorySource,
      'Future<Map<String, List<Map<String, Object?>>>> exportAll()',
      'final settingPlaceholders',
    );

    expect(
      repositorySource,
      contains('_rebuildMedicationPersonalSearchTermsIfNeeded()'),
    );
    expect(
      repositorySource,
      contains('_rebuildMedicationPersonalSearchTermsIfNeeded(force: true)'),
    );
    expect(
      repositorySource,
      contains('_replaceMedicationPersonalSearchTerms('),
    );
    expect(
      repositorySource,
      contains('MAX(CASE WHEN m.archived_at IS NULL THEN 1 ELSE 0 END)'),
    );
    expect(
      repositorySource,
      contains("pst.term_kind = 'name' AND pst.normalized_term = ?"),
    );
    expect(repositorySource, contains('HAVING token_match_count'));
    expect(repositorySource, contains('COUNT(DISTINCT pst.medication_id)'));
    expect(repositorySource, contains('ORDER BY match_rank DESC'));
    expect(
      repositorySource,
      contains('_maximumPersonalMedicationIndexedPlans = 250'),
    );
    expect(repositorySource, contains('var batch = transaction.batch()'));
    expect(allowedTables, isNot(contains('medication_personal_search_terms')));
    expect(importOrder, contains('medication_personal_search_terms'));
    expect(exportTables, isNot(contains('medication_personal_search_terms')));
  });

  test(
    'dialog queries the bounded controller index instead of snapshot lists',
    () {
      expect(dialogSource, contains('searchPersonalMedicationNames('));
      expect(dialogSource, contains('_debugPersonalMedicationNameSearch'));
      expect(dialogSource, contains('requiresManualIdentityReview: true'));
      expect(
        dialogSource,
        contains('PersonalMedicationSearchKind.supplementProduct'),
      );
      expect(dialogSource, contains('PersonalMedicationSearchKind.ingredient'));
      expect(dialogSource, contains('_visibleDocumentedIngredientSuggestions'));
      expect(
        dialogSource,
        contains('_visibleDocumentedSupplementProductSuggestions'),
      );
      expect(screenSource, isNot(contains('documentedIngredientNames:')));
      expect(
        screenSource,
        isNot(contains('documentedSupplementProductNames:')),
      );
    },
  );
}

String _section(String source, String startMarker, String endMarker) {
  final start = source.indexOf(startMarker);
  final end = source.indexOf(endMarker, start);
  if (start < 0 || end < 0 || end <= start) {
    throw StateError('Expected source section is missing');
  }
  return source.substring(start, end);
}
