/// Hides the app from the recent apps screen and screenshots while the app
/// lock is on (Android `FLAG_SECURE`, AD-15). The lock is a cover screen,
/// not encryption.
abstract interface class SecureWindow {
  /// Turns the protection on or off. Never throws.
  Future<void> setSecure({required bool secure});
}

/// [SecureWindow] of a platform that has none.
class NoSecureWindow implements SecureWindow {
  /// Creates the service.
  const new();

  @override
  Future<void> setSecure({required bool secure}) async {}
}
