import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctions, HttpsCallableOptions;
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/data/firestore/firestore_household_repository.dart'
    show householdsCollection, membersCollection;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// Sub-collection of a household holding its invites (FR-4).
const String invitesCollection = 'invites';

/// Fixed `reason` of a [MembersReadFailedError] report about the members.
const String readMembersFailedReason = 'read members failed';

/// Fixed `reason` of a [MembersReadFailedError] report about the invites.
const String readInvitesFailedReason = 'read invites failed';

/// Fixed `reason` of an [InviteWriteFailedError] report.
const String inviteWriteFailedReason = 'invite write failed';

/// Reported to the `ErrorReporter` when the members or the invites cannot
/// be read. Holds only the error [code], never a path, an ID or any data
/// (AD-15).
@immutable
final class MembersReadFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The report of [error]: its code when it is a `FirebaseException`,
  /// otherwise [unexpectedCode].
  factory of(Object error) => MembersReadFailedError(
    error is FirebaseException ? error.code : unexpectedCode,
  );

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'MembersReadFailedError($code)';
}

/// Reported to the `ErrorReporter` when making or revoking an invite fails
/// for a reason other than the network. Holds only the error
/// [code], never the invite code, the link, a path or a name (AD-15).
@immutable
final class InviteWriteFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'InviteWriteFailedError($code)';
}

/// Name of the Command that changes another member's role (FR-6).
const String changeRoleCommand = 'changeRole';

/// Name of the Command that hands the household over to another member
/// (FR-6).
const String transferOwnershipCommand = 'transferOwnership';

/// Name of the Command that removes another member (FR-6).
const String removeMemberCommand = 'removeMember';

/// Name of the Command that takes the user out of a household (FR-6).
const String leaveHouseholdCommand = 'leaveHousehold';

/// Name of the Command that deletes a household and all its data (FR-31,
/// Story 5.3).
const String deleteHouseholdCommand = 'deleteHousehold';

/// How long the app waits for `deleteHousehold`, which hard-deletes the
/// household before it answers: clearly longer than its server timeout (540
/// seconds), so the app never gives up ("Cần mạng") while the server still
/// finishes.
const Duration deleteHouseholdTimeout = Duration(seconds: 600);

/// Fixed `reason` of every [MemberCommandFailedError] report.
const String memberCommandFailedReason = 'member command failed';

/// Reported to the `ErrorReporter` when `changeRole`, `transferOwnership`,
/// `removeMember`, `leaveHousehold` or `deleteHousehold` fails for a reason
/// other than the network (or, for `deleteHousehold`, a sign-in too old). Holds
/// only the name of the [command] and the error [code], never the message,
/// the details, a uid, a household ID or a name (AD-15).
@immutable
final class MemberCommandFailedError implements Exception {
  /// Creates the report of [command] failing with [code].
  const new(this.command, this.code);

  /// [changeRoleCommand], [transferOwnershipCommand],
  /// [removeMemberCommand], [leaveHouseholdCommand] or
  /// [deleteHouseholdCommand].
  final String command;

  /// The `FirebaseFunctionsException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'MemberCommandFailedError($command, $code)';
}

/// The [Failure] for an error [code] of a member Command (`changeRole`,
/// `transferOwnership`, `removeMember`, `leaveHousehold`): no connection;
/// the user may not manage members, or is not an active member
/// (`permission-denied`); the member is not active (`not-found`); the
/// member is the user or the owner, or the owner tries to leave
/// (`failed-precondition`); anything else is rejected.
Failure memberCommandFailureFromCode(String code) {
  if (isCommandNetworkErrorCode(code)) return const NetworkRequiredFailure();
  return switch (code) {
    'permission-denied' => const PermissionDeniedFailure(),
    'not-found' => const NotFoundFailure(),
    'failed-precondition' => const ConflictFailure(),
    _ => const SyncRejectedFailure(),
  };
}

