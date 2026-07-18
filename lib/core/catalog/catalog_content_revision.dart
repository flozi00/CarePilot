import 'dart:convert';

/// Stable content revision for a generated catalog payload.
///
/// This is a deterministic FNV-1a fingerprint for cache invalidation, not a
/// substitute for the manifest's cryptographic source checksum.
String catalogContentRevision(Object value) {
  const offsetBasis = 0xcbf29ce484222325;
  const prime = 0x100000001b3;
  const mask = 0xffffffffffffffff;
  var hash = offsetBasis;
  for (final byte in utf8.encode(jsonEncode(value))) {
    hash = ((hash ^ byte) * prime) & mask;
  }
  // Bitwise arithmetic uses signed 64-bit values on some Dart runtimes.
  // Convert through BigInt so every fingerprint, including one with its high
  // bit set, is rendered as the promised unsigned 16-digit hexadecimal value.
  return BigInt.from(hash).toUnsigned(64).toRadixString(16).padLeft(16, '0');
}
