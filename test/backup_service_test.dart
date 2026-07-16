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
        memory: 32,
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