/// The [Failure] for an error [code] of `deleteHousehold`: as
/// [memberCommandFailureFromCode], except that `unauthenticated` (the
/// sign-in is older than 5 minutes) is [RecentSignInRequiredFailure].
Failure deleteHouseholdFailureFromCode(String code) => code == 'unauthenticated'
    ? const RecentSignInRequiredFailure()
    : memberCommandFailureFromCode(code);

/// The request data of `changeRole`: give member [memberUid] of household
/// [householdId] the [role].
Map<String, Object> changeRolePayload({
  required String householdId,
  required String memberUid,
  required HouseholdRole role,
}) => {
  'household_id': householdId,
  'member_uid': memberUid,
  'role': role.wireName,
};

/// The request data of `transferOwnership`: hand household [householdId]
/// over to member [memberUid].
Map<String, Object> transferOwnershipPayload({
  required String householdId,
  required String memberUid,
}) => {'household_id': householdId, 'member_uid': memberUid};

/// The request data of `removeMember`: remove member [memberUid] from
/// household [householdId].
Map<String, Object> removeMemberPayload({
  required String householdId,
  required String memberUid,
}) => {'household_id': householdId, 'member_uid': memberUid};

/// The request data of `leaveHousehold`: take the user out of household
/// [householdId].
Map<String, Object> leaveHouseholdPayload(String householdId) => {
  'household_id': householdId,
};

/// The request data of `deleteHousehold`: delete household [householdId].
Map<String, Object> deleteHouseholdPayload(String householdId) => {
  'household_id': householdId,
};

/// The data of a new invite document: exactly `id`, `code`, `role`,
/// `created_by`, and `created_at` and `server_updated_at` set by the server
/// (AD-12). `revoked_at`, `used_at` and `used_by` are absent.
Map<String, Object> newInviteData(NewInvite invite) => {
  'id': invite.id,
  'code': invite.code,
  'role': invite.role.wireName,
  'created_by': invite.createdBy,
  'created_at': FieldValue.serverTimestamp(),
  'server_updated_at': FieldValue.serverTimestamp(),
};

/// The data that revokes an invite: `revoked_at` and `server_updated_at`
/// set by the server.
Map<String, Object> revokeInviteData() => {
  'revoked_at': FieldValue.serverTimestamp(),
  'server_updated_at': FieldValue.serverTimestamp(),
};

/// The time in [data] under [key]:
/// - absent: `(valid: true, time: null)`;
/// - a `Timestamp` (or a `DateTime`): that time;
/// - `null` while present: a server timestamp still on its way from this
///   device, read as [now], as `ServerTimestampBehavior.estimate` would
///   (the listeners of `cloud_firestore` give pending server timestamps as
///   `null`, with no way to ask for the estimate);
/// - anything else: `(valid: false, time: null)`.
({bool valid, DateTime? time}) _timeOf(
  Map<String, Object?> data,
  String key,
  DateTime now,
) {
  if (!data.containsKey(key)) return (valid: true, time: null);
  return switch (data[key]) {
    null => (valid: true, time: now),
    final Timestamp value => (valid: true, time: value.toDate()),
    final DateTime value => (valid: true, time: value),
    _ => (valid: false, time: null),
  };
}

/// The [Invite] of the document [id] holding [data], or `null` when it does
/// not look like an invite: a role other than `editor` or `viewer`, or a
/// time field that is not a time. A server timestamp this device is still
/// sending counts as [now] (see `ServerTimestampBehavior.estimate`), so a
/// revoke shows at once, before the server confirms it.
Invite? inviteFromData(
  String id,
  Map<String, Object?> data, {
  required DateTime now,
}) {
  final role = HouseholdRole.fromWire(data['role']);
  if (id.isEmpty || role == null || role == HouseholdRole.owner) return null;
  final created = _timeOf(data, 'created_at', now);
  final revoked = _timeOf(data, 'revoked_at', now);
  final used = _timeOf(data, 'used_at', now);
  if (!created.valid || !revoked.valid || !used.valid) return null;
  return Invite(
    id: id,
    role: role,
    createdAt: created.time,
    revokedAt: revoked.time,
    usedAt: used.time,
  );
}

