import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';

/// Where the daily reminder of one user on one device is kept
/// (`users/{uid}/devices/{deviceId}`, Story 12.2): configuration data the
/// client writes directly, never a Command.
abstract interface class ReminderSettingsRepository {
  /// The settings of [deviceId] of user [uid]: [ReminderSettings.off] while
  /// the device has none, then every change. A read error goes on as a
  /// stream error.
  Stream<ReminderSettings> watch(String uid, String deviceId);

  /// Saves [settings]: `reminder_enabled`, `reminder_hour` and
  /// `reminder_minute`, and `push_token` and `time_zone` when the settings
  /// have them (Story 12.3), and `announcements_enabled` when it is set
  /// (Story 12.9). Offline, the write waits in the queue. Fails
  /// with [SyncRejectedFailure] when the server refuses it. Never throws.
  Future<Result<void, Failure>> save(
    String uid,
    String deviceId,
    ReminderSettings settings,
  );

  /// Removes the Web Push token of [deviceId] (the reminder settings stay).
  /// Does nothing when the device has no document. Never throws.
  Future<Result<void, Failure>> clearPushToken(String uid, String deviceId);
}

/// The ID of this device, a UUID v7 made once and kept on the device (not
/// shared between devices, and not secret).
abstract interface class DeviceIdStore {
  /// The ID of this device; made and kept at the first call. Never throws:
  /// when nothing can be kept, a new ID for this run only.
  Future<String> read();
}
