import 'dart:async';

import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/services/reminder_scheduler.dart';

/// One call of [FakeReminderScheduler.schedule].
typedef ScheduledReminder = ({
  ReminderTime time,
  ReminderText text,
  String location,
});

/// A [ReminderScheduler] that records what it is asked to do and answers
/// the permission as the test says.
class FakeReminderScheduler implements ReminderScheduler {
  /// Creates a scheduler; [permission] is what the system says now.
  new({
    this.supported = true,
    this.permission = true,
    this.grantsOnRequest = true,
    this.launchLocation,
  });

  /// Whether [isSupported] is true.
  final bool supported;

  /// Whether the notification permission is given now.
  bool permission;

  /// Whether the system dialog, when asked, gives the permission.
  bool grantsOnRequest;

  /// What [takeLaunchLocation] answers once.
  String? launchLocation;

  /// Every [schedule] call, in order.
  final List<ScheduledReminder> scheduled = [];

  /// How many times [cancel] was called.
  int cancels = 0;

  /// How many times [requestPermission] was called.
  int requests = 0;

  final StreamController<String> _taps = StreamController.broadcast();

  /// The reminder scheduled now, `null` after a cancel or before any.
  ScheduledReminder? get active => _active;
  ScheduledReminder? _active;

  /// Plays a tap on the notification that opens [location].
  void tap(String location) => _taps.add(location);

  @override
  bool get isSupported => supported;

  @override
  Future<bool> isPermissionGranted() async => permission;

  @override
  Future<bool> requestPermission() async {
    requests++;
    if (grantsOnRequest) permission = true;
    return permission;
  }

  @override
  Future<void> schedule({
    required ReminderTime time,
    required ReminderText text,
    required String location,
  }) async {
    final call = (time: time, text: text, location: location);
    scheduled.add(call);
    _active = call;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    _active = null;
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> takeLaunchLocation() async {
    final location = launchLocation;
    launchLocation = null;
    return location;
  }
}
