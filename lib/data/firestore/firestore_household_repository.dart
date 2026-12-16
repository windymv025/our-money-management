import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctions, FirebaseFunctionsException;
import 'package:flutter/foundation.dart'
    show immutable, kIsWeb, listEquals, visibleForTesting;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// Root collection of the households.
const String householdsCollection = 'households';

/// Sub-collection of a household holding one document per member uid; also
/// the collection group that finds the user's households.
const String membersCollection = 'members';

/// Sub-collection of a household holding its settings documents.
const String settingsCollection = 'settings';

/// ID of the period settings document (`start_day`).
const String periodSettingsId = 'period';

/// ID of the currency settings document (`main_currency`).
const String currencySettingsId = 'currency';

/// ID of the display settings document (`subcategories_enabled`, Story
/// 3.6). It does not exist until the owner first changes a display setting.
const String displaySettingsId = 'display';

/// Name of the Command that creates a household.
const String createHouseholdCommand = 'createHousehold';

/// Fixed `reason` of every [CreateHouseholdFailedError] report.
const String createHouseholdFailedReason = 'create household failed';

/// The [Failure] for a `createHousehold` error [code]: no connection, the
/// ID already used by another household, data the server refused, or
/// anything else.
Failure householdFailureFromCode(String code) {
  if (isCommandNetworkErrorCode(code)) return const NetworkRequiredFailure();
  return switch (code) {
    'already-exists' => const ConflictFailure(),
    'invalid-argument' => const InvalidDataFailure(),
    _ => const SyncRejectedFailure(),
  };
}

/// Whether a `createHousehold` error [code] is reported to the
/// `ErrorReporter`: every one but a missing connection.
bool isReportedHouseholdCode(String code) =>
    householdFailureFromCode(code) is! NetworkRequiredFailure;

/// Reported to the `ErrorReporter` when `createHousehold` fails for a reason
/// other than the network. Holds only the error [code], never the message,
/// the details or the request data such as the household name (AD-15).
@immutable
final class CreateHouseholdFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseFunctionsException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'CreateHouseholdFailedError($code)';
}

/// The request data of `createHousehold`.
Map<String, Object> createHouseholdPayload(CreateHouseholdRequest request) => {
  'household_id': request.householdId,
  'name': request.name,
  'period_start_day': request.periodStartDay,
  'main_currency': request.mainCurrency,
  'locale': request.language.code,
};

/// Name of the Command that checks an invite and joins its household.
const String redeemInviteCommand = 'redeemInvite';

/// Fixed `reason` of every [RedeemInviteFailedError] report.
const String redeemInviteFailedReason = 'redeem invite failed';

/// The request data of `redeemInvite`: the invite [code] (stored form) and
/// whether to [join] or only check it.
Map<String, Object> redeemInvitePayload(String code, {required bool join}) => {
  'code': code,
  'join': join,
};

/// The [JoinAnswer] of the `redeemInvite` answer [data], or `null` when it
/// is not exactly `{status, household_id, household_name, role}` with a
/// known status, non-empty strings and a known role.
JoinAnswer? joinAnswerFrom(Object? data) {
  if (data is! Map) return null;
  const keys = {'status', 'household_id', 'household_name', 'role'};
  if (data.length != keys.length || !data.keys.every(keys.contains)) {
    return null;
  }
  final status = JoinStatus.fromWire(data['status']);
  final householdId = data['household_id'];
  final householdName = data['household_name'];
  final role = HouseholdRole.fromWire(data['role']);
  if (status == null ||
      householdId is! String ||
      householdId.isEmpty ||
      householdName is! String ||
      householdName.isEmpty ||
      role == null) {
    return null;
  }
  return JoinAnswer(
    status: status,
    householdId: householdId,
    householdName: householdName,
    role: role,
  );
}

/// The [Failure] for a `redeemInvite` error [code] with its [details]: no
/// connection; a wrong code (`not-found`, or `invalid-argument` for a code
/// the server refuses as malformed); an invite expired, used or revoked
/// (`failed-precondition` with `details.reason`); too many wrong codes
/// (`resource-exhausted`); anything else is rejected.
Failure redeemFailureFrom(String code, Object? details) {
  if (isCommandNetworkErrorCode(code)) return const NetworkRequiredFailure();
  return switch (code) {
    'not-found' || 'invalid-argument' => const NotFoundFailure(),
    'resource-exhausted' => const TooManyAttemptsFailure(),
    'failed-precondition' => switch (details) {
      {'reason': 'expired'} => const InviteExpiredFailure(),
      {'reason': 'used'} => const InviteUsedFailure(),
      {'reason': 'revoked'} => const InviteRevokedFailure(),
      _ => const SyncRejectedFailure(),
    },
    _ => const SyncRejectedFailure(),
  };
}

