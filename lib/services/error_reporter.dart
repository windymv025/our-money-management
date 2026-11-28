/// Receives every uncaught error of the app (AD-17).
///
/// Attached once at the root of `app/` for Flutter framework errors,
/// `PlatformDispatcher` errors and zone errors. Sending reports out of the
/// device is off until [setCollectionEnabled] is called with `true` after the
/// user consents (Story 1.6).
///
/// Reports never carry amounts, notes, or account, category or fund names
/// (AD-15).
abstract interface class ErrorReporter {
  /// Whether reports are currently sent out of the device.
  bool get isCollectionEnabled;

  /// Turns sending reports out of the device on or off.
  Future<void> setCollectionEnabled({required bool enabled});

  /// Records [error] with its [stack].
  ///
  /// Must never throw.
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  });
}

/// Where reports go once collection is enabled, for example Crashlytics.
abstract interface class ErrorSink {
  /// Sends one report out of the device.
  Future<void> send(
    Object error,
    StackTrace stack, {
    required bool fatal,
    String? reason,
  });
}

/// An [ErrorSink] whose SDK has its own collection switch, for example
/// Crashlytics.
///
/// [ErrorReporter.setCollectionEnabled] turns that switch on and off too, so
/// the SDK collects nothing on its own before consent.
abstract interface class SwitchableErrorSink implements ErrorSink {
  /// Turns collection of the SDK behind this sink on or off.
  Future<void> setCollectionEnabled({required bool enabled});
}
