import 'models.dart';

/// Local-only policy for an opt-in reminder about a documented package count.
///
/// This policy deliberately does not predict a run-out date, a refill, or any
/// treatment action. A plan becomes eligible only after its owner has set an
/// explicit local threshold and the current, stored estimate reaches it.
abstract final class MedicationSupplyReminder {
  static const enabledSettingKey = 'medication_supply_reminder_enabled';
  static const episodeStateSettingKey =
      'medication_supply_reminder_episode_state';
  static const permissionConfirmedSettingKey =
      'medication_supply_reminder_permission_confirmed';
  static const deviceLocalSettingKeys = <String>{
    enabledSettingKey,
    episodeStateSettingKey,
    permissionConfirmedSettingKey,
  };

  /// The dynamic episode marker is deliberately discarded after an import.
  /// The local preference and permission-confirmation marker can remain, but
  /// restored medication data must always determine a fresh episode.
  static bool retainDeviceSettingAfterImport(String key) =>
      key == enabledSettingKey || key == permissionConfirmedSettingKey;

  /// Returns whether [estimate] is a current, active plan's explicitly opted
  /// in low-supply episode. Missing, stale, inactive, or threshold-free data
  /// never produces a reminder.
  static bool isEligible(
    Medication medication,
    MedicationSupplyEstimate? estimate, {
    required DateTime now,
  }) {
    final supply = medication.supply;
    if (!medication.isActiveOn(now) ||
        supply == null ||
        estimate == null ||
        estimate.medicationId != medication.id ||
        supply.reorderAtQuantity == null ||
        !_sameSnapshot(supply, estimate.snapshot)) {
      return false;
    }
    return estimate.status == MedicationSupplyStatus.localThresholdReached ||
        estimate.status == MedicationSupplyStatus.depleted;
  }

  /// Stable local identity for one documented count baseline. A revised count
  /// has a new baseline and can therefore start a new reminder episode.
  static String episodeFingerprint(MedicationSupplyEstimate estimate) {
    final snapshot = estimate.snapshot;
    return [
      snapshot.documentedAt.toUtc().toIso8601String(),
      snapshot.packQuantity,
      snapshot.countedQuantity,
      snapshot.unitsPerDocumentedIntake,
      snapshot.reorderAtQuantity,
    ].join('|');
  }

  static bool _sameSnapshot(
    MedicationSupplySnapshot left,
    MedicationSupplySnapshot right,
  ) =>
      left.packQuantity == right.packQuantity &&
      left.countedQuantity == right.countedQuantity &&
      left.unitsPerDocumentedIntake == right.unitsPerDocumentedIntake &&
      left.documentedAt.toUtc() == right.documentedAt.toUtc() &&
      left.reorderAtQuantity == right.reorderAtQuantity;
}
