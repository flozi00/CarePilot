import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'legacy rows without a schema version fail closed for ATC subjects',
    () async {
      for (final subject in ['ATC:N06AB', 'atc :N06AB', 'atc/N06AB']) {
        final database = _SafetyPackDatabase(
          pack: _pack(),
          rules: [_ruleRow(ingredientA: subject, ingredientB: 'food:alcohol')],
        );
        final repository = CarePilotRepository(
          _TestCarePilotDatabase(database),
        );

        final result = await repository.loadSafetyRules();

        expect(result.rules, isEmpty, reason: subject);
        expect(result.isCurrent, isFalse, reason: subject);
        expect(result.professionalVersion, 'fixture', reason: subject);
      }
    },
  );

  test(
    'legacy v1 rules without typed ATC subjects retain their behavior',
    () async {
      final database = _SafetyPackDatabase(
        pack: _pack(),
        rules: [_ruleRow(ingredientA: 'sertraline', ingredientB: 'ibuprofen')],
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final result = await repository.loadSafetyRules();

      expect(result.isCurrent, isTrue);
      expect(result.rules.single.id, 'fixture-rule');
    },
  );

  test(
    'v2 installs persist their schema and round-trip typed ATC rules',
    () async {
      final database = _SafetyPackDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));
      final rule = SafetyRule(
        id: 'atc-rule',
        ingredientA: 'atc:N06AB',
        ingredientB: 'food:alcohol',
        severity: SafetySeverity.major,
        problem: 'Fixture problem',
        action: 'Fixture action',
        evidenceQuality: 'fixture',
        source: 'fixture',
        reviewedAt: DateTime.utc(2026, 1, 1),
      );

      await repository.installSafetyRules(_manifest(schemaVersion: 2), [rule]);

      expect(database.pack?['schema_version'], 2);
      expect(
        database.auditEvents.single['metadata_json'],
        contains('"schema_version":2'),
      );
      final result = await repository.loadSafetyRules();
      expect(result.isCurrent, isTrue);
      expect(result.rules.single.ingredientA, 'atc:N06AB');
    },
  );

  test('repository refuses typed ATC rules under schema v1', () async {
    final database = _SafetyPackDatabase();
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));
    final rule = SafetyRule(
      id: 'atc-rule',
      ingredientA: 'atc:N06AB',
      ingredientB: 'food:alcohol',
      severity: SafetySeverity.major,
      problem: 'Fixture problem',
      action: 'Fixture action',
      evidenceQuality: 'fixture',
      source: 'fixture',
      reviewedAt: DateTime.utc(2026, 1, 1),
    );

    await expectLater(
      repository.installSafetyRules(_manifest(schemaVersion: 1), [rule]),
      throwsArgumentError,
    );

    expect(database.pack, isNull);
  });

  test('repository refuses semantically unsafe v2 ATC rules', () async {
    for (final rule in [
      _atcRule(
        ingredientA: 'atc:N06AB',
        ingredientB: 'atc:N06AB',
        minimumMatchCount: 1,
      ),
      _atcRule(
        ingredientA: 'atc:N06AB',
        ingredientB: 'food:alcohol',
        severity: SafetySeverity.spacing,
        minimumSpacingHours: 2,
      ),
      _atcRule(ingredientA: 'atc :N06AB', ingredientB: 'food:alcohol'),
    ]) {
      final database = _SafetyPackDatabase();
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      await expectLater(
        repository.installSafetyRules(_manifest(schemaVersion: 2), [rule]),
        throwsArgumentError,
      );

      expect(database.pack, isNull);
    }
  });

  test('invalid typed v2 rows fail the stored pack closed', () async {
    for (final row in [
      _ruleRow(
        ingredientA: 'atc:N06AB',
        ingredientB: 'atc:N06AB',
        minimumMatchCount: 1,
      ),
      _ruleRow(
        ingredientA: 'atc:N06AB',
        ingredientB: 'condition:pregnancy',
        severity: 'spacing',
        minimumSpacingHours: 2,
      ),
      _ruleRow(ingredientA: 'atc/N06AB', ingredientB: 'food:alcohol'),
    ]) {
      final database = _SafetyPackDatabase(
        pack: _pack(schemaVersion: 2),
        rules: [row],
      );
      final repository = CarePilotRepository(_TestCarePilotDatabase(database));

      final result = await repository.loadSafetyRules();

      expect(result.rules, isEmpty);
      expect(result.isCurrent, isFalse);
    }
  });

  test('an unsupported stored schema fails closed', () async {
    final database = _SafetyPackDatabase(
      pack: _pack(schemaVersion: 3),
      rules: [_ruleRow(ingredientA: 'sertraline', ingredientB: 'ibuprofen')],
    );
    final repository = CarePilotRepository(_TestCarePilotDatabase(database));

    final result = await repository.loadSafetyRules();

    expect(result.rules, isEmpty);
    expect(result.isCurrent, isFalse);
  });
}

