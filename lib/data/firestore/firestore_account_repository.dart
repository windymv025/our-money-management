import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctions, HttpsCallableOptions;
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/data/firestore/firestore_members_repository.dart'
    show deleteHouseholdFailureFromCode;
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart'
    show usersCollection;
import 'package:our_money/domain/auth/account_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// Name of the Command that deletes the user's account (FR-31, Story 5.4).
const String deleteAccountCommand = 'deleteAccount';

/// How long the app waits for `deleteAccount`, which hard-deletes the data
/// before it answers: clearly longer than its server timeout (540 seconds),
/// so the app never gives up ("Cần mạng") while the server still finishes.
const Duration deleteAccountTimeout = Duration(seconds: 600);

/// Field of `users/{uid}` holding the tombstone of `deleteAccount`.
const String accountDeletedField = 'deleted_at';

/// Fixed `reason` of every [AccountCommandFailedError] report.
const String accountCommandFailedReason = 'account command failed';

/// Reported to the `ErrorReporter` when `deleteAccount` fails for a reason
/// other than the network or a sign-in too old. Holds only the error
/// [code], never the message, the details, a uid, a household ID or a name
/// (AD-15).
@immutable
final class AccountCommandFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseFunctionsException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'AccountCommandFailedError($code)';
}

/// The request data of `deleteAccount`: the new owner chosen per household.
Map<String, Object> deleteAccountPayload(Map<String, String> newOwners) => {
  'new_owners': {...newOwners},
};

/// Whether the data of `users/{uid}` ([data], `null` when the document does
/// not exist) carries the tombstone: [accountDeletedField] holds a value.
bool accountDeletedFrom(Map<String, Object?>? data) =>
    data?[accountDeletedField] != null;

/// [AccountRepository] on Firestore and the `deleteAccount` Command.
///
/// - [watchAccountDeleted] listens to `users/{uid}` ([accountDeletedFrom]),
///   each value once; a read error goes on as a stream error (the settings
///   repository, which reads the same document, reports it).
/// - [deleteAccount] calls `deleteAccount` in [functionsRegion], waiting
///   [deleteAccountTimeout]; an error code becomes a [Failure] like
///   `deleteHousehold`'s ([deleteHouseholdFailureFromCode]: `unauthenticated`
///   is [RecentSignInRequiredFailure]); on web, the SDK's answer to a
///   request that never left the device counts as no connection
///   ([isWebOfflineError]). Offline ([connectivity]) it fails at once with
///   [NetworkRequiredFailure], without calling the Command.
///
/// Never throws. A Command failure other than the network or a sign-in too
/// old goes to [reporter] as an [AccountCommandFailedError] with the code
/// only.
class FirestoreAccountRepository implements AccountRepository {
  /// Creates the repository. [firestore] and [functions] default to the
  /// instances of the default Firebase app, read only when needed; [isWeb]
  /// to whether the app runs on web.
  new({
    this.reporter,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    this.isWeb = kIsWeb,
    this.connectivity,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions;

  /// Checked before the Command ([mayReachCommands]); `null` checks
  /// nothing.
  final ConnectivityService? connectivity;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;

  /// Receives the Command failures, with their error code only.
  final ErrorReporter? reporter;

  /// Whether the app runs on web, where an offline call fails as
  /// `internal` ([isWebOfflineError]).
  final bool isWeb;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: functionsRegion);

  @override
  Stream<bool> watchAccountDeleted(String uid) {
    final Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots;
    try {
      snapshots = _firestore.collection(usersCollection).doc(uid).snapshots();
    } on Object catch (error, stack) {
      // Firebase did not start: nothing can be read.
      return Stream.error(error, stack);
    }
    return snapshots
        .map((snapshot) => accountDeletedFrom(snapshot.data()))
        .distinct();
  }

  @override
  Future<Result<void, Failure>> deleteAccount(
    Map<String, String> newOwners,
  ) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      await _functions
          .httpsCallable(
            deleteAccountCommand,
            options: HttpsCallableOptions(timeout: deleteAccountTimeout),
          )
          .call<Object?>(deleteAccountPayload(newOwners));
      return const Ok(null);
    } on FirebaseException catch (error) {
      if (isWebOfflineError(
        isWeb: isWeb,
        code: error.code,
        message: error.message,
      )) {
        return const Err(NetworkRequiredFailure());
      }
      final failure = deleteHouseholdFailureFromCode(error.code);
      // A missing connection or an old sign-in is expected, not a bug.
      if (failure is! NetworkRequiredFailure &&
          failure is! RecentSignInRequiredFailure) {
        _report(error.code);
      }
      return Err(failure);
    } on Object {
      _report(AccountCommandFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Reports a failure with the error [code] only: never the exception, its
  /// message or the request data (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              AccountCommandFailedError(code),
              StackTrace.current,
              reason: accountCommandFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the deletion flow.
    }
  }
}
