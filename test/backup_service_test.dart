import 'dart:convert';
import 'dart:typed_data';

import 'package:carepilot/core/security/backup_data_source.dart';
import 'package:carepilot/core/security/backup_service.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('encrypted backup round-trips and rejects a wrong passphrase', () async {
    final source = _MemoryBackupSource({
      'profiles': [
        {'id': 'private-profile', 'goal': 'Wohlbefinden'},
      ],
    });
    final service = BackupService(
      source,
      keyDerivation: Argon2id(
        parallelism: 1,
        memory: 16 * 1024,
        iterations: 1,
        hashLength: 32,
      ),
    );
    final bytes = await service.export('eine sichere passphrase');
    expect(String.fromCharCodes(bytes), isNot(contains('private-profile')));
    expect(
      (jsonDecode(utf8.decode(bytes)) as Map<String, Object?>)['version'],
      BackupService.formatVersion,
    );

    source.imported = null;
    await service.import(bytes, 'eine sichere passphrase');
    expect(source.imported!['profiles'], isNotEmpty);
    await expectLater(
      service.import(bytes, 'falsche passphrase 123'),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });

  test(
    'imports authenticated legacy v1 backups with their original AAD',
    () async {
      const passphrase = 'eine sichere passphrase';
      final source = _MemoryBackupSource({
        'medications': [
          {'id': 'legacy-plan', 'name': 'Legacy supplement'},
        ],
      });
      final service = BackupService(
        source,
        keyDerivation: _testKeyDerivation(),
      );
      final legacyBytes = await _encryptedBackup(
        version: 1,
        data: source.data,
        passphrase: passphrase,
      );

      await service.import(legacyBytes, passphrase);

      expect(source.importCalls, 1);
      expect(source.imported!['medications'], isNotEmpty);
    },
  );

  test('imports authenticated pre-archive v2 backups', () async {
    const passphrase = 'eine sichere passphrase';
    final source = _MemoryBackupSource({
      'medications': [
        {'id': 'v2-plan', 'name': 'Pre-archive supplement'},
      ],
    });
    final service = BackupService(
      source,
      keyDerivation: _testKeyDerivation(),
    );
    final v2Bytes = await _encryptedBackup(
      version: 2,
      data: source.data,
      passphrase: passphrase,
    );

    await service.import(v2Bytes, passphrase);

    expect(source.importCalls, 1);
    expect(source.imported!['medications'], isNotEmpty);
  });

  test('imports authenticated archive-bearing v3 backups', () async {
    const passphrase = 'eine sichere passphrase';
    final source = _MemoryBackupSource({
      'medications': [
        {
          'id': 'archived-plan',
          'name': 'Archived supplement',
          'archived_at': '2026-07-19T12:00:00.000Z',
        },
      ],
    });
    final service = BackupService(source, keyDerivation: _testKeyDerivation());
    final v3Bytes = await _encryptedBackup(
      version: 3,
      data: source.data,
      passphrase: passphrase,
    );

    await service.import(v3Bytes, passphrase);

    expect(source.importCalls, 1);
    expect(source.imported!['medications'], isNotEmpty);
  });

  test(
    'imports authenticated food-alias-bearing v4 backups',
    () async {
      const passphrase = 'eine sichere passphrase';
      final source = _MemoryBackupSource({
        'food_user_aliases': [
          {
            'food_id': 'food-oats',
            'normalized_alias': 'haferflocken',
            'display_alias': 'Haferflocken',
          },
        ],
      });
      final service = BackupService(
        source,
        keyDerivation: _testKeyDerivation(),
      );
      final v4Bytes = await _encryptedBackup(
        version: 4,
        data: source.data,
        passphrase: passphrase,
      );

      await service.import(v4Bytes, passphrase);

      expect(source.imported!['food_user_aliases'], [
        {
          'food_id': 'food-oats',
          'normalized_alias': 'haferflocken',
          'display_alias': 'Haferflocken',
        },
      ]);
    },
  );

  test(
    'unsupported eating-profile history exports on the v9 compatibility boundary',
    () async {
      final source = _MemoryBackupSource({
        'shopping_guard_scans': [
          {
            'id': 'cross-check-1',
            'basis': 'crossCheckedProductAndLabel',
            'combined_product_verdict': 'unclear',
            'combined_label_verdict': 'unclear',
            'combined_capture_binding': null,
            'combined_capture_attestation_fingerprint': null,
            'unsupported_eating_profile': 1,
          },
        ],
      });
      final service = BackupService(
        source,
        keyDerivation: _testKeyDerivation(),
      );

      final bytes = await service.export('eine sichere passphrase');
      final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;

      expect(envelope['version'], BackupService.formatVersion);
      expect(envelope['version'], 9);
      // An v8 reader rejects this envelope before decryption/import because its
      // version is outside that reader's supported compatibility set.
      expect(envelope['version'], greaterThan(8));

      await service.import(bytes, 'eine sichere passphrase');

      expect(source.imported!['shopping_guard_scans'], [
        {
          'id': 'cross-check-1',
          'basis': 'crossCheckedProductAndLabel',
          'combined_product_verdict': 'unclear',
          'combined_label_verdict': 'unclear',
          'combined_capture_binding': null,
          'combined_capture_attestation_fingerprint': null,
          'unsupported_eating_profile': 1,
        },
      ]);
    },
  );

  test('imports authenticated v6 cross-check backups', () async {
    const passphrase = 'eine sichere passphrase';
    final source = _MemoryBackupSource({
      'shopping_guard_scans': [
        {
          'id': 'v6-cross-check',
          'basis': 'crossCheckedProductAndLabel',
          'combined_product_verdict': 'unclear',
          'combined_label_verdict': 'unclear',
        },
      ],
    });
    final service = BackupService(source, keyDerivation: _testKeyDerivation());
    final legacyBytes = await _encryptedBackup(
      version: 6,
      data: source.data,
      passphrase: passphrase,
    );

    await service.import(legacyBytes, passphrase);

    expect(source.importCalls, 1);
    expect(source.imported!['shopping_guard_scans'], source.data['shopping_guard_scans']);
  });

  test('imports authenticated v7 capture-binding backups', () async {
    const passphrase = 'eine sichere passphrase';
    final source = _MemoryBackupSource({
      'shopping_guard_scans': [
        {
          'id': 'v7-cross-check',
          'basis': 'crossCheckedProductAndLabel',
          'combined_product_verdict': 'unclear',
          'combined_label_verdict': 'unclear',
          'combined_capture_binding': 'userAttestedSamePackage',
        },
      ],
    });
    final service = BackupService(source, keyDerivation: _testKeyDerivation());
    final legacyBytes = await _encryptedBackup(
      version: 7,
      data: source.data,
      passphrase: passphrase,
    );

    await service.import(legacyBytes, passphrase);

    expect(source.importCalls, 1);
    expect(
      source.imported!['shopping_guard_scans'],
      source.data['shopping_guard_scans'],
    );
  });

  test('imports authenticated v8 proof-bound capture-attestation backups',
      () async {
    const passphrase = 'eine sichere passphrase';
    final source = _MemoryBackupSource({
      'shopping_guard_scans': [
        {
          'id': 'v8-cross-check',
          'basis': 'crossCheckedProductAndLabel',
          'combined_product_verdict': 'unclear',
          'combined_label_verdict': 'unclear',
          'combined_capture_attestation_fingerprint': null,
        },
      ],
    });
    final service = BackupService(source, keyDerivation: _testKeyDerivation());
    final legacyBytes = await _encryptedBackup(
      version: 8,
      data: source.data,
      passphrase: passphrase,
    );

    await service.import(legacyBytes, passphrase);

    expect(source.importCalls, 1);
    expect(
      source.imported!['shopping_guard_scans'],
      source.data['shopping_guard_scans'],
    );
  });

  test('imports authenticated quick-nutrition-bearing v5 backups', () async {
    const passphrase = 'eine sichere passphrase';
    final source = _MemoryBackupSource({
      'quick_nutrition_entries': [
        {
          'meal_id': 'meal-1',
          'energy_kcal': 540.0,
          'protein_g': null,
          'carbs_g': 50.0,
          'fat_g': 18.0,
        },
      ],
    });
    final service = BackupService(source, keyDerivation: _testKeyDerivation());
    final v5Bytes = await _encryptedBackup(
      version: 5,
      data: source.data,
      passphrase: passphrase,
    );

    await service.import(v5Bytes, passphrase);

    expect(source.importCalls, 1);
    expect(
      source.imported!['quick_nutrition_entries'],
      source.data['quick_nutrition_entries'],
    );
  });

  test('rejects a valid future envelope before repository import', () async {
    const passphrase = 'eine sichere passphrase';
    final source = _MemoryBackupSource({
      'medications': [
        {'id': 'future-plan', 'name': 'Future supplement'},
      ],
    });
    final service = BackupService(source, keyDerivation: _testKeyDerivation());
    final futureBytes = await _encryptedBackup(
      version: BackupService.formatVersion + 1,
      data: source.data,
      passphrase: passphrase,
    );

    await expectLater(
      service.import(futureBytes, passphrase),
      throwsFormatException,
    );

    expect(source.importCalls, 0);
    expect(source.imported, isNull);
  });

  test('rejects unsafe key-derivation parameters before deriving', () async {
    final service = BackupService(
      _MemoryBackupSource(const {}),
      keyDerivation: Argon2id(
        parallelism: 1,
        memory: 16 * 1024,
        iterations: 1,
        hashLength: 32,
      ),
    );
    final bytes = await service.export('eine sichere passphrase');
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    final kdf = envelope['kdf']! as Map<String, Object?>;
    kdf['memory'] = 1024 * 1024 * 1024;

    await expectLater(
      service.import(
        Uint8List.fromList(utf8.encode(jsonEncode(envelope))),
        'eine sichere passphrase',
      ),
      throwsFormatException,
    );
  });

  test('encrypted backups keep saved Shopping Guard reviews opaque', () async {
    final source = _MemoryBackupSource({
      'shopping_guard_scans': [
        {
          'id': 'scan-1',
          'product_name': 'Private Haferdrink',
          'label_text': 'Zutaten: Hafer',
        },
      ],
    });
    final service = BackupService(
      source,
      keyDerivation: Argon2id(
        parallelism: 1,
        memory: 16 * 1024,
        iterations: 1,
        hashLength: 32,
      ),
    );

    final bytes = await service.export('eine sichere passphrase');

    expect(String.fromCharCodes(bytes), isNot(contains('Private Haferdrink')));
    source.imported = null;
    await service.import(bytes, 'eine sichere passphrase');
    expect(source.imported!['shopping_guard_scans'], isNotEmpty);
  });

  test(
    'export rejects an encoded envelope larger than the import limit',
    () async {
      final service = BackupService(
        _MemoryBackupSource({
          'profiles': [
            {'id': List<String>.filled(100, 'x').join()},
          ],
        }),
        keyDerivation: Argon2id(
          parallelism: 1,
          memory: 16 * 1024,
          iterations: 1,
          hashLength: 32,
        ),
        // The clear JSON fits this test limit, while the encrypted, base64 JSON
        // envelope does not. Export must not create a file import would reject.
        maximumBytes: 512,
      );

      await expectLater(
        service.export('eine sichere passphrase'),
        throwsFormatException,
      );
    },
  );
}