Map<String, Object?> _manifest({required int schemaVersion}) => {
  'schemaVersion': schemaVersion,
  'professionalVersion': 'fixture',
  'evidenceDate': '2026-01-01T00:00:00.000Z',
  'expiresAt': '2099-01-01T00:00:00.000Z',
  'license': 'test-only',
};

Map<String, Object?> _pack({int? schemaVersion}) => {
  'id': 1,
  'schema_version': ?schemaVersion,
  'professional_version': 'fixture',
  'evidence_date': '2026-01-01T00:00:00.000Z',
  'expires_at': '2099-01-01T00:00:00.000Z',
  'license': 'test-only',
  'installed_at': '2026-01-01T00:00:00.000Z',
};

Map<String, Object?> _ruleRow({
  required String ingredientA,
  required String ingredientB,
  String severity = 'major',
  double? minimumSpacingHours,
  int? minimumMatchCount,
}) => {
  'id': 'fixture-rule',
  'ingredient_a': ingredientA,
  'ingredient_b': ingredientB,
  'severity': severity,
  'problem': 'Fixture problem',
  'action': 'Fixture action',
  'evidence_quality': 'fixture',
  'source': 'fixture',
  'reviewed_at': '2026-01-01T00:00:00.000Z',
  'minimum_spacing_hours': minimumSpacingHours,
  'minimum_match_count': minimumMatchCount,
};

SafetyRule _atcRule({
  required String ingredientA,
  required String ingredientB,
  SafetySeverity severity = SafetySeverity.major,
  double? minimumSpacingHours,
  int? minimumMatchCount,
}) => SafetyRule(
  id: 'atc-rule',
  ingredientA: ingredientA,
  ingredientB: ingredientB,
  severity: severity,
  problem: 'Fixture problem',
  action: 'Fixture action',
  evidenceQuality: 'fixture',
  source: 'fixture',
  reviewedAt: DateTime.utc(2026, 1, 1),
  minimumSpacingHours: minimumSpacingHours,
  minimumMatchCount: minimumMatchCount,
);

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _SafetyPackDatabase extends Fake implements Database {
  _SafetyPackDatabase({this.pack, List<Map<String, Object?>>? rules})
    : rules = [...?rules];

  Map<String, Object?>? pack;
  final List<Map<String, Object?>> rules;
  final List<Map<String, Object?>> auditEvents = [];

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction transaction) action, {
    bool? exclusive,
  }) => action(_SafetyPackTransaction(this));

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
  }) async => switch (table) {
    'safety_pack' => pack == null ? const [] : [Map.of(pack!)],
    'safety_rules' => rules.map(Map<String, Object?>.of).toList(),
    _ => throw UnsupportedError('Unexpected query of $table'),
  };

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    if (table != 'audit_events') {
      throw UnsupportedError('Unexpected insert into $table');
    }
    auditEvents.add(Map<String, Object?>.of(values));
    return auditEvents.length;
  }
}

class _SafetyPackTransaction extends Fake implements Transaction {
  _SafetyPackTransaction(this.database);

  @override
  final _SafetyPackDatabase database;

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
  }) async => switch (table) {
    'safety_pack' =>
      database.pack == null ? const [] : [Map.of(database.pack!)],
    _ => throw UnsupportedError('Unexpected transaction query of $table'),
  };

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    switch (table) {
      case 'safety_pack':
        database.pack = null;
        break;
      case 'safety_rules':
        database.rules.clear();
        break;
      case 'recommendations':
        break;
      default:
        throw UnsupportedError('Unexpected transaction delete of $table');
    }
    return 1;
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    switch (table) {
      case 'safety_pack':
        database.pack = Map<String, Object?>.of(values);
        break;
      case 'safety_rules':
        database.rules.add(Map<String, Object?>.of(values));
        break;
      default:
        throw UnsupportedError('Unexpected transaction insert into $table');
    }
    return 1;
  }
}
