import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:our_money/data/firestore/firestore_household_repository.dart'
    show displaySettingsId, householdsCollection, settingsCollection;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household_settings_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Field of `settings/display`: whether the pickers offer subcategories.
const String subcategoriesEnabledField = 'subcategories_enabled';

/// Fixed `reason` of every [SaveHouseholdSettingsFailedError] report.
const String saveHouseholdSettingsFailedReason =
    'save household settings failed';

/// Reported to the `ErrorReporter` when the server refuses a household
/// settings change. Holds only the error [code], never the value or the
/// household (AD-15).
@immutable
final class SaveHouseholdSettingsFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'SaveHouseholdSettingsFailedError($code)';
}

/// [HouseholdSettingsRepository] on `households/{hid}/settings/display`.
///
/// Each save merges only the field it changes and `server_updated_at`
/// (`set` with merge, so it also creates the document the first time).
/// Offline, the write waits in the Firestore queue, the household stream
/// shows the new value from the cache at once, and the returned future
/// completes when the write reaches the server. A refused write fails with
/// [SyncRejectedFailure] and goes to [reporter] as a
/// [SaveHouseholdSettingsFailedError] with the error code only. Never
/// throws.
class FirestoreHouseholdSettingsRepository
    implements HouseholdSettingsRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [SaveHouseholdSettingsFailedError] for every refused save.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  Future<Result<void, Failure>> setSubcategoriesEnabled(
    String householdId, {
    required bool enabled,
  }) => _save(householdId, displaySettingsId, {
    subcategoriesEnabledField: enabled,
  });

  Future<Result<void, Failure>> _save(
    String householdId,
    String settingId,
    Map<String, Object?> fields,
  ) async {
    try {
      await _firestore
          .collection(householdsCollection)
          .doc(householdId)
          .collection(settingsCollection)
          .doc(settingId)
          .set({
            ...fields,
            'server_updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(SaveHouseholdSettingsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Reports a refused save with the error [code] only: never the
  /// exception, its message or the value (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              SaveHouseholdSettingsFailedError(code),
              StackTrace.current,
              reason: saveHouseholdSettingsFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the settings screen.
    }
  }
}
