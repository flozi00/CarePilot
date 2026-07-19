import 'dart:convert';

import '../domain/models.dart';

/// Immutable meal snapshots are deliberately bounded before they are decoded.
/// Keep their write and read checks together so accepted food data cannot
/// produce a snapshot the repository will later reject.
///
/// Version-1 backups bounded the Dart string at 64 Ki code units. A UTF-8
/// representation of such a valid multilingual snapshot can use up to three
/// bytes per code unit, so retain it losslessly with this finite 192 KiB cap.
const maximumFoodSnapshotBytes = 3 * 64 * 1024;

String encodeFoodSnapshot(Food food) {
  final encoded = jsonEncode(food.toMap());
  if (!isFoodSnapshotWithinSizeLimit(encoded)) {
    throw ArgumentError.value(
      food,
      'food',
      'food metadata exceeds immutable snapshot size limit',
    );
  }
  return encoded;
}

bool isFoodSnapshotWithinSizeLimit(String encoded) {
  // UTF-8 is the persisted text representation. The quick code-unit check
  // keeps hostile oversized values from allocating a large byte list.
  if (encoded.length > maximumFoodSnapshotBytes) return false;
  return utf8.encode(encoded).length <= maximumFoodSnapshotBytes;
}