/// The [HouseholdMember] of the member document [uid] holding [data], or
/// `null` when its role or status is not a known value. A `display_name`
/// that is not a non-empty string counts as no name. The private fund
/// fields (`membership_id`, `accepts_private_transfers`,
/// `private_receiving_currency`, Story 6.3) of the wrong type count as not
/// set. `past_membership_ids` (Story 6.6) keeps only its non-empty strings,
/// in order; one that is not a list counts as empty.
HouseholdMember? memberFromData(String uid, Map<String, Object?> data) {
  final role = HouseholdRole.fromWire(data['role']);
  final status = MemberStatus.fromWire(data['status']);
  if (uid.isEmpty || role == null || status == null) return null;
  final name = data['display_name'];
  final membershipId = data['membership_id'];
  final currency = data['private_receiving_currency'];
  final pastIds = data['past_membership_ids'];
  return HouseholdMember(
    uid: uid,
    displayName: name is String && name.trim().isNotEmpty ? name : null,
    role: role,
    status: status,
    membershipId: membershipId is String && membershipId.isNotEmpty
        ? membershipId
        : null,
    acceptsPrivateTransfers: data['accepts_private_transfers'] == true,
    privateReceivingCurrency: currency is String && currency.isNotEmpty
        ? currency
        : null,
    pastMembershipIds: pastIds is List
        ? List.unmodifiable([
            for (final id in pastIds)
              if (id is String && id.isNotEmpty) id,
          ])
        : const [],
  );
}

/// Waits for [write] to be confirmed by the server, for at most [timeout]:
///
/// - confirmed: `Ok(WriteAck.confirmed)`;
/// - not confirmed in time: `Ok(WriteAck.queued)`; the write stays in the
///   device queue and goes up once there is a connection;
/// - `permission-denied`: [PermissionDeniedFailure], and [report] gets the
///   code (the app let the user try, the server said no);
/// - a network code ([commandNetworkErrorCodes]): [NetworkRequiredFailure];
/// - anything else: [SyncRejectedFailure], and [report] gets the error code
///   only ([InviteWriteFailedError.unexpectedCode] for an error that is not
///   a `FirebaseException`).
///
/// Pure: it knows nothing of Firestore but its exception, so it is tested
/// with plain futures.
Future<Result<WriteAck, Failure>> awaitServerAck(
  Future<void> write,
  Duration timeout, {
  void Function(String code)? report,
}) async {
  try {
    await write.timeout(timeout);
    return const Ok(WriteAck.confirmed);
  } on TimeoutException {
    return const Ok(WriteAck.queued);
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') {
      report?.call(error.code);
      return const Err(PermissionDeniedFailure());
    }
    if (isCommandNetworkErrorCode(error.code)) {
      return const Err(NetworkRequiredFailure());
    }
    report?.call(error.code);
    return const Err(SyncRejectedFailure());
  } on Object {
    report?.call(InviteWriteFailedError.unexpectedCode);
    return const Err(SyncRejectedFailure());
  }
}

