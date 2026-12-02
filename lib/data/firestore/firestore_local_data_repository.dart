import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/data/firestore/cache_clear_marker.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/sync/local_data_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Fixed `reason` of every [ClearLocalDataFailedError] report.
const String clearLocalDataFailedReason = 'clear local data failed';

/// Reported to the `ErrorReporter` when the Firestore cache could not be
/// removed, at sign-out, when a membership ended, or again at start
/// ([FirestoreLocalDataRepository.clearLeftovers]). Holds only the error
/// [code] (AD-15).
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
/// On web ([isWeb]) the cache is shared by every tab, and
/// `clearPersistence` fails (`failed-precondition`) while another tab holds
/// it. Then [clear] leaves a [marker], and [clearLeftovers], at the next
/// start, before anything reads Firestore, clears the cache again
/// (`clearPersistence()` alone: the instance has not run yet) and removes
/// the mark once it worked. The page then reloads, so the shared-computer
/// choice can still pick a memory cache. When the retry fails too (another
/// tab of the app still holds the cache), the app runs on the instance
/// `clearPersistence` created, with the persistent cache: in that session
/// the shared-computer choice cannot switch to a memory cache.
///
/// Before clearing the cache, both [clear] and [clearLeftovers] remove
/// every ledger sync mark from [marks] (AD-21): a mark must never outlive
/// the cache it describes. They also move the cache [epoch] on (AD-20): the
/// SDK's pending writes go with the cache.
///
/// Never throws: a failure goes to [reporter] once as a
/// [ClearLocalDataFailedError] with the error code only, and sign-out goes
/// on.
class FirestoreLocalDataRepository implements LocalDataRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed; [marker] to the one of
  /// the platform ([createCacheClearMarker]); [isWeb] to [kIsWeb].
  new({
    this.reporter,
    FirebaseFirestore? firestore,
    CacheClearMarker? marker,
    this.marks,
    this.epoch,
    this.isWeb = kIsWeb,
  }) : _firestoreOverride = firestore,
       marker = marker ?? createCacheClearMarker();

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [ClearLocalDataFailedError] when the cache could not be
  /// removed.
  final ErrorReporter? reporter;

  /// Remembers that the cache still has to be cleared.
  final CacheClearMarker marker;

  /// The ledger sync marks, removed before the cache is cleared.
  final SyncMarks? marks;

  /// The cache epoch, moved on when the cache is cleared.
  final CacheEpoch? epoch;

  /// Whether the app runs on web, where a failed [clear] leaves the
  /// [marker].
  final bool isWeb;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  Future<void> clear() async {
    await _clearMarks();
    final code = await _attempt(() async {
      final firestore = _firestore;
      await firestore.terminate();
      await firestore.clearPersistence();
    });
    if (code == null) return;
    if (isWeb) marker.set();
    _report(code);
  }

  @override
  Future<bool> clearLeftovers() async {
    if (!marker.isSet) return false;
    await _clearMarks();
    final code = await _attempt(() => _firestore.clearPersistence());
    if (code != null) {
      _report(code);
      return false;
    }
    marker.unset();
    // A mark that could not be removed would clear and reload at every
    // start: go on without the reload instead.
    return !marker.isSet;
  }

  /// Removes every ledger sync mark and moves the cache epoch on; never
  /// throws.
  Future<void> _clearMarks() async {
    try {
      await marks?.clearAll();
    } on Object {
      // Never throws by contract; a mark left behind is not used once the
      // cache holds fewer documents than its count.
    }
    try {
      await epoch?.bump();
    } on Object {
      // Never throws by contract.
    }
  }

  /// Runs [action]; returns `null` when it worked, otherwise the error code
  /// ([ClearLocalDataFailedError.unexpectedCode] for an error that is not
  /// a `FirebaseException`).
  static Future<String?> _attempt(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on FirebaseException catch (error) {
      return error.code;
    } on Object {
      return ClearLocalDataFailedError.unexpectedCode;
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
