import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final database = File(
    'lib/core/storage/carepilot_database.dart',
  ).readAsStringSync();
  final repository = File(
    'lib/core/storage/carepilot_repository.dart',
  ).readAsStringSync();

  test('v28 creates one bounded cycle record per local calendar day', () {
    expect(database, contains('static const schemaVersion = 28;'));
    expect(database, contains('if (oldVersion < 27) {'));
    expect(database, contains('if (oldVersion < 28) {'));
    expect(database, contains('CREATE TABLE cycle_entries'));
    expect(database, contains('local_date TEXT NOT NULL UNIQUE'));
    expect(
      database,
      contains("flow IN ('none', 'spotting', 'light', 'medium', 'heavy')"),
    );
    expect(
      database,
      contains('notes IS NULL OR length(notes) BETWEEN 1 AND 500'),
    );
    expect(database, contains('symptom_intensity BETWEEN 1 AND 5'));
  });

  test(
    'cycle records cross backup boundaries through strict normalization',
    () {
      expect(repository, contains("'cycle_entries',"));
      expect(repository, contains('_normalizeCycleEntryBackupRows'));
      expect(repository, contains('entry.date.isAfter(today)'));
      expect(repository, contains('!dates.add(date)'));
      expect(repository, contains('_cycleEntryFromMap'));
    },
  );
}
