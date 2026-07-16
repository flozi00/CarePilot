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
    final payload = utf8.encode(
      jsonEncode({
        'manifest': {'schemaVersion': 1, 'id': 'fixture'},
        'rules': [],
      }),
    );
    final signature = await algorithm.sign(payload, keyPair: keyPair);
    final envelope = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'carepilot-pack',
          'version': 1,
          'payload': base64Encode(payload),
          'signature': base64Encode(signature.bytes),
        }),
      ),
    );

    final result = await DataPackVerifier(
      publicKey: publicKey,
    ).verify(envelope);
    expect(result.manifest['id'], 'fixture');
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
