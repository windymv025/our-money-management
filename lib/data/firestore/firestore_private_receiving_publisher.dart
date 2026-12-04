import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:our_money/data/firestore/firestore_household_repository.dart'
    show householdsCollection, membersCollection;
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Field of `members/{uid}`: whether the member takes transfers into their
/// private funds (AD-23).
const String acceptsPrivateTransfersField = 'accepts_private_transfers';

/// Field of `members/{uid}`: the currency of the member's default receiving
/// fund (AD-23).
const String privateReceivingCurrencyField = 'private_receiving_currency';

/// Fixed `reason` of every [PublishPrivateReceivingFailedError] report.
const String publishPrivateReceivingFailedReason =
    'publish private receiving failed';

/// Reported to the `ErrorReporter` when the server refuses the receiving
/// fields of a member. Holds only the error [code], never the currency, the
/// household or the member (AD-15).
@immutable
final class PublishPrivateReceivingFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'PublishPrivateReceivingFailedError($code)';
}

/// [PrivateReceivingPublisher] on `households/{hid}/members/{uid}` (Story
/// 6.1): merges the self-written fields `accepts_private_transfers`,
/// `private_receiving_currency` (only when known) and `server_updated_at`.
/// With `accepts: false` the stored currency stays as it was (the rules
/// refuse `null`); it means nothing until the member accepts again.
///
/// The write lands in the offline cache at once; [publish] does not wait for
/// the server, so it never hangs offline. A refused write goes to
/// [reporter] as a [PublishPrivateReceivingFailedError] with the error code
/// only. Never throws.
final class FirestorePrivateReceivingPublisher
    implements PrivateReceivingPublisher {
  /// Creates the publisher of member [uid] of household [householdId].
  /// `firestore` defaults to the instance of the default Firebase app, read
  /// only when needed.
  new({
    required this.householdId,
    required this.uid,
    this.reporter,
    FirebaseFirestore? firestore,
  }) : _firestoreOverride = firestore;

  /// The household of the member.
  final String householdId;

  /// The member.
  final String uid;

  /// Receives a [PublishPrivateReceivingFailedError] for every refused
  /// write.
  final ErrorReporter? reporter;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  Future<void> publish({required bool accepts, String? currency}) async {
    try {
      final written = _firestore
          .collection(householdsCollection)
          .doc(householdId)
          .collection(membersCollection)
          .doc(uid)
          .set({
            acceptsPrivateTransfersField: accepts,
            privateReceivingCurrencyField: ?currency,
            'server_updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      // Not awaited: offline, the server answers much later.
      unawaited(
        written.then<void>(
          (_) {},
          onError: (Object error) => _report(
            error is FirebaseException
                ? error.code
                : PublishPrivateReceivingFailedError.unexpectedCode,
          ),
        ),
      );
    } on Object {
      _report(PublishPrivateReceivingFailedError.unexpectedCode);
    }
  }

  /// Reports a refused write with the error [code] only (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              PublishPrivateReceivingFailedError(code),
              StackTrace.current,
              reason: publishPrivateReceivingFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break a save.
    }
  }
}
