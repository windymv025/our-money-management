/// The narrow face of `flutter_local_notifications` the reminder needs, so
/// the scheduler is tested with a fake and only [NotificationPlugin]'s
/// adapter touches the real plugin.
abstract interface class NotificationPlugin {
  /// Prepares the plugin; [onSelected] gets the payload of every
  /// notification, or of its button, tapped while the app runs.
  Future<void> initialize(void Function(String? payload) onSelected);

  /// The payload of the notification that started the app, or `null`.
  Future<String?> launchPayload();

  /// Whether the system lets the app show notifications.
  Future<bool> areEnabled();

  /// Asks for the notification permission; whether it was given.
  Future<bool> requestPermission();

  /// Schedules notification [id] every day at [hour]:[minute] of the device's
  /// time zone, inexact, replacing the one with that ID.
  Future<void> scheduleDaily({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required String actionLabel,
    required String channelName,
    required String payload,
  });

  /// Cancels notification [id].
  Future<void> cancel(int id);
}