/// [HouseholdMembersRepository] on Firestore.
///
/// - [watchMembers] listens to `households/{hid}/members`.
/// - [watchInvites] listens to `households/{hid}/invites` (the rules let
///   only the owner read it).
/// - [createInvite] sets `invites/{id}` ([newInviteData]) and waits for the
///   server ([awaitServerAck], [ackTimeout]). When it does not confirm in
///   time, it queues the revoke of that same invite, without waiting, and
///   fails with [NetworkRequiredFailure]: once the connection is back both
///   writes go up and the invite exists but never works.
/// - [revokeInvite] updates `revoked_at` and `server_updated_at` and waits
///   the same way; a revoke not confirmed in time stays queued.
/// - Offline ([connectivity]), [createInvite] and the Commands below fail
///   at once with [NetworkRequiredFailure], writing and calling nothing;
///   [revokeInvite] writes without waiting and answers
///   [WriteAck.queued].
/// - [changeRole], [transferOwnership], [removeMember] and
///   [leaveHousehold] call the Commands of the same names in
///   [functionsRegion]
///   ([memberCommandFailureFromCode]); on web, the SDK's answer to a
///   request that never left the device counts as no connection
///   ([isWebOfflineError]).
///
/// Never throws. Read errors go on as stream errors, and to [reporter] as
/// a [MembersReadFailedError] with the code only; write failures other
/// than the network go to [reporter] as an [InviteWriteFailedError] or a
/// [MemberCommandFailedError] with the code only.
class FirestoreMembersRepository implements HouseholdMembersRepository {
  /// Creates the repository. [firestore] and [functions] default to the
  /// instances of the default Firebase app, read only when needed; [clock]
  /// (the estimate of a pending server timestamp) to the device clock;
  /// [isWeb] to whether the app runs on web.
  new({
    this.reporter,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    this.ackTimeout = inviteAckTimeout,
    this.isWeb = kIsWeb,
    DateTime Function()? clock,
    this.connectivity,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions,
       _clock = clock ?? DateTime.now;

  /// Checked before every Command and invite write ([mayReachCommands]).
  /// Offline, [createInvite] and the Commands fail at once with
  /// [NetworkRequiredFailure], and [revokeInvite] is queued without waiting.
  /// `null` checks nothing.
  final ConnectivityService? connectivity;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;
  final DateTime Function() _clock;

  /// Whether the app runs on web, where an offline call fails as
  /// `internal` ([isWebOfflineError]).
  final bool isWeb;

  /// Receives read and write failures, with their error code only.
  final ErrorReporter? reporter;

  /// How long a write waits for the server to confirm it.
  final Duration ackTimeout;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: functionsRegion);

  CollectionReference<Map<String, dynamic>> _collection(
    String householdId,
    String name,
  ) => _firestore
      .collection(householdsCollection)
      .doc(householdId)
      .collection(name);

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) => _watch(
    () => _collection(householdId, membersCollection).snapshots().map(
      (snapshot) => [
        for (final doc in snapshot.docs) ?memberFromData(doc.id, doc.data()),
      ],
    ),
    readMembersFailedReason,
  );

  @override
  Stream<List<Invite>> watchInvites(String householdId) => _watch(
    () =>
        _collection(householdId, invitesCollection).snapshots().map((snapshot) {
          final now = _clock();
          return [
            for (final doc in snapshot.docs)
              ?inviteFromData(doc.id, doc.data(), now: now),
          ];
        }),
    readInvitesFailedReason,
  );

