import 'dart:convert';

import 'package:carepilot/core/security/food_allergen_review_record_verifier.dart';
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const _signingKeyName = 'carepilot.food-allergen-review-authority-key.v1';
const _foodId = 'reviewed-oat-drink';
const _fingerprint = 'canonical-reviewed-food-fingerprint';
const _nonce = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
final _keyBytes = List<int>.filled(32, 7);

void main() {
  test('requires the current device-local key for a signed record', () async {
    final record = await _signedRecord();

    FlutterSecureStorage.setMockInitialValues(const {});
    expect(
      await FoodAllergenReviewRecordVerifier.verifiedNonce(
        foodId: _foodId,
        expectedFingerprint: _fingerprint,
        record: record,
      ),
      isNull,
      reason: 'A lost or unavailable device key must fail closed.',
    );

    FlutterSecureStorage.setMockInitialValues({
      _signingKeyName: base64UrlEncode(_keyBytes),
    });
    expect(
      await FoodAllergenReviewRecordVerifier.verifiedNonce(
        foodId: _foodId,
        expectedFingerprint: _fingerprint,
        record: record,
      ),
      _nonce,
    );
  });

  test(
    'rejects legacy, altered, and cross-food records before authority',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        _signingKeyName: base64UrlEncode(_keyBytes),
      });
      final valid = await _signedRecord();

      expect(
        await FoodAllergenReviewRecordVerifier.verifiedNonce(
          foodId: _foodId,
          expectedFingerprint: _fingerprint,
          record: {...valid, 'version': 1},
        ),
        isNull,
      );
      expect(
        await FoodAllergenReviewRecordVerifier.verifiedNonce(
          foodId: _foodId,
          expectedFingerprint: _fingerprint,
          record: {...valid, 'mac': List<String>.filled(43, 'A').join()},
        ),
        isNull,
      );
      expect(
        await FoodAllergenReviewRecordVerifier.verifiedNonce(
          foodId: 'different-food',
          expectedFingerprint: _fingerprint,
          record: valid,
        ),
        isNull,
      );
    },
  );
}

Future<Map<String, Object>> _signedRecord() async {
  final mac = await DartHmac.sha256().calculateMac(
    utf8.encode(
      FoodAllergenReviewRecordVerifier.macPayload(
        foodId: _foodId,
        nonce: _nonce,
        fingerprint: _fingerprint,
      ),
    ),
    secretKey: SecretKey(_keyBytes),
  );
  return {
    'version': FoodAllergenReviewRecordVerifier.recordVersion,
    'nonce': _nonce,
    'fingerprint': _fingerprint,
    'mac': base64UrlEncode(mac.bytes).replaceAll('=', ''),
  };
}
