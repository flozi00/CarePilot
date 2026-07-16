import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class VerifiedDataPack {
  const VerifiedDataPack({required this.manifest, required this.payload});

  final Map<String, Object?> manifest;
  final Map<String, Object?> payload;

  bool get isExpired {
    final value = manifest['expiresAt'] as String?;
    return value != null &&
        DateTime.parse(value).isBefore(DateTime.now().toUtc());
  }
}

class DataPackVerifier {
  const DataPackVerifier({required this.publicKey});

  final SimplePublicKey publicKey;

  Future<VerifiedDataPack> verify(Uint8List bytes) async {
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    if (envelope['format'] != 'carepilot-pack' || envelope['version'] != 1) {
      throw const FormatException('Unbekanntes CarePilot-Datenpaket');
    }
    final payloadBytes = base64Decode(envelope['payload']! as String);
    final signature = Signature(
      base64Decode(envelope['signature']! as String),
      publicKey: publicKey,
    );
    final valid = await Ed25519().verify(payloadBytes, signature: signature);
    if (!valid) throw const FormatException('Ungültige Datenpaket-Signatur');
    final payload =
        jsonDecode(utf8.decode(payloadBytes)) as Map<String, Object?>;
    final manifest = payload['manifest'] as Map<String, Object?>?;
    if (manifest == null || manifest['schemaVersion'] is! int) {
      throw const FormatException('Datenpaket-Manifest fehlt');
    }
    return VerifiedDataPack(manifest: manifest, payload: payload);
  }
}
