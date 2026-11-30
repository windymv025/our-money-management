/// Whether this device has a network connection (FR-20, Story 2.8).
///
/// It feeds the `offline-banner`, the screen-reader announcement of each
/// change, and the check the Firestore repositories run before every
/// Command (AD-5): offline, a Command fails at once with
/// `NetworkRequiredFailure` instead of waiting for the SDK.
///
/// It only tells whether the device has a network at all, not whether the
/// server answers: on a network that "works but goes nowhere" (a captive
/// portal) it says online, and a Command waits for the SDK's timeout. When
/// it cannot tell, it says online, so it never blocks the app by mistake.
///
/// Never logged or reported (AD-15).
abstract interface class ConnectivityService {
  /// Whether the device is online now, then every change. Emits at least
  /// once and never fails.
  Stream<bool> watchOnline();

  /// Whether the device is online now; `true` when it cannot tell.
  Future<bool> isOnline();
}

/// [ConnectivityService] that is always online: the default until
/// `bootstrap` overrides it with the platform's, and the one of tests.
class AlwaysOnlineConnectivityService implements ConnectivityService {
  /// Creates the service.
  const new();

  @override
  Stream<bool> watchOnline() => Stream.value(true);

  @override
  Future<bool> isOnline() async => true;
}
