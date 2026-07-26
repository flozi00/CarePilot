import '../domain/medication_entry_validation.dart';
import '../domain/shopping_scan.dart';

/// Portable backup row bounds, shared by export and import.
///
/// Most histories are limited to 100,000 rows: enough for decades of normal
/// daily tracking while preventing an otherwise small encrypted document from
/// expanding into an unbounded number of in-memory row maps during restore.
/// A null limit means the table is bounded by the configured encrypted backup
/// document byte limit (512 MiB by default) instead of an arbitrary row count.
/// This is necessary for high-frequency health samples, whose legitimate
/// density varies widely.
abstract final class BackupRowLimits {
  static const standardHistoryRows = 100000;

  static const tableMaximumRows = <String, int?>{
    'profiles': 100,
    'settings': 1000,
    'foods': standardHistoryRows,
    'food_user_aliases': standardHistoryRows,
    'food_preferences': standardHistoryRows,
    'meals': standardHistoryRows,
    'meal_items': standardHistoryRows,
    'quick_nutrition_entries': standardHistoryRows,
    'medications': MedicationBackupRowNormalizer.defaultMaximumRows,
    'intake_events': standardHistoryRows,
    'health_samples': null,
    'recommendations': 10000,
    'recipes': 10000,
    'recipe_items': standardHistoryRows,
    'pantry_items': standardHistoryRows,
    'manual_workouts': standardHistoryRows,
    'medication_observations': standardHistoryRows,
    'lab_results': standardHistoryRows,
    'water_entries': standardHistoryRows,
    'body_measurements': standardHistoryRows,
    'cycle_entries': standardHistoryRows,
    'shopping_guard_scans': ShoppingScan.maximumHistoryEntries,
    'audit_events': standardHistoryRows,
  };

  /// Returns null when [table] is byte-bounded rather than row-bounded.
  static int? maximumRowsFor(String table) {
    if (!tableMaximumRows.containsKey(table)) {
      throw StateError('Missing portable backup row limit: $table');
    }
    return tableMaximumRows[table];
  }

  static void requireWithinLimit(String table, int rowCount) {
    final maximum = maximumRowsFor(table);
    if (rowCount < 0 || (maximum != null && rowCount > maximum)) {
      throw FormatException('Zu viele Einträge im Backup: $table');
    }
  }
}
