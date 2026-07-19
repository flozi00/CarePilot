import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'backup_data_source.dart';

class BackupService {
  BackupService(
    this._repository, {
    Argon2id? keyDerivation,
    AesGcm? cipher,
    Random? random,
    int? maximumBytes,
  }) : _maximumBytes = _boundedMaximumBytes(maximumBytes),
       _keyDerivation =
           keyDerivation ??
           Argon2id(
             parallelism: 2,
             memory: 64 * 1024,
             iterations: 3,
             hashLength: 32,
           ),
       _cipher = cipher ?? AesGcm.with256bits(),
       _random = random ?? Random.secure();

  static const format = 'carepilot-backup';
  // Version 6 adds Shopping Guard cross-check records and their combined
  // source-evidence columns. Version 7 adds the same-package capture-binding
  // column. Version 8 adds its proof-bound attestation fingerprint. Version 9
  // adds the unsupported-eating-profile history snapshot. Keep each outside
  // the preceding compatibility boundary so older clients reject before
  // attempting a restore with unknown database columns.
  // Earlier ciphertext remains readable because every version uses
  // version-specific AAD.
  static const formatVersion = 9;
  static const _legacyFormatVersion = 1;
  static const _preArchiveFormatVersion = 2;
  static const _archiveFormatVersion = 3;
  static const _foodAliasFormatVersion = 4;
  static const _quickNutritionFormatVersion = 5;
  static const _crossCheckedShoppingFormatVersion = 6;
  static const _captureBindingFormatVersion = 7;
  static const _proofBoundCaptureAttestationFormatVersion = 8;
  static const _supportedFormatVersions = <int>{
    _legacyFormatVersion,
    _preArchiveFormatVersion,
    _archiveFormatVersion,
    _foodAliasFormatVersion,
    _quickNutritionFormatVersion,
    _crossCheckedShoppingFormatVersion,
    _captureBindingFormatVersion,
    _proofBoundCaptureAttestationFormatVersion,
    formatVersion,
  };

  /// Default encrypted-document ceiling. Dense health histories rely on this
  /// byte bound instead of an arbitrary row count.
  static const maximumBackupBytes = 512 * 1024 * 1024;

  final BackupDataSource _repository;
  final int _maximumBytes;
  final Argon2id _keyDerivation;
  final AesGcm _cipher;
  final Random _random;

  static int _boundedMaximumBytes(int? value) {
    final maximum = value ?? maximumBackupBytes;
    if (maximum < 1 || maximum > maximumBackupBytes) {
      throw ArgumentError.value(
        value,
        'maximumBytes',
        'must be between 1 and $maximumBackupBytes',
      );
    }
    return maximum;
  }

  Future<Uint8List> export(String passphrase) async {
    _validatePassphrase(passphrase);
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final key = await _deriveKey(passphrase, salt);
    final payload = utf8.encode(
      jsonEncode({
        'format': format,
        'version': formatVersion,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'data': await _repository.exportAll(),
      }),
    );
    if (payload.length > _maximumBytes) {
      throw const FormatException('Backup überschreitet die Größenbegrenzung');
    }
    final secretBox = await _cipher.encrypt(
      payload,
      secretKey: key,
      nonce: nonce,
      aad: utf8.encode('$format:$formatVersion'),
    );
    final encodedEnvelope = utf8.encode(
      jsonEncode({
        'format': format,
        'version': formatVersion,
        'kdf': {
          'algorithm': 'argon2id',
          'parallelism': _keyDerivation.parallelism,
          'memory': _keyDerivation.memory,
          'iterations': _keyDerivation.iterations,
        },
        'cipher': 'aes-256-gcm',
        'salt': base64Encode(salt),
        'nonce': base64Encode(secretBox.nonce),
        'cipherText': base64Encode(secretBox.cipherText),
        'mac': base64Encode(secretBox.mac.bytes),
      }),
    );
    if (encodedEnvelope.length > _maximumBytes) {
      throw const FormatException('Backup überschreitet die Größenbegrenzung');
    }
    return Uint8List.fromList(encodedEnvelope);
  }