/// Reported to the `ErrorReporter` when `redeemInvite` fails with a
/// [SyncRejectedFailure]: an unexpected error code or answer. Holds only the
/// error [code], never the message, the details, the invite code or the
/// household name (AD-15).
@immutable
final class RedeemInviteFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, [unexpectedCode] or [badAnswerCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  /// The [code] of an answer that is not a [JoinAnswer] ([joinAnswerFrom]).
  static const String badAnswerCode = 'bad-answer';

  @override
  String toString() => 'RedeemInviteFailedError($code)';
}

/// The household ID of the member document at [path]
/// (`households/{hid}/members/{uid}`), or `null` for any other path.
String? householdIdOfMemberPath(String path) {
  final segments = path.split('/');
  if (segments.length != 4 ||
      segments[0] != householdsCollection ||
      segments[2] != membersCollection ||
      segments[1].isEmpty ||
      segments[3].isEmpty) {
    return null;
  }
  return segments[1];
}

/// The memberships of one answer of the collection-group query on
/// `members`: one per document whose path and data look like a member, the
/// others left out.
///
/// `null` when [docs] is empty and [isFromCache]: the device cache alone
/// cannot tell that the user has no household (it is empty before the
/// first answer of the server), so only the server's empty answer counts.
List<HouseholdMembership>? membershipsFromQuery(
  Iterable<MemberDocument> docs, {
  required bool isFromCache,
}) {
  if (docs.isEmpty && isFromCache) return null;
  return [
    for (final doc in docs)
      if (householdIdOfMemberPath(doc.path) case final householdId?)
        ?householdMembershipFrom(householdId: householdId, data: doc.data),
  ];
}

/// Fixed `reason` of a [HouseholdReadFailedError] report about the user's
/// memberships.
const String readMembershipsFailedReason = 'read households failed';

/// Fixed `reason` of a [HouseholdReadFailedError] report about the current
/// household.
const String readHouseholdFailedReason = 'read household failed';

/// Reported to the `ErrorReporter` when the user's households or the
/// current household cannot be read, such as when the collection-group
/// index is not deployed or a permission check fails. Holds only the error
/// [code], never the uid, a path or any data (AD-15).
@immutable
final class HouseholdReadFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The report of [error]: its code when it is a `FirebaseException`,
  /// otherwise [unexpectedCode].
  factory of(Object error) => HouseholdReadFailedError(
    error is FirebaseException ? error.code : unexpectedCode,
  );

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'HouseholdReadFailedError($code)';
}

/// The [CurrentHousehold] of [householdId] from the streams of its five
/// documents: the [household], the user's own [member] document and the
/// [period], [currency] and [display] settings, each giving the document's
/// data, or `null` while it does not exist.
///
/// - Gives nothing until all five answered, then the household on every
///   change, never the same value twice in a row.
/// - The first error of any stream stops all five (the others are
///   cancelled) and goes on as the only error of the result.
/// - Cancelling the result cancels all five.
///
/// Pure: it knows nothing of Firestore, so it is tested with plain streams.
Stream<CurrentHousehold?> combineHouseholdDocuments({
  required String householdId,
  required Stream<Map<String, Object?>?> household,
  required Stream<Map<String, Object?>?> member,
  required Stream<Map<String, Object?>?> period,
  required Stream<Map<String, Object?>?> currency,
  required Stream<Map<String, Object?>?> display,
}) {
  late final StreamController<CurrentHousehold?> controller;
  final sources = [household, member, period, currency, display];
  final subscriptions = <StreamSubscription<Object?>>[];
  // The data of each document once it answered; `null` inside for a
  // document that does not exist.
  final answers = List<Map<String, Object?>?>.filled(sources.length, null);
  final answered = List<bool>.filled(sources.length, false);
  var failed = false;
  var emitted = false;
  CurrentHousehold? last;

  Future<void> cancelAll() async {
    final current = [...subscriptions];
    subscriptions.clear();
    await Future.wait([for (final s in current) s.cancel()]);
  }

  void emit() {
    if (failed || answered.contains(false)) return;
    final value = currentHouseholdFrom(
      householdId: householdId,
      household: answers[0],
      member: answers[1],
      period: answers[2],
      currency: answers[3],
      display: answers[4],
    );
    if (emitted && value == last) return;
    emitted = true;
    last = value;
    controller.add(value);
  }

  void fail(Object error, StackTrace stack) {
    if (failed) return;
    failed = true;
    unawaited(cancelAll());
    controller.addError(error, stack);
  }

  controller = StreamController<CurrentHousehold?>(
    onListen: () {
      for (var i = 0; i < sources.length && !failed; i++) {
        subscriptions.add(
          sources[i].listen((data) {
            answers[i] = data;
            answered[i] = true;
            emit();
          }, onError: fail),
        );
      }
    },
    onCancel: cancelAll,
  );
  return controller.stream;
}

