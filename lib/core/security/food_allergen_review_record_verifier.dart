import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Verifies the device-local, non-portable record behind a reviewed-food
/// authority. It accepts only primitive record facts so core domain models can
/// remain independent of feature, UI, and repository libraries.
///
/// Signing is deliberately not exposed here. The repository owns the private,
/// receipt-gated writer; callers can verify a record but cannot mint one from
/// a hand-built food or fake database executor.
final class FoodAllergenReviewRecordVerifier {
  static const recordVersion = 2;
  static const _recordDomain = 'carepilot.food-allergen-review-authority';
  static const _signingKeyName =
      'carepilot.food-allergen-review-authority-key.v1';
  static const _macCharacterLength = 43;

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
      synchronizable: false,
      accountName: 'com.carepilot.mobile.food-allergen-review-authority',
    ),
  );
  static final _recordMac = DartHmac.sha256();
  static Future<SecretKey>? _deviceSigningKey;

  /// Returns the exact signed nonce, or null when [record] is malformed,
  /// unsigned, copied from a different device, or no longer matches this food.
  static Future<String?> verifiedNonce({
    required String foodId,
    required String expectedFingerprint,
    required Object? record,
  }) async {
    if (record is! Map ||
        record['version'] != recordVersion ||
        record['nonce'] is! String ||
        record['fingerprint'] is! String ||
        record['mac'] is! String) {
      return null;
    }
    final nonce = record['nonce'] as String;
    final fingerprint = record['fingerprint'] as String;
    final mac = record['mac'] as String;
    if (!_isNonce(nonce) ||
        !_isMac(mac) ||
        fingerprint != expectedFingerprint) {
      return null;
    }
    try {
      final expectedMac = await _recordMacFor(
        foodId: foodId,
        nonce: nonce,
        fingerprint: fingerprint,
      );
      return _constantTimeEquals(mac, expectedMac) ? nonce : null;
    } on Object {
      return null;
    }
  }

  /// Canonical payload shared with the repository-private signer. The payload
  /// itself is not a credential; only the device-local HMAC key can sign it.
  static String macPayload({
    required String foodId,
    required String nonce,
    required String fingerprint,
  }) => jsonEncode({
    'domain': _recordDomain,
    'version': recordVersion,
    'foodId': foodId,
    'nonce': nonce,
    'fingerprint': fingerprint,
  });

  static Future<String> _recordMacFor({
    required String foodId,
    required String nonce,
    required String fingerprint,
  }) async {
    final mac = await _recordMac.calculateMac(
      utf8.encode(
        macPayload(
          foodId: foodId,
          nonce: nonce,
          fingerprint: fingerprint,
        ),
      ),
      secretKey: await _signingKey(),
    );
    return base64UrlEncode(mac.bytes).replaceAll('=', '');
  }

  static Future<SecretKey> _signingKey() async {
    final cached = _deviceSigningKey;
    if (cached != null) return cached;
    final loading = _readSigningKey();
    _deviceSigningKey = loading;
    try {
      return await loading;
    } on Object {
      if (identical(_deviceSigningKey, loading)) {
        _deviceSigningKey = null;
      }
      rethrow;
    }
  }

  static Future<SecretKey> _readSigningKey() async {
    final existing = await _secureStorage.read(key: _signingKeyName);
    if (existing != null && existing.isNotEmpty) {
      try {
        final bytes = base64Url.decode(existing);
        if (bytes.length == 32) return SecretKey(bytes);
      } on FormatException {
        // A corrupted key makes existing records fail closed. Replacing it
        // below cannot make a caller-supplied record valid.
      }
    }
    throw const FormatException(
      'Missing device-local reviewed-food authority key',
    );
  }

  static bool _isNonce(String nonce) =>
      nonce.length == 43 && RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(nonce);

  static bool _isMac(String mac) =>
      mac.length == _macCharacterLength &&
      RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(mac);

  static bool _constantTimeEquals(String left, String right) {
    if (left.length != right.length) return false;
    var difference = 0;
    for (var index = 0; index < left.length; index++) {
      difference |= left.codeUnitAt(index) ^ right.codeUnitAt(index);
    }
    return difference == 0;
  }
}
