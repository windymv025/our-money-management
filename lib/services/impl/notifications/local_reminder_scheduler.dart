import 'dart:async';

import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/services/impl/notifications/notification_plugin.dart';
import 'package:our_money/services/reminder_scheduler.dart';

/// The ID of the daily reminder notification: one reminder per device, so
/// scheduling again replaces it and never doubles it.
const int reminderNotificationId = 1201;

/// [ReminderScheduler] over a `NotificationPlugin` (Android, Story 12.2).
///
/// The plugin starts at the first call that needs it. Every call that fails
/// does nothing (a failed schedule means no reminder, never a crash).
class LocalReminderScheduler implements ReminderScheduler {
  /// Creates the scheduler over the plugin adapter.
  new(this._plugin);

  final NotificationPlugin _plugin;
  final StreamController<String> _taps = StreamController.broadcast();
  Future<bool>? _ready;
  bool _launchTaken = false;

  Future<bool> _init() => _ready ??= () async {
    try {
      await _plugin.initialize((payload) {
        if (payload != null && payload.isNotEmpty && !_taps.isClosed) {
          _taps.add(payload);
        }
      });
      return true;
    } on Object {
      return false;
    }
  }();

  @override
  ReminderMode get mode => ReminderMode.local;

  @override
  bool get isSupported => true;

  @override
  Future<PushRegistration?> registerPush() async => null;

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<bool> isPermissionGranted() async {
    try {
      return await _init() && await _plugin.areEnabled();
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      return await _init() && await _plugin.requestPermission();
    } on Object {
      return false;
    }
  }

  @override
  Future<void> schedule({
    required ReminderTime time,
    required ReminderText text,
    required String location,
  }) async {
    try {
      if (!await _init()) return;
      await _plugin.scheduleDaily(
        id: reminderNotificationId,
        hour: time.hour,
        minute: time.minute,
        title: text.title,
        body: text.body,
        actionLabel: text.actionLabel,
        channelName: text.channelName,
        payload: location,
      );
    } on Object {
      // No reminder this time; the next entry into the app schedules again.
    }
  }

  @override
  Future<void> cancel() async {
    try {
      if (!await _init()) return;
      await _plugin.cancel(reminderNotificationId);
    } on Object {
      // Nothing to cancel, or the plugin is not there.
    }
  }

  @override
  Future<String?> takeLaunchLocation() async {
    if (_launchTaken) return null;
    try {
      if (!await _init()) return null;
      _launchTaken = true;
      final payload = await _plugin.launchPayload();
      return payload == null || payload.isEmpty ? null : payload;
    } on Object {
      return null;
    }
  }
}