class _MemoryBackupSource implements BackupDataSource {
  _MemoryBackupSource(this.data);

  final Map<String, List<Map<String, Object?>>> data;
  Map<String, Object?>? imported;
  var importCalls = 0;

  @override
  Future<Map<String, List<Map<String, Object?>>>> exportAll() async => data;

  @override
  Future<void> importAll(Map<String, Object?> payload) async {
    importCalls++;
    imported = payload;
  }
}

Argon2id _testKeyDerivation() =>
    Argon2id(parallelism: 1, memory: 16 * 1024, iterations: 1, hashLength: 32);

Future<Uint8List> _encryptedBackup({
  required int version,
  required Map<String, List<Map<String, Object?>>> data,
  required String passphrase,
}) async {
  final keyDerivation = _testKeyDerivation();
  final salt = List<int>.generate(16, (index) => index);
  final nonce = List<int>.generate(12, (index) => index + 16);
  final key = await keyDerivation.deriveKey(
    secretKey: SecretKey(utf8.encode(passphrase)),
    nonce: salt,
  );
  final cipher = AesGcm.with256bits();
  final secretBox = await cipher.encrypt(
    utf8.encode(
      jsonEncode({
        'format': BackupService.format,
        'version': version,
        'exportedAt': DateTime.utc(2026, 7, 19).toIso8601String(),
        'data': data,
      }),
    ),
    secretKey: key,
    nonce: nonce,
    aad: utf8.encode('${BackupService.format}:$version'),
  );
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'format': BackupService.format,
        'version': version,
        'kdf': {
          'algorithm': 'argon2id',
          'parallelism': keyDerivation.parallelism,
          'memory': keyDerivation.memory,
          'iterations': keyDerivation.iterations,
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
