import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart'
    show SaveSettingsFailedError, saveSettingsFailedReason, usersCollection;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';
import 'package:our_money/domain/reminders/reminder_settings_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Sub-collection of `users/{uid}` with one document per device.
const String devicesCollection = 'devices';

/// Field of `users/{uid}/devices/{deviceId}`: whether the reminder is on.
const String reminderEnabledField = 'reminder_enabled';

/// Field of `users/{uid}/devices/{deviceId}`: the hour, 0 to 23.
const String reminderHourField = 'reminder_hour';

/// Field of `users/{uid}/devices/{deviceId}`: the minute, 0 to 59.
const String reminderMinuteField = 'reminder_minute';

/// Field of `users/{uid}/devices/{deviceId}`: the Web Push token (web only,
/// Story 12.3).
const String pushTokenField = 'push_token';

/// Field of `users/{uid}/devices/{deviceId}`: the IANA time zone of the
/// device (web only, Story 12.3).
const String timeZoneField = 'time_zone';

/// Field of `users/{uid}/devices/{deviceId}`: whether this browser gets the
/// notifications from OurMoney (web only, Story 12.9).
const String announcementsEnabledField = 'announcements_enabled';

/// The [ReminderSettings] in the data of a device document (`null` when it
/// does not exist). A missing or invalid field reads as its default.
ReminderSettings reminderSettingsFrom(Map<String, Object?>? data) {
  if (data == null) return ReminderSettings.off;
  return ReminderSettings(
    enabled: data[reminderEnabledField] == true,
    time:
        ReminderTime.tryCreate(
          data[reminderHourField],
          data[reminderMinuteField],
        ) ??
        ReminderTime.defaultTime,
    pushToken: _text(data[pushTokenField]),
    timeZone: _text(data[timeZoneField]),
    announcementsEnabled: switch (data[announcementsEnabledField]) {
      final bool value => value,
      _ => null,
    },
  );
}

String? _text(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

/// [ReminderSettingsRepository] on `users/{uid}/devices/{deviceId}`.
///
/// Each save merges the reminder fields only (`set` with merge: the three of
/// Story 12.2, and the token and time zone when given), so fields written by
/// the server stay. A refused write fails with
/// [SyncRejectedFailure] and goes to [reporter] as a
/// [SaveSettingsFailedError] with the error code only (AD-15). Never throws.
class FirestoreReminderSettingsRepository
    implements ReminderSettingsRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [SaveSettingsFailedError] for every refused save.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _doc(String uid, String deviceId) =>
      _firestore
          .collection(usersCollection)
          .doc(uid)
          .collection(devicesCollection)
          .doc(deviceId);

  @override
  Stream<ReminderSettings> watch(String uid, String deviceId) {
    final Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots;
    try {
      snapshots = _doc(uid, deviceId).snapshots();
    } on Object catch (error, stack) {
      return Stream.error(error, stack);
    }
    return snapshots.map((snapshot) => reminderSettingsFrom(snapshot.data()));
  }

  @override
  Future<Result<void, Failure>> save(
    String uid,
    String deviceId,
    ReminderSettings settings,
  ) async {
    try {
      await _doc(uid, deviceId).set({
        reminderEnabledField: settings.enabled,
        reminderHourField: settings.time.hour,
        reminderMinuteField: settings.time.minute,
        if (settings.pushToken != null) pushTokenField: settings.pushToken,
        if (settings.timeZone != null) timeZoneField: settings.timeZone,
        if (settings.announcementsEnabled != null)
          announcementsEnabledField: settings.announcementsEnabled,
      }, SetOptions(merge: true));
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(SaveSettingsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Future<Result<void, Failure>> clearPushToken(
    String uid,
    String deviceId,
  ) async {
    try {
      await _doc(uid, deviceId).update({pushTokenField: FieldValue.delete()});
      return const Ok(null);
    } on FirebaseException catch (error) {
      // No document yet: there is no token to remove.
      if (error.code == 'not-found') return const Ok(null);
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(SaveSettingsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              SaveSettingsFailedError(code),
              StackTrace.current,
              reason: saveSettingsFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the settings screen.
    }
  }
}
