import 'package:our_money/domain/quick_notification/quick_notification_data.dart';

/// The ongoing quick-record notification (Story 12.6, Android): posted and
/// removed by the native side, which keeps the words it shows so it can post
/// it again after a restart without the app.
///
/// Every method never throws; one that cannot do its work does nothing.
abstract interface class QuickNotification {
  /// Whether this platform has such a notification.
  bool get isSupported;

  /// Whether the user turned it on (kept on this device).
  Future<bool> isEnabled();

  /// Whether the system lets it show: the notification permission is given
  /// and the "Ghi nhanh" channel is not turned off.
  Future<bool> isAllowedBySystem();

  /// Keeps [data], marks the notification as on, and posts it, replacing the
  /// one shown.
  Future<void> show(QuickNotificationData data);

  /// Removes the notification and empties what was kept, marking it off.
  Future<void> cancel();

  /// Opens the notification settings of the app in the system settings.
  Future<void> openSystemSettings();
}

/// [QuickNotification] of a platform that has none (web, iOS, tests until
/// they override it).
class NoQuickNotification implements QuickNotification {
  /// Creates the notification.
  const new();

  @override
  bool get isSupported => false;

  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<bool> isAllowedBySystem() async => false;

  @override
  Future<void> show(QuickNotificationData data) async {}

  @override
  Future<void> cancel() async {}

  @override
  Future<void> openSystemSettings() async {}
}
