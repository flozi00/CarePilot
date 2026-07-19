import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class VerifiedDataPack {
  const VerifiedDataPack({required this.manifest, required this.payload});

  final Map<String, Object?> manifest;
  final Map<String, Object?> payload;

  /// The verified payload schema. Envelope versioning is intentionally
  /// separate so the existing signed envelope format stays stable.
  int get schemaVersion => manifest['schemaVersion']! as int;

  bool get isExpired {
    final value = manifest['expiresAt'] as String?;
    return value != null &&
        DateTime.parse(value).isBefore(DateTime.now().toUtc());
  }
}

class DataPackVerifier {
  const DataPackVerifier({required this.publicKey});

  static const maximumPackBytes = 50 * 1024 * 1024;
  static const supportedSchemaVersions = <int>{1, 2};

  final SimplePublicKey publicKey;

  Future<VerifiedDataPack> verify(Uint8List bytes, {DateTime? now}) async {
    if (bytes.length > maximumPackBytes) {
      throw const FormatException('Datenpaket ist zu groß');
    }
    final decodedEnvelope = jsonDecode(utf8.decode(bytes));
    if (decodedEnvelope is! Map<String, Object?>) {
      throw const FormatException('Ungültiger Datenpaket-Umschlag');
    }
    final envelope = decodedEnvelope;
    if (envelope['format'] != 'carepilot-pack' || envelope['version'] != 1) {
      throw const FormatException('Unbekanntes CarePilot-Datenpaket');
    }
    final encodedPayload = envelope['payload'];
    final encodedSignature = envelope['signature'];
    if (encodedPayload is! String || encodedSignature is! String) {
      throw const FormatException('Datenpaket-Signatur fehlt');
    }
    final payloadBytes = base64Decode(encodedPayload);
    if (payloadBytes.length > maximumPackBytes) {
      throw const FormatException('Datenpaket-Nutzlast ist zu groß');
    }
    final signatureBytes = base64Decode(encodedSignature);
    if (signatureBytes.length != 64) {
      throw const FormatException('Ungültige Datenpaket-Signaturlänge');
    }
    final signature = Signature(signatureBytes, publicKey: publicKey);
    final valid = await Ed25519().verify(payloadBytes, signature: signature);
    if (!valid) throw const FormatException('Ungültige Datenpaket-Signatur');
    final decodedPayload = jsonDecode(utf8.decode(payloadBytes));
    if (decodedPayload is! Map<String, Object?>) {
      throw const FormatException('Ungültige Datenpaket-Nutzlast');
    }
    final payload = decodedPayload;
    final manifest = payload['manifest'] as Map<String, Object?>?;
    final rules = payload['rules'];
    final schemaVersion = manifest?['schemaVersion'];
    if (manifest == null ||
        schemaVersion is! int ||
        !supportedSchemaVersions.contains(schemaVersion) ||
        rules is! List) {
      throw const FormatException('Datenpaket-Manifest fehlt');
    }
    for (final key in [
      'professionalVersion',
      'evidenceDate',
      'expiresAt',
      'license',
    ]) {
      final value = manifest[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Datenpaket-Manifestfeld fehlt: $key');
      }
    }
    final evidenceDate = DateTime.parse(
      manifest['evidenceDate']! as String,
    ).toUtc();
    final expiresAt = DateTime.parse(manifest['expiresAt']! as String).toUtc();
    final checkedAt = (now ?? DateTime.now()).toUtc();
    if (expiresAt.isBefore(evidenceDate) || !expiresAt.isAfter(checkedAt)) {
      throw const FormatException('Datenpaket ist abgelaufen');
    }
    final hashes = manifest['hashes'];
    final expectedRulesHash = hashes is Map<String, Object?>
        ? hashes['rules']
        : null;
    if (expectedRulesHash is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(expectedRulesHash)) {
      throw const FormatException('Regel-Hash fehlt oder ist ungültig');
    }
    final rulesHash = await Sha256().hash(utf8.encode(jsonEncode(rules)));
    final actualRulesHash = rulesHash.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    if (actualRulesHash != expectedRulesHash) {
      throw const FormatException('Regel-Hash stimmt nicht überein');
    }
    return VerifiedDataPack(manifest: manifest, payload: payload);
  }
}
