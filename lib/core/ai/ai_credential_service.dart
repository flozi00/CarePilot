import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AiCredentialService {
  AiCredentialService({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
              synchronizable: false,
              accountName: 'com.carepilot.mobile.ai',
            ),
          );

  static const _keyName = 'carepilot.ai.api-key.v1';
  final FlutterSecureStorage _storage;

  Future<String?> read() => _storage.read(key: _keyName);

  Future<bool> exists() async => (await read())?.isNotEmpty == true;

  Future<void> write(String value) async {
    final normalized = value.trim();
    if (normalized.length < 8 || normalized.length > 4096) {
      throw ArgumentError.value(value, 'value', 'invalid API key');
    }
    await _storage.write(key: _keyName, value: normalized);
  }

  Future<void> destroy() => _storage.delete(key: _keyName);
}
