/// Push notifications on this device.
///
/// Sign-out removes this device's push token while the user is still signed
/// in, so the device gets no more notifications meant for them. Push
/// notifications and their tokens (`users/{uid}/devices`) come with Story
/// 12.3; until then the app uses [NoopPushService].
///
/// Notifications never carry amounts, notes, or account, category or fund
/// names (AD-15).
abstract interface class PushService {
  /// Removes this device's push token for the signed-in user. Never throws.
  Future<void> removeDeviceToken();
}

/// [PushService] while the app has no push notifications: does nothing.
class NoopPushService implements PushService {
  /// Creates the service.
  const new();

  @override
  Future<void> removeDeviceToken() async {}
}