  Future<void> import(Uint8List bytes, String passphrase) async {
    _validatePassphrase(passphrase);
    if (bytes.length > _maximumBytes) {
      throw const FormatException('Backup überschreitet die Größenbegrenzung');
    }
    final decodedEnvelope = jsonDecode(utf8.decode(bytes));
    if (decodedEnvelope is! Map<String, Object?>) {
      throw const FormatException('Ungültiger Backup-Umschlag');
    }
    final envelope = decodedEnvelope;
    if (envelope['format'] != format) {
      throw const FormatException('Unbekanntes CarePilot-Backupformat');
    }
    // Validate this before deriving a key or touching the repository. An app
    // must never replace local data with a backup whose schema it cannot
    // faithfully preserve.
    final version = _supportedFormatVersion(envelope['version']);
    final kdfValue = envelope['kdf'];
    if (kdfValue is! Map<String, Object?>) {
      throw const FormatException('Ungültige Schlüsselableitung');
    }
    final kdf = kdfValue;
    if (kdf['algorithm'] != 'argon2id' || envelope['cipher'] != 'aes-256-gcm') {
      throw const FormatException('Nicht unterstützte Backup-Verschlüsselung');
    }
    final parallelism = _boundedInteger(kdf, 'parallelism', 1, 4);
    final memory = _boundedInteger(kdf, 'memory', 16 * 1024, 128 * 1024);
    final iterations = _boundedInteger(kdf, 'iterations', 1, 10);
    final salt = _decodeBytes(envelope, 'salt', expectedLength: 16);
    final nonce = _decodeBytes(envelope, 'nonce', expectedLength: 12);
    final mac = _decodeBytes(envelope, 'mac', expectedLength: 16);
    final cipherText = _decodeBytes(envelope, 'cipherText');
    final algorithm = Argon2id(
      parallelism: parallelism,
      memory: memory,
      iterations: iterations,
      hashLength: 32,
    );
    final key = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
    final clearText = await _cipher.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
      secretKey: key,
      aad: utf8.encode('$format:$version'),
    );
    final decodedDocument = jsonDecode(utf8.decode(clearText));
    if (decodedDocument is! Map<String, Object?>) {
      throw const FormatException('Ungültiger Backup-Inhalt');
    }
    final document = decodedDocument;
    if (document['format'] != format || document['version'] != version) {
      throw const FormatException('Ungültiger Backup-Inhalt');
    }
    final data = document['data'];
    if (data is! Map<String, Object?>) {
      throw const FormatException('Ungültige Backup-Daten');
    }
    await _repository.importAll(data);
  }

  Future<SecretKey> _deriveKey(String passphrase, List<int> salt) =>
      _keyDerivation.deriveKey(
        secretKey: SecretKey(utf8.encode(passphrase)),
        nonce: salt,
      );

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256));

  void _validatePassphrase(String value) {
    if (value.length < 12) {
      throw ArgumentError.value(
        value,
        'passphrase',
        'must contain at least 12 characters',
      );
    }
  }

  int _boundedInteger(
    Map<String, Object?> source,
    String key,
    int minimum,
    int maximum,
  ) {
    final value = source[key];
    if (value is! int || value < minimum || value > maximum) {
      throw FormatException('Ungültiger Parameter: $key');
    }
    return value;
  }

  int _supportedFormatVersion(Object? value) {
    if (value is! int || !_supportedFormatVersions.contains(value)) {
      throw const FormatException('Unbekanntes CarePilot-Backupformat');
    }
    return value;
  }

  List<int> _decodeBytes(
    Map<String, Object?> source,
    String key, {
    int? expectedLength,
  }) {
    final encoded = source[key];
    if (encoded is! String) throw FormatException('Ungültiges Feld: $key');
    final bytes = base64Decode(encoded);
    if (expectedLength != null && bytes.length != expectedLength) {
      throw FormatException('Ungültige Länge: $key');
    }
    return bytes;
  }
}
