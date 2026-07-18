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

    source.imported = null;
    await service.import(bytes, 'eine sichere passphrase');
    expect(source.imported!['profiles'], isNotEmpty);
    await expectLater(
      service.import(bytes, 'falsche passphrase 123'),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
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

  @override
  Future<Map<String, List<Map<String, Object?>>>> exportAll() async => data;

  @override
  Future<void> importAll(Map<String, Object?> payload) async {
    imported = payload;
  }
}
