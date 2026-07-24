import 'package:carepilot/core/domain/models.dart';
import 'package:carepilot/core/storage/carepilot_database.dart';
import 'package:carepilot/core/storage/carepilot_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

void main() {
  test(
    'weekly report preserves quick-entry days but does not infer food deficits',
    () async {
      final repository = CarePilotRepository(
        _TestCarePilotDatabase(_WeeklyQuickNutritionDatabase()),
      );

      final report = await repository.weeklyReport(DateTime(2026, 7, 19));

      expect(report.mealDays, 7);
      expect(report.foodBackedMealDays, 0);
      expect(report.quickNutritionEntryCount, 7);
      expect(report.incompleteQuickNutritionEntryCount, 7);
      expect(report.hasCompleteEnergyKcalData, isTrue);
      expect(report.hasCompleteProteinData, isFalse);
      expect(report.hasIncompleteNutrientData, isTrue);
      expect(
        report.priorities,
        contains('Mahlzeiten an mehr Tagen vollständig erfassen'),
      );
      expect(
        report.priorities,
        isNot(contains('Proteinversorgung regelmäßig ergänzen')),
      );
      expect(
        report.priorities,
        isNot(contains('Ballaststoff- und Gemüsevielfalt erhöhen')),
      );
      expect(
        report.limitations,
        contains('Nicht alle Tage enthalten vollständige Mahlzeiten'),
      );
    },
  );
}

const _profile = UserProfile(
  id: 'profile',
  goal: 'wellbeing',
  diet: 'balanced',
  activityLevel: 'moderate',
  caloriesVisible: false,
  completed: true,
);

class _TestCarePilotDatabase extends CarePilotDatabase {
  _TestCarePilotDatabase(this.value);

  final Database value;

  @override
  Database get db => value;
}

class _WeeklyQuickNutritionDatabase extends Fake implements Database {
  _WeeklyQuickNutritionDatabase() {
    for (var offset = 0; offset < 7; offset++) {
      final mealId = 'quick-$offset';
      final eatenAt = DateTime(2026, 7, 13 + offset, 12);
      meals[mealId] = {
        'id': mealId,
        'eaten_at': eatenAt.toUtc().toIso8601String(),
      };
      quickEntries[mealId] = {
        'meal_id': mealId,
        'energy_kcal': 500.0,
        'protein_g': null,
        'carbs_g': 60.0,
        'fat_g': 15.0,
      };
    }
  }

  final meals = <String, Map<String, Object?>>{};
  final quickEntries = <String, Map<String, Object?>>{};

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
        return [_profile.toMap()];
      case 'medications':
      case 'intake_events':
        return const [];
      default:
        throw UnsupportedError('Unexpected database query of $table');
    }
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    if (sql.contains('JOIN meal_items mi')) return const [];
    if (!sql.contains('FROM quick_nutrition_entries q')) {
      throw UnsupportedError('Unexpected database raw query');
    }
    final range = arguments;
    if (range == null || range.length < 2) {
      throw ArgumentError('Expected nutrition range');
    }
    final start = DateTime.parse(range[0]! as String).toUtc();
    final end = DateTime.parse(range[1]! as String).toUtc();
    return [
      for (final entry in quickEntries.entries)
        if (_isInRange(entry.key, start, end))
          Map<String, Object?>.of(entry.value),
    ];
  }

  bool _isInRange(String mealId, DateTime start, DateTime end) {
    final eatenAt = DateTime.parse(
      meals[mealId]!['eaten_at']! as String,
    ).toUtc();
    return !eatenAt.isBefore(start) && eatenAt.isBefore(end);
  }
}