/// One document of the collection-group query on `members`: its full path
/// and its data.
typedef MemberDocument = ({String path, Map<String, Object?> data});

/// One answer of the collection-group query on `members`: its documents
/// and whether it came from the device cache alone.
typedef MembersSnapshot = ({List<MemberDocument> docs, bool isFromCache});

/// The user's memberships from the [snapshots] of the collection-group
/// query on `members` ([membershipsFromQuery] for each):
///
/// - an empty answer from the cache alone gives nothing (only the server
///   can tell that the user has no household);
/// - a list equal to the one given last is not given again;
/// - errors go on unchanged.
///
/// Pure: it knows nothing of Firestore, so it is tested with plain streams.
Stream<List<HouseholdMembership>> membershipsFromSnapshots(
  Stream<MembersSnapshot> snapshots,
) {
  List<HouseholdMembership>? last;
  return snapshots.transform(
    StreamTransformer.fromHandlers(
      handleData: (snapshot, sink) {
        final memberships = membershipsFromQuery(
          snapshot.docs,
          isFromCache: snapshot.isFromCache,
        );
        if (memberships == null || listEquals(memberships, last)) return;
        last = memberships;
        sink.add(memberships);
      },
    ),
  );
}

/// [HouseholdRepository] on Firestore and the `createHousehold` Command.
///
/// - [watchMemberships] runs the collection-group query on `members` for
///   the user's uid (the rules allow only the user's own documents), with
///   metadata changes so the server's answer is seen even when the cache
///   answered first, through [membershipsFromSnapshots].
/// - [watchHousehold] listens to the household, the user's own member
///   document and the two settings documents, joined by
///   [combineHouseholdDocuments].
/// - Offline ([connectivity]), every Command call below fails at once with
///   [NetworkRequiredFailure], without calling it or reporting anything.
/// - [create] calls `createHousehold` in [functionsRegion]. It never throws;
///   a failure other than the network goes to [reporter] as a
///   [CreateHouseholdFailedError] with the error code only.
/// - [checkInvite] and [redeemInvite] call `redeemInvite` in
///   [functionsRegion] with `join` false and true. They never throw; a
///   [SyncRejectedFailure] or an `invalid-argument` goes to [reporter] as a
///   [RedeemInviteFailedError] with the error code only.
///
/// A read error goes on as a stream error, and to [reporter] as a
/// [HouseholdReadFailedError] with the error code only, so a missing index
/// or rule on a project shows up. A `permission-denied` of [watchHousehold]
/// is not reported: it is what a membership that ends while the household
/// is open gives (Story 2.7).
class FirestoreHouseholdRepository implements HouseholdRepository {
  /// Creates the repository. [firestore] and [functions] default to the
  /// instances of the default Firebase app, read only when needed; [isWeb]
  /// defaults to [kIsWeb].
  new({
    this.reporter,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    this.isWeb = kIsWeb,
    this.connectivity,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions;

  /// Checked before every Command ([mayReachCommands]): offline, [create],
  /// [checkInvite] and [redeemInvite] fail at once with
  /// [NetworkRequiredFailure]. `null` checks nothing.
  final ConnectivityService? connectivity;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;

  /// Receives a [CreateHouseholdFailedError] for every failure of [create]
  /// but the network, a [RedeemInviteFailedError] for every unexpected
  /// failure of [checkInvite] and [redeemInvite], and a
  /// [HouseholdReadFailedError] for every read error.
  final ErrorReporter? reporter;

  /// Whether the app runs on web, where an offline call fails differently.
  final bool isWeb;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: functionsRegion);

  @override
  Stream<List<HouseholdMembership>> watchMemberships(String uid) {
    final Stream<MembersSnapshot> snapshots;
    try {
      snapshots = _firestore
          .collectionGroup(membersCollection)
          .where('uid', isEqualTo: uid)
          .snapshots(includeMetadataChanges: true)
          .map(
            (snapshot) => (
              docs: [
                for (final doc in snapshot.docs)
                  (path: doc.reference.path, data: doc.data()),
              ],
              isFromCache: snapshot.metadata.isFromCache,
            ),
          );
    } on Object catch (error, stack) {
      // Firebase did not start: the households cannot be read.
      _reportRead(error, readMembershipsFailedReason);
      return Stream.error(error, stack);
    }
    return membershipsFromSnapshots(snapshots).transform(
      StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) {
          _reportRead(error, readMembershipsFailedReason);
          sink.addError(error, stack);
        },
      ),
    );
  }

  @override
  Stream<CurrentHousehold?> watchHousehold(String householdId, String uid) {
    final Stream<CurrentHousehold?> combined;
    try {
      final householdRef = _firestore
          .collection(householdsCollection)
          .doc(householdId);
      final settings = householdRef.collection(settingsCollection);
      Stream<Map<String, Object?>?> dataOf(
        DocumentReference<Map<String, dynamic>> ref,
      ) => ref.snapshots().map((snapshot) => snapshot.data());
      combined = combineHouseholdDocuments(
        householdId: householdId,
        household: householdRef.snapshots().map(
          (snapshot) => withCreatedTime(snapshot.data()),
        ),
        member: dataOf(householdRef.collection(membersCollection).doc(uid)),
        period: dataOf(settings.doc(periodSettingsId)),
        currency: dataOf(settings.doc(currencySettingsId)),
        display: dataOf(settings.doc(displaySettingsId)),
      );
    } on Object catch (error, stack) {
      // Firebase did not start: the household cannot be read.
      _reportRead(error, readHouseholdFailedReason);
      return Stream.error(error, stack);
    }
    return combined.transform(
      StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) {
          // A permission error is expected when the membership ends while
          // the household is open (removed, or left on another device):
          // the app stops listening right after.
          if (!(error is FirebaseException &&
              error.code == 'permission-denied')) {
            _reportRead(error, readHouseholdFailedReason);
          }
          sink.addError(error, stack);
        },
      ),
    );
  }

  @override
  Future<Result<void, Failure>> create(CreateHouseholdRequest request) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      await _functions
          .httpsCallable(createHouseholdCommand)
          .call<Object?>(createHouseholdPayload(request));
      return const Ok(null);
    } on FirebaseException catch (error) {
      if (isWebOfflineError(
        isWeb: isWeb,
        code: error.code,
        message: error.message,
      )) {
        return const Err(NetworkRequiredFailure());
      }
      if (isReportedHouseholdCode(error.code)) _report(error.code);
      return Err(householdFailureFromCode(error.code));
    } on Object {
      _report(CreateHouseholdFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Future<Result<JoinAnswer, Failure>> checkInvite(String code) =>
      _redeem(code, join: false);

  @override
  Future<Result<JoinAnswer, Failure>> redeemInvite(String code) =>
      _redeem(code, join: true);

  Future<Result<JoinAnswer, Failure>> _redeem(
    String code, {
    required bool join,
  }) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    final Object? data;
    try {
      final result = await _functions
          .httpsCallable(redeemInviteCommand)
          .call<Object?>(redeemInvitePayload(code, join: join));
      data = result.data;
    } on FirebaseException catch (error) {
      if (isWebOfflineError(
        isWeb: isWeb,
        code: error.code,
        message: error.message,
      )) {
        return const Err(NetworkRequiredFailure());
      }
      final details = error is FirebaseFunctionsException
          ? error.details
          : null;
      final failure = redeemFailureFrom(error.code, details);
      // `invalid-argument` shows as a wrong code, but means the app and the
      // Command disagree on the request: reported too.
      if (failure is SyncRejectedFailure || error.code == 'invalid-argument') {
        _reportRedeem(error.code);
      }
      return Err(failure);
    } on Object {
      _reportRedeem(RedeemInviteFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
    final answer = joinAnswerFrom(data);
    if (answer == null) {
      _reportRedeem(RedeemInviteFailedError.badAnswerCode);
      return const Err(SyncRejectedFailure());
    }
    return Ok(answer);
  }

  /// Reports a failure of [checkInvite] or [redeemInvite] with the error
  /// [code] only: never the exception, its details, the invite code or the
  /// household name (AD-15).
  void _reportRedeem(String code) =>
      _send(RedeemInviteFailedError(code), redeemInviteFailedReason);

  /// Reports a failure of [create] with the error [code] only: never the
  /// exception, its message or the request data (AD-15).
  void _report(String code) =>
      _send(CreateHouseholdFailedError(code), createHouseholdFailedReason);

  /// Reports a read [error] with its code only: never the exception, its
  /// message, the uid or a path (AD-15).
  void _reportRead(Object error, String reason) =>
      _send(HouseholdReadFailedError.of(error), reason);

  void _send(Exception report, String reason) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(report, StackTrace.current, reason: reason)
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break S3 or the reads.
    }
  }
}

/// [data] of `households/{hid}` with `created_at` as a `DateTime`, so the
/// domain stays free of Firestore types.
@visibleForTesting
Map<String, Object?>? withCreatedTime(Map<String, dynamic>? data) {
  if (data == null) return null;
  final created = data['created_at'];
  return {...data, if (created is Timestamp) 'created_at': created.toDate()};
}
