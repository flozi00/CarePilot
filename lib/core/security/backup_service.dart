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
  }) : _keyDerivation =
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
  static const formatVersion = 1;

  final BackupDataSource _repository;
  final Argon2id _keyDerivation;
  final AesGcm _cipher;
  final Random _random;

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
    final secretBox = await _cipher.encrypt(
      payload,
      secretKey: key,
      nonce: nonce,
      aad: utf8.encode('$format:$formatVersion'),
    );
    return Uint8List.fromList(
      utf8.encode(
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
      ),
    );
  }

  Future<void> import(Uint8List bytes, String passphrase) async {
    _validatePassphrase(passphrase);
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    if (envelope['format'] != format || envelope['version'] != formatVersion) {
      throw const FormatException('Unbekanntes CarePilot-Backupformat');
    }
    final kdf = envelope['kdf']! as Map<String, Object?>;
    if (kdf['algorithm'] != 'argon2id' || envelope['cipher'] != 'aes-256-gcm') {
      throw const FormatException('Nicht unterstützte Backup-Verschlüsselung');
    }
    final salt = base64Decode(envelope['salt']! as String);
    final algorithm = Argon2id(
      parallelism: kdf['parallelism']! as int,
      memory: kdf['memory']! as int,
      iterations: kdf['iterations']! as int,
      hashLength: 32,
    );
    final key = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
    final clearText = await _cipher.decrypt(
      SecretBox(
        base64Decode(envelope['cipherText']! as String),
        nonce: base64Decode(envelope['nonce']! as String),
        mac: Mac(base64Decode(envelope['mac']! as String)),
      ),
      secretKey: key,
      aad: utf8.encode('$format:$formatVersion'),
    );
    final document = jsonDecode(utf8.decode(clearText)) as Map<String, Object?>;
    if (document['format'] != format || document['version'] != formatVersion) {
      throw const FormatException('Ungültiger Backup-Inhalt');
    }
    await _repository.importAll(document['data']! as Map<String, Object?>);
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
}
