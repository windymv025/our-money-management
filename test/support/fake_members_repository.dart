import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/members_repository.dart';

import 'fake_household_repository.dart';

/// The signed-in test user (`testUser`, uid `test-uid`) as the owner, named
/// "Minh", with the membership of the test ledger scope.
const HouseholdMember testOwnerMember = HouseholdMember(
  uid: 'test-uid',
  displayName: 'Minh',
  role: HouseholdRole.owner,
  status: MemberStatus.active,
  membershipId: 'm-$testHouseholdId',
);

/// The membership of "Lan" in [testMembers] (Story 6.3).
const String lanMembershipId = 'm-lan';

/// The members of a test household: the user as the owner ("Minh"), an
/// editor "Lan" who takes private transfers (Story 6.3), a viewer without
/// a name and a member who left.
const List<HouseholdMember> testMembers = [
  testOwnerMember,
  HouseholdMember(
    uid: 'uid-lan',
    displayName: 'Lan',
    role: HouseholdRole.editor,
    status: MemberStatus.active,
    membershipId: lanMembershipId,
    acceptsPrivateTransfers: true,
    privateReceivingCurrency: 'VND',
  ),
  HouseholdMember(
    uid: 'uid-viewer',
    role: HouseholdRole.viewer,
    status: MemberStatus.active,
  ),
  HouseholdMember(
    uid: 'uid-left',
    displayName: 'Hùng',
    role: HouseholdRole.editor,
    status: MemberStatus.left,
  ),
];

/// A pending invite for an editor made at [testNow] minus [age].
Invite testInvite({
  String id = 'invite-1',
  HouseholdRole role = HouseholdRole.editor,
  Duration age = Duration.zero,
}) => Invite(id: id, role: role, createdAt: testNow.subtract(age));

/// One [HouseholdMembersRepository.revokeInvite] call.
typedef RevokeCall = ({String householdId, String inviteId});

/// One [HouseholdMembersRepository.changeRole] call.
typedef ChangeRoleCall = ({
  String householdId,
  String memberUid,
  HouseholdRole role,
});

/// One [HouseholdMembersRepository.transferOwnership] call.
typedef TransferCall = ({String householdId, String memberUid});

/// One [HouseholdMembersRepository.removeMember] call.
typedef RemoveCall = ({String householdId, String memberUid});

/// A [HouseholdMembersRepository] for tests: members and invites are set
/// by hand ([emitMembers], [emitInvites], [membersError], [invitesError]);
/// every call is kept ([created], [revoked], [inviteListens]); writes answer
/// with [createResult] and [revokeResult] (success by default), after
/// [hold] when set. A successful create adds the invite at [testNow], and a
/// confirmed or queued revoke marks it revoked, as the device cache would.
/// The member Commands keep their calls ([roleChanges], [transfers],
/// [removals], [leaves], [deletions]) and answer [changeRoleResult],
/// [transferResult], [removeResult], [leaveResult] and [deleteResult]
/// (success by default), after [hold] when set; on success the members
/// change as the server would write them (a removed or departed member
/// keeps their document with the new status), and the listeners hear it.
class FakeMembersRepository implements HouseholdMembersRepository {
  /// A repository with `members` (by default [testMembers]) and
  /// `invites` (by default none).
  new({this._members = testMembers, this._invites = const []});

  List<HouseholdMember> _members;
  List<Invite> _invites;

  final StreamController<List<HouseholdMember>> _memberChanges =
      StreamController.broadcast();
  final StreamController<List<Invite>> _inviteChanges =
      StreamController.broadcast();

  /// When set, [watchMembers] fails with it.
  Object? membersError;

  /// When set, [watchInvites] fails with it.
  Object? invitesError;

  /// Every [createInvite] call, in order.
  final List<NewInvite> created = [];

  /// Every [revokeInvite] call, in order.
  final List<RevokeCall> revoked = [];

  /// The household ID of every [watchInvites] listen, in order.
  final List<String> inviteListens = [];

  /// How many [watchInvites] listeners are active now.
  int activeInviteListeners = 0;

  /// The answer of [createInvite].
  Result<void, Failure> Function(NewInvite invite) createResult = (_) =>
      const Ok(null);

  /// The answer of [revokeInvite].
  Result<WriteAck, Failure> revokeResult = const Ok(WriteAck.confirmed);

  /// Every [changeRole] call, in order.
  final List<ChangeRoleCall> roleChanges = [];

  /// Every [transferOwnership] call, in order.
  final List<TransferCall> transfers = [];

  /// The answer of [changeRole].
  Result<void, Failure> changeRoleResult = const Ok(null);

  /// The answer of [transferOwnership].
  Result<void, Failure> transferResult = const Ok(null);

  /// Every [removeMember] call, in order.
  final List<RemoveCall> removals = [];

  /// The household ID of every [leaveHousehold] call, in order.
  final List<String> leaves = [];

  /// The answer of [removeMember].
  Result<void, Failure> removeResult = const Ok(null);

  /// The answer of [leaveHousehold].
  Result<void, Failure> leaveResult = const Ok(null);

  /// The household ID of every [deleteHousehold] call, in order.
  final List<String> deletions = [];

  /// The answer of each [deleteHousehold] call, given the number of calls
  /// so far (1 for the first); success by default.
  Result<void, Failure> Function(int call) deleteResult = (_) => const Ok(null);

  /// Called with the household ID on every [deleteHousehold] call, before
  /// it answers: to emit the tombstone the server would write.
  void Function(String householdId)? onDelete;

  /// The uid of the user who calls [transferOwnership] (made an editor on
  /// success) and [leaveHousehold]: the signed-in test user by default.
  String callerUid = testOwnerMember.uid;

