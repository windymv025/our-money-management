import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart';
import 'package:our_money/data/firestore/firestore_household_repository.dart';
import 'package:our_money/data/firestore/firestore_members_repository.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/services/connectivity_service.dart';

import 'fake_connectivity_service.dart';
import 'fake_error_reporter.dart';

/// [FirebaseFunctions] that must never be used: counts the callables asked
/// for in [names], then throws.
class UnusedFunctions extends Fake implements FirebaseFunctions {
  /// The names of the callables asked for.
  final List<String> names = [];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
    throw StateError('No Command may be called offline: $name');
  }
}

/// [FirebaseFirestore] that must never be used: counts the collections
/// asked for in [paths], then throws.
class UnusedFirestore extends Fake implements FirebaseFirestore {
  /// The paths of the collections asked for.
  final List<String> paths = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    paths.add(path);
    throw StateError('Firestore may not be written offline: $path');
  }
}

/// A [HouseholdRepository] whose reads come from [reads] (a fake) and whose
/// Commands go through the Firestore adapter, offline (`connectivity`), on
/// [functions], which must stay unused.
class OfflineCommandsHouseholdRepository implements HouseholdRepository {
  /// Creates the repository reading from [reads].
  new(this.reads, {ConnectivityService? connectivity})
    : functions = UnusedFunctions(),
      reporter = RecordingErrorReporter() {
    commands = FirestoreHouseholdRepository(
      reporter: reporter,
      firestore: UnusedFirestore(),
      functions: functions,
      isWeb: false,
      connectivity: connectivity ?? FakeConnectivityService.offline(),
    );
  }

  /// Where the reads come from.
  final HouseholdRepository reads;

  /// The Functions instance of [commands]; never used.
  final UnusedFunctions functions;

  /// What [commands] reported; nothing is expected.
  final RecordingErrorReporter reporter;

  /// The Firestore adapter the Commands go through.
  late final FirestoreHouseholdRepository commands;

  @override
  Stream<List<HouseholdMembership>> watchMemberships(String uid) =>
      reads.watchMemberships(uid);

  @override
  Stream<CurrentHousehold?> watchHousehold(String householdId, String uid) =>
      reads.watchHousehold(householdId, uid);

  @override
  Future<Result<void, Failure>> create(CreateHouseholdRequest request) =>
      commands.create(request);

  @override
  Future<Result<JoinAnswer, Failure>> checkInvite(String code) =>
      commands.checkInvite(code);

  @override
  Future<Result<JoinAnswer, Failure>> redeemInvite(String code) =>
      commands.redeemInvite(code);
}

/// A [HouseholdMembersRepository] whose reads come from [reads] (a fake)
/// and whose writes and Commands go through the Firestore adapter, offline
/// (`connectivity`), on [functions] and [firestore], which must stay
/// unused. `revokeInvite` writes even offline, so it fails through this
/// harness: it is not supported here (the repository unit test covers
/// it).
class OfflineCommandsMembersRepository implements HouseholdMembersRepository {
  /// Creates the repository reading from [reads].
  new(this.reads, {ConnectivityService? connectivity})
    : firestore = UnusedFirestore(),
      functions = UnusedFunctions(),
      reporter = RecordingErrorReporter() {
    commands = FirestoreMembersRepository(
      reporter: reporter,
      firestore: firestore,
      functions: functions,
      isWeb: false,
      connectivity: connectivity ?? FakeConnectivityService.offline(),
    );
  }

  /// Where the reads come from.
  final HouseholdMembersRepository reads;

  /// The Firestore instance of [commands].
  final UnusedFirestore firestore;

  /// The Functions instance of [commands]; never used.
  final UnusedFunctions functions;

  /// What [commands] reported; nothing is expected.
  final RecordingErrorReporter reporter;

  /// The Firestore adapter the writes and Commands go through.
  late final FirestoreMembersRepository commands;

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) =>
      reads.watchMembers(householdId);

  @override
  Stream<List<Invite>> watchInvites(String householdId) =>
      reads.watchInvites(householdId);

  @override
  Future<Result<void, Failure>> createInvite(NewInvite invite) =>
      commands.createInvite(invite);

  @override
  Future<Result<WriteAck, Failure>> revokeInvite({
    required String householdId,
    required String inviteId,
  }) => commands.revokeInvite(householdId: householdId, inviteId: inviteId);

  @override
  Future<Result<void, Failure>> changeRole({
    required String householdId,
    required String memberUid,
    required HouseholdRole role,
  }) => commands.changeRole(
    householdId: householdId,
    memberUid: memberUid,
    role: role,
  );

  @override
  Future<Result<void, Failure>> transferOwnership({
    required String householdId,
    required String memberUid,
  }) => commands.transferOwnership(
    householdId: householdId,
    memberUid: memberUid,
  );

  @override
  Future<Result<void, Failure>> removeMember({
    required String householdId,
    required String memberUid,
  }) => commands.removeMember(householdId: householdId, memberUid: memberUid);

  @override
  Future<Result<void, Failure>> leaveHousehold(String householdId) =>
      commands.leaveHousehold(householdId);

  @override
  Future<Result<void, Failure>> deleteHousehold(String householdId) =>
      commands.deleteHousehold(householdId);
}

/// A [ConsentRepository] whose reads come from [reads] (a fake) and whose
/// `recordConsent` goes through the Firestore adapter, offline
/// (`connectivity`), on [functions], which must stay unused.
class OfflineCommandsConsentRepository implements ConsentRepository {
  /// Creates the repository reading from [reads].
  new(this.reads, {ConnectivityService? connectivity})
    : functions = UnusedFunctions(),
      reporter = RecordingErrorReporter() {
    commands = FirestoreConsentRepository(
      reporter: reporter,
      firestore: UnusedFirestore(),
      functions: functions,
      isWeb: false,
      appVersion: () async => '0.1.0+1',
      connectivity: connectivity ?? FakeConnectivityService.offline(),
    );
  }

  /// Where the reads come from.
  final ConsentRepository reads;

  /// The Functions instance of [commands]; never used.
  final UnusedFunctions functions;

  /// What [commands] reported; nothing is expected.
  final RecordingErrorReporter reporter;

  /// The Firestore adapter `recordConsent` goes through.
  late final FirestoreConsentRepository commands;

  @override
  Stream<ConsentState> watch(String uid) => reads.watch(uid);

  @override
  Future<Result<void, Failure>> record({
    required ConsentChoices choices,
    required int policyVersion,
    required String locale,
  }) => commands.record(
    choices: choices,
    policyVersion: policyVersion,
    locale: locale,
  );
}
