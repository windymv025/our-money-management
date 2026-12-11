/// Unlocks the app with the device's biometrics (FR-2, Story 12.1): the
/// fingerprint or face on Android, WebAuthn on the web where the browser has
/// it. The app lock stays a cover screen: the PIN always works too.
abstract interface class BiometricAuthenticator {
  /// Whether this device can unlock with biometrics right now.
  Future<bool> isAvailable();

  /// Sets biometrics up, once, when the user turns them on; `true` when the
  /// device accepted. Never throws.
  Future<bool> enroll();

  /// Asks the user to unlock; `true` only when the device confirmed.
  /// Never throws.
  Future<bool> authenticate({required String reason});

  /// Forgets what [enroll] set up.
  Future<void> forget();
}

/// [BiometricAuthenticator] of a device that has none.
class NoBiometricAuthenticator implements BiometricAuthenticator {
  /// Creates the authenticator.
  const new();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<bool> enroll() async => false;

  @override
  Future<bool> authenticate({required String reason}) async => false;

  @override
  Future<void> forget() async {}
}
