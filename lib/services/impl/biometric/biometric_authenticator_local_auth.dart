import 'package:local_auth/local_auth.dart';
import 'package:our_money/services/biometric_authenticator.dart';

/// The `BiometricAuthenticator` of Android: the fingerprint or face the
/// device has enrolled, through `local_auth`. Biometrics only: the PIN of the
/// app lock is the other way in, not the device's own PIN.
BiometricAuthenticator createBiometricAuthenticator() =>
    LocalAuthBiometricAuthenticator(LocalAuthentication());

/// [BiometricAuthenticator] over `local_auth`.
class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  /// Creates the authenticator over [_auth].
  const new(this._auth);

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final types = await _auth.getAvailableBiometrics();
      return types.isNotEmpty;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> enroll() async => true;

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } on Object {
      return false;
    }
  }

  @override
  Future<void> forget() async {}
}
