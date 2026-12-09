import 'package:meta/meta.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';

/// The words of the reminder notification, in the language of the app. They
/// never carry an amount or the name of an account or fund (AD-15).
@immutable
final class ReminderText {
  /// Creates the text.
  const new({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.channelName,
  });

  /// The title of the notification.
  final String title;

  /// The body of the notification.
  final String body;

  /// The label of its one button, "Ghi ngay".
  final String actionLabel;

  /// The name of the notification channel the system settings show.
  final String channelName;

  @override
  bool operator ==(Object other) =>
      other is ReminderText &&
      other.title == title &&
      other.body == body &&
      other.actionLabel == actionLabel &&
      other.channelName == channelName;

  @override
  int get hashCode => Object.hash(title, body, actionLabel, channelName);
}

/// The daily reminder of this device (FR-24, Story 12.2): one local
/// notification a day that works offline, and the taps on it.
///
/// Every method never throws; one that cannot do its work does nothing and
/// says so in its result.
abstract interface class ReminderScheduler {
  /// Whether this platform has local reminders (Android). The settings row
  /// shows only when it does.
  bool get isSupported;

  /// Whether the system lets the app show notifications now.
  Future<bool> isPermissionGranted();

  /// Asks the system for the notification permission and says whether it was
  /// given. A permission denied before is not asked again.
  Future<bool> requestPermission();

  /// Schedules the reminder every day at [time] (the device's time zone),
  /// replacing the one scheduled before. Tapping it, or its button, sends
  /// [location] to [taps]. Offline-safe and inexact: it may come a little
  /// late and needs no exact alarm permission.
  Future<void> schedule({
    required ReminderTime time,
    required ReminderText text,
    required String location,
  });

  /// Cancels the reminder.
  Future<void> cancel();

  /// The locations of the notifications tapped while the app runs.
  Stream<String> get taps;

  /// The location of the notification that started the app, once; `null`
  /// when none did or it was taken already.
  Future<String?> takeLaunchLocation();
}

/// [ReminderScheduler] of a platform that has no local reminders (web, and
/// tests until they override it).
class NoReminderScheduler implements ReminderScheduler {
  /// Creates the scheduler.
  const new();

  @override
  bool get isSupported => false;

  @override
  Future<bool> isPermissionGranted() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> schedule({
    required ReminderTime time,
    required ReminderText text,
    required String location,
  }) async {}

  @override
  Future<void> cancel() async {}

  @override
  Stream<String> get taps => const Stream.empty();

  @override
  Future<String?> takeLaunchLocation() async => null;
}
