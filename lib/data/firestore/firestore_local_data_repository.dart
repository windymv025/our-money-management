import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:our_money/domain/sync/local_data_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Fixed `reason` of every [ClearLocalDataFailedError] report.
const String clearLocalDataFailedReason = 'clear local data failed';

/// Reported to the `ErrorReporter` when the Firestore cache could not be
/// removed at sign-out. Holds only the error [code] (AD-15).
@immutable
final class ClearLocalDataFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of any other error, one that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'ClearLocalDataFailedError($code)';
}

/// [LocalDataRepository] on the Firestore cache (AD-15).
///
/// [clear] calls `terminate()`, then `clearPersistence()`, which needs a
/// terminated instance. On Android the next Firestore use creates a new
/// instance with the same settings (the Emulator host included). On web a
/// terminated instance cannot be used again, so the app reloads the page
/// after sign-out.
///
/// Never throws: a failure goes to [reporter] once as a
/// [ClearLocalDataFailedError] with the error code only, and sign-out goes
/// on.
class FirestoreLocalDataRepository implements LocalDataRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [ClearLocalDataFailedError] when the cache could not be
  /// removed.
  final ErrorReporter? reporter;

  @override
  Future<void> clear() async {
    try {
      final firestore = _firestoreOverride ?? FirebaseFirestore.instance;
      await firestore.terminate();
      await firestore.clearPersistence();
    } on FirebaseException catch (error) {
      _report(error.code);
    } on Object {
      _report(ClearLocalDataFailedError.unexpectedCode);
    }
  }

  /// Reports a failure with the error [code] only: never the exception or
  /// its message (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              ClearLocalDataFailedError(code),
              StackTrace.current,
              reason: clearLocalDataFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break sign-out.
    }
  }
}
