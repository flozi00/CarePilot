import 'package:local_auth/local_auth.dart';

class AppLockService {
  AppLockService({LocalAuthentication? authentication})
    : _authentication = authentication ?? LocalAuthentication();

  final LocalAuthentication _authentication;
  bool _unlocked = false;

  bool get isUnlocked => _unlocked;

  Future<bool> isSupported() async {
    try {
      return await _authentication.isDeviceSupported();
    } on LocalAuthException {
      return false;
    }
  }

  Future<bool> authenticate() async {
    try {
      if (!await isSupported()) return false;
      _unlocked = await _authentication.authenticate(
        localizedReason: 'CarePilot mit der Gerätesperre entsperren',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return _unlocked;
    } on LocalAuthException {
      _unlocked = false;
      return false;
    }
  }

  void lock() => _unlocked = false;
}
