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

/// How this device can have the daily reminder (FR-24).
enum ReminderMode {
  /// No reminder here: the settings row is hidden (a platform without one,
  /// tests, or a web build without a Web Push key).
  none,

  /// A local notification, which works offline (Android, Story 12.2).
  local,

  /// A Web Push the server sends at the time (web, Story 12.3): best effort,
  /// it may be late or not arrive, and needs the network.
  webPush,

  /// Safari on an iPhone that has not added the app to the Home Screen: iOS
  /// gives Web Push to Home Screen apps only. The row shows, switched off,
  /// with the steps to add it.
  needsHomeScreen,

  /// A browser that cannot receive Web Push (iOS before 16.4, or no push
  /// support). The row shows, switched off, with the reason.
  unsupportedBrowser,
}

/// The Web Push registration of this device: what the server needs to send
/// the reminder. Never logged or reported.
@immutable
final class PushRegistration {
  /// Creates the registration.
  const new({required this.token, this.timeZone});

  /// The Web Push token (FCM) of this browser.
  final String token;

  /// The IANA time zone of this device, `null` when unknown.
  final String? timeZone;
}

/// The daily reminder of this device (FR-24): on Android one local
/// notification a day that works offline (Story 12.2), on the web a Web Push
/// the server sends (Story 12.3), and the taps on it.
///
/// Every method never throws; one that cannot do its work does nothing and
/// says so in its result.
abstract interface class ReminderScheduler {
  /// How this device can have the reminder.
  ReminderMode get mode;

  /// Whether the reminder can be turned on here ([ReminderMode.local] or
  /// [ReminderMode.webPush]).
  bool get isSupported;

  /// The Web Push registration of this browser, made now when the
  /// permission is given; `null` on a platform without Web Push or when it
  /// cannot be made. Safe to call again: the token stays the same until the
  /// browser changes it.
  Future<PushRegistration?> registerPush();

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

  /// Cancels the reminder (on the web: drops this browser's Web Push token).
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
  ReminderMode get mode => ReminderMode.none;

  @override
  bool get isSupported => false;

  @override
  Future<PushRegistration?> registerPush() async => null;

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