  Stream<T> _watch<T>(Stream<T> Function() open, String reason) {
    final Stream<T> source;
    try {
      source = open();
    } on Object catch (error, stack) {
      // Firebase did not start: nothing can be read.
      _report(MembersReadFailedError.of(error), reason);
      return Stream.error(error, stack);
    }
    return source.transform(
      StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) {
          // A permission error is expected when the role changes while
          // the list is open: the screen stops listening right after.
          if (!(error is FirebaseException &&
              error.code == 'permission-denied')) {
            _report(MembersReadFailedError.of(error), reason);
          }
          sink.addError(error, stack);
        },
      ),
    );
  }

  @override
  Future<Result<void, Failure>> createInvite(NewInvite invite) async {
    // Offline the owner could not share it anyway: nothing is written, so
    // no write and no revoke wait in the device queue.
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    final DocumentReference<Map<String, dynamic>> ref;
    final Future<void> write;
    try {
      ref = _collection(invite.householdId, invitesCollection).doc(invite.id);
      write = ref.set(newInviteData(invite));
    } on Object {
      _reportWrite(InviteWriteFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
    final ack = await awaitServerAck(write, ackTimeout, report: _reportWrite);
    switch (ack) {
      case Ok(value: WriteAck.confirmed):
        return const Ok(null);
      case Ok(value: WriteAck.queued):
        // Never let an invite the owner was told failed work later.
        _queue(ref.update(revokeInviteData()));
        return const Err(NetworkRequiredFailure());
      case Err(:final error):
        return Err(error);
    }
  }

  @override
  Future<Result<WriteAck, Failure>> revokeInvite({
    required String householdId,
    required String inviteId,
  }) async {
    final online = await mayReachCommands(connectivity);
    final Future<void> write;
    try {
      write = _collection(
        householdId,
        invitesCollection,
      ).doc(inviteId).update(revokeInviteData());
    } on Object {
      _reportWrite(InviteWriteFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
    if (!online) {
      // Firestore queues it and sends it once the connection is back.
      _queue(write);
      return const Ok(WriteAck.queued);
    }
    return await awaitServerAck(write, ackTimeout, report: _reportWrite);
  }

  @override
  Future<Result<void, Failure>> changeRole({
    required String householdId,
    required String memberUid,
    required HouseholdRole role,
  }) => _callMemberCommand(
    changeRoleCommand,
    () => changeRolePayload(
      householdId: householdId,
      memberUid: memberUid,
      role: role,
    ),
  );

  @override
  Future<Result<void, Failure>> transferOwnership({
    required String householdId,
    required String memberUid,
  }) => _callMemberCommand(
    transferOwnershipCommand,
    () => transferOwnershipPayload(
      householdId: householdId,
      memberUid: memberUid,
    ),
  );

  @override
  Future<Result<void, Failure>> removeMember({
    required String householdId,
    required String memberUid,
  }) => _callMemberCommand(
    removeMemberCommand,
    () => removeMemberPayload(householdId: householdId, memberUid: memberUid),
  );

  @override
  Future<Result<void, Failure>> leaveHousehold(String householdId) =>
      _callMemberCommand(
        leaveHouseholdCommand,
        () => leaveHouseholdPayload(householdId),
      );

  @override
  Future<Result<void, Failure>> deleteHousehold(String householdId) =>
      _callMemberCommand(
        deleteHouseholdCommand,
        () => deleteHouseholdPayload(householdId),
        failureOf: deleteHouseholdFailureFromCode,
        timeout: deleteHouseholdTimeout,
      );

  /// Calls [command] with [payload]; an error code becomes a [Failure]
  /// through [failureOf]. [timeout] replaces the SDK's default wait.
  Future<Result<void, Failure>> _callMemberCommand(
    String command,
    Map<String, Object> Function() payload, {
    Failure Function(String code) failureOf = memberCommandFailureFromCode,
    Duration? timeout,
  }) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      final callable = timeout == null
          ? _functions.httpsCallable(command)
          : _functions.httpsCallable(
              command,
              options: HttpsCallableOptions(timeout: timeout),
            );
      await callable.call<Object?>(payload());
      return const Ok(null);
    } on FirebaseException catch (error) {
      if (isWebOfflineError(
        isWeb: isWeb,
        code: error.code,
        message: error.message,
      )) {
        return const Err(NetworkRequiredFailure());
      }
      final failure = failureOf(error.code);
      // A missing connection or an old sign-in is expected, not a bug.
      if (failure is! NetworkRequiredFailure &&
          failure is! RecentSignInRequiredFailure) {
        _reportCommand(command, error.code);
      }
      return Err(failure);
    } on Object {
      _reportCommand(command, MemberCommandFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Reports a failure of [command] with the error [code] only: never the
  /// exception, its message or the request data (AD-15).
  void _reportCommand(String command, String code) => _report(
    MemberCommandFailedError(command, code),
    memberCommandFailedReason,
  );

  /// Lets [write] go up whenever it can; a failure other than the network,
  /// the rules or `not-found` (the revoke of an invite whose create the
  /// server refused later) is reported with its code only.
  void _queue(Future<void> write) {
    unawaited(
      write.then<void>(
        (_) {},
        onError: (Object error) {
          final code = error is FirebaseException
              ? error.code
              : InviteWriteFailedError.unexpectedCode;
          if (code == 'permission-denied' ||
              code == 'not-found' ||
              isCommandNetworkErrorCode(code)) {
            return;
          }
          _reportWrite(code);
        },
      ),
    );
  }

  void _reportWrite(String code) =>
      _report(InviteWriteFailedError(code), inviteWriteFailedReason);

  void _report(Exception report, String reason) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(report, StackTrace.current, reason: reason)
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break S21 or S22.
    }
  }
}