  /// When set, every write waits for it before answering.
  Completer<void>? hold;

  /// The members now.
  List<HouseholdMember> get members => _members;

  /// The invites now.
  List<Invite> get invites => _invites;

  /// Sets the members and tells the listeners.
  void emitMembers(List<HouseholdMember> members) {
    _members = members;
    _memberChanges.add(members);
  }

  /// Sets the invites and tells the listeners.
  void emitInvites(List<Invite> invites) {
    _invites = invites;
    _inviteChanges.add(invites);
  }

  /// The members of a household by ID, for a test of several households;
  /// [watchMembers] of any other household answers [members].
  final Map<String, List<HouseholdMember>> membersByHousehold = {};

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) async* {
    final error = membersError;
    if (error != null) {
      yield* Stream.error(error);
      return;
    }
    final own = membersByHousehold[householdId];
    if (own != null) {
      yield own;
      return;
    }
    yield _members;
    yield* _memberChanges.stream;
  }

  @override
  Stream<List<Invite>> watchInvites(String householdId) {
    late final StreamController<List<Invite>> controller;
    StreamSubscription<List<Invite>>? subscription;
    controller = StreamController<List<Invite>>(
      onListen: () {
        inviteListens.add(householdId);
        activeInviteListeners++;
        final error = invitesError;
        if (error != null) {
          controller.addError(error);
          return;
        }
        controller.add(_invites);
        subscription = _inviteChanges.stream.listen(controller.add);
      },
      onCancel: () async {
        activeInviteListeners--;
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<Result<void, Failure>> createInvite(NewInvite invite) async {
    created.add(invite);
    await hold?.future;
    final result = createResult(invite);
    if (result.isOk) {
      emitInvites([
        ..._invites,
        Invite(id: invite.id, role: invite.role, createdAt: testNow),
      ]);
    }
    return result;
  }

  @override
  Future<Result<WriteAck, Failure>> revokeInvite({
    required String householdId,
    required String inviteId,
  }) async {
    revoked.add((householdId: householdId, inviteId: inviteId));
    if (revokeResult.isOk) {
      emitInvites([
        for (final invite in _invites)
          if (invite.id == inviteId)
            Invite(
              id: invite.id,
              role: invite.role,
              createdAt: invite.createdAt,
              revokedAt: testNow,
            )
          else
            invite,
      ]);
    }
    await hold?.future;
    return revokeResult;
  }

  @override
  Future<Result<void, Failure>> changeRole({
    required String householdId,
    required String memberUid,
    required HouseholdRole role,
  }) async {
    roleChanges.add((
      householdId: householdId,
      memberUid: memberUid,
      role: role,
    ));
    await hold?.future;
    final result = changeRoleResult;
    if (result.isOk) {
      emitMembers([
        for (final member in _members)
          if (member.uid == memberUid) _withRole(member, role) else member,
      ]);
    }
    return result;
  }

  @override
  Future<Result<void, Failure>> transferOwnership({
    required String householdId,
    required String memberUid,
  }) async {
    transfers.add((householdId: householdId, memberUid: memberUid));
    await hold?.future;
    final result = transferResult;
    if (result.isOk) {
      emitMembers([
        for (final member in _members)
          if (member.uid == memberUid)
            _withRole(member, HouseholdRole.owner)
          else if (member.uid == callerUid)
            _withRole(member, HouseholdRole.editor)
          else
            member,
      ]);
    }
    return result;
  }

  @override
  Future<Result<void, Failure>> removeMember({
    required String householdId,
    required String memberUid,
  }) async {
    removals.add((householdId: householdId, memberUid: memberUid));
    await hold?.future;
    final result = removeResult;
    if (result.isOk) _endMembership(memberUid, MemberStatus.removed);
    return result;
  }

  @override
  Future<Result<void, Failure>> leaveHousehold(String householdId) async {
    leaves.add(householdId);
    await hold?.future;
    final result = leaveResult;
    if (result.isOk) _endMembership(callerUid, MemberStatus.left);
    return result;
  }

  @override
  Future<Result<void, Failure>> deleteHousehold(String householdId) async {
    deletions.add(householdId);
    await hold?.future;
    final emitTombstone = onDelete;
    if (emitTombstone != null) {
      emitTombstone(householdId);
      // Lets the listeners hear it before the answer, as the server commits
      // the tombstone before it answers.
      await Future<void>.delayed(Duration.zero);
    }
    return deleteResult(deletions.length);
  }

  void _endMembership(String uid, MemberStatus status) => emitMembers([
    for (final member in _members)
      if (member.uid == uid)
        HouseholdMember(
          uid: member.uid,
          displayName: member.displayName,
          role: member.role,
          status: status,
        )
      else
        member,
  ]);

  static HouseholdMember _withRole(
    HouseholdMember member,
    HouseholdRole role,
  ) => HouseholdMember(
    uid: member.uid,
    displayName: member.displayName,
    role: role,
    status: member.status,
  );

  /// Closes the streams.
  Future<void> dispose() async {
    await _memberChanges.close();
    await _inviteChanges.close();
  }
}

/// Shares nothing: keeps every text in [texts] and answers [opens].
class FakeTextSharer {
  /// Whether the share sheet "opens".
  bool opens = true;

  /// Every text shared, in order.
  final List<String> texts = [];

  /// The `TextSharer` function.
  Future<bool> call(String text) async {
    texts.add(text);
    return opens;
  }
}

/// The web address invite links lead to in tests.
final Uri testInviteOrigin = Uri.parse('https://ourmoney.test');
