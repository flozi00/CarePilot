import 'dart:convert';
import 'dart:typed_data';

import 'package:carepilot/core/security/data_pack_verifier.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts an Ed25519-signed versioned data pack', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    final envelope = await _signedPack(keyPair, expiresAt: '2027-01-01');

    final result = await DataPackVerifier(
      publicKey: publicKey,
    ).verify(envelope, now: DateTime.utc(2026, 7, 16));
    expect(result.manifest['id'], 'fixture');
    expect(result.schemaVersion, 1);
  });

  test('accepts the explicitly supported v2 payload schema', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    final envelope = await _signedPack(
      keyPair,
      expiresAt: '2027-01-01',
      schemaVersion: 2,
    );

    final result = await DataPackVerifier(
      publicKey: publicKey,
    ).verify(envelope, now: DateTime.utc(2026, 7, 16));

    expect(result.schemaVersion, 2);
  });

  test('rejects a signed payload with an unsupported schema', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    final envelope = await _signedPack(
      keyPair,
      expiresAt: '2027-01-01',
      schemaVersion: 3,
    );

    await expectLater(
      DataPackVerifier(
        publicKey: publicKey,
      ).verify(envelope, now: DateTime.utc(2026, 7, 16)),
      throwsFormatException,
    );
  });

  test('rejects a signed payload with a non-integer schema version', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    final envelope = await _signedPack(
      keyPair,
      expiresAt: '2027-01-01',
      schemaVersion: 2.0,
    );

    await expectLater(
      DataPackVerifier(
        publicKey: publicKey,
      ).verify(envelope, now: DateTime.utc(2026, 7, 16)),
      throwsFormatException,
    );
  });

  test('rejects expired packs even when their signature is valid', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    final envelope = await _signedPack(keyPair, expiresAt: '2026-01-02');

    await expectLater(
      DataPackVerifier(
        publicKey: publicKey,
      ).verify(envelope, now: DateTime.utc(2026, 7, 16)),
      throwsFormatException,
    );
  });

  test('rejects tampering', () async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final publicKey = await keyPair.extractPublicKey();
    final envelope = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'carepilot-pack',
          'version': 1,
          'payload': base64Encode(
            utf8.encode('{"manifest":{"schemaVersion":1}}'),
          ),
          'signature': base64Encode(List<int>.filled(64, 0)),
        }),
      ),
    );
    await expectLater(
      DataPackVerifier(publicKey: publicKey).verify(envelope),
      throwsA(isA<FormatException>()),
    );
  });
}

Future<Uint8List> _signedPack(
  KeyPair keyPair, {
  required String expiresAt,
  Object? schemaVersion = 1,
}) async {
  const rules = <Object?>[];
  final hash = await Sha256().hash(utf8.encode(jsonEncode(rules)));
  final hashHex = hash.bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  final payload = utf8.encode(
    jsonEncode({
      'manifest': {
        'id': 'fixture',
        'schemaVersion': schemaVersion,
        'professionalVersion': 'test-1',
        'evidenceDate': '2026-01-01',
        'expiresAt': expiresAt,
        'license': 'test-only',
        'hashes': {'rules': hashHex},
      },
      'rules': rules,
    }),
  );
  final signature = await Ed25519().sign(payload, keyPair: keyPair);
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'format': 'carepilot-pack',
        'version': 1,
        'payload': base64Encode(payload),
        'signature': base64Encode(signature.bytes),
      }),
    ),
  );
}
