import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart' hide pendingInvites;
import 'package:our_money/domain/household/invite.dart'
    as invite_list
    show pendingInvites;
import 'package:our_money/domain/household/invite_use_cases.dart';
import 'package:our_money/domain/household/member_exit.dart';
import 'package:our_money/domain/household/member_role_use_cases.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'members_providers.g.dart';

/// The active members of the current household as S21 lists them
/// ([membersForDisplay]): loading until the repository answers, then every
/// change; empty while there is no household.
@riverpod
Stream<List<HouseholdMember>> householdMembers(Ref ref) {
  final householdId = ref.watch(
    currentHouseholdProvider.select((household) => household.value?.id),
  );
  if (householdId == null) return Stream.value(const []);
  return ref
      .watch(membersRepositoryProvider)
      .watchMembers(householdId)
      .map(membersForDisplay);
}

/// The ID of the current household when the user may manage its members
/// ([HouseholdPermission.manageMembers], the owner), otherwise `null`.
@riverpod
String? managedHouseholdId(Ref ref) => ref.watch(
  currentHouseholdProvider.select((state) {
    final household = state.value;
    return household != null && household.can(HouseholdPermission.manageMembers)
        ? household.id
        : null;
  }),
);

/// The pending invites of the current household, newest first
/// ([invite_list.pendingInvites] at the time of each answer).
///
/// Listens to the invites only while the user may manage members (the
/// rules let only the owner read them): for anyone else, and as soon as
/// the owner loses that right, it is an empty list and no listener runs.
@riverpod
Stream<List<Invite>> pendingInvites(Ref ref) {
  final householdId = ref.watch(managedHouseholdIdProvider);
  if (householdId == null) return Stream.value(const []);
  final clock = ref.watch(appClockProvider);
  return ref
      .watch(membersRepositoryProvider)
      .watchInvites(householdId)
      .map((invites) => invite_list.pendingInvites(invites, clock()));
}

/// The [CreateInvite] use case on the app's members repository.
@riverpod
CreateInvite createInvite(Ref ref) =>
    CreateInvite(ref.watch(membersRepositoryProvider));

/// The [RevokeInvite] use case on the app's members repository.
@riverpod
RevokeInvite revokeInvite(Ref ref) =>
    RevokeInvite(ref.watch(membersRepositoryProvider));

/// Where making an invite is: choosing the [role] (nothing else set),
/// waiting for the server ([busy]), done ([created]) or failed
/// ([failure]).
@immutable
final class InviteFlowState {
  /// Creates a state; by default choosing the role.
  const new({this.role, this.busy = false, this.created, this.failure});

  /// The role chosen, once chosen.
  final HouseholdRole? role;

  /// Whether the invite is being made and confirmed.
  final bool busy;

  /// The invite the server confirmed.
  final CreatedInvite? created;

  /// Why the last attempt failed.
  final Failure? failure;
}

/// Makes one invite for the invite sheet of S21: the owner picks the role,
/// then the invite is written and confirmed by the server ([CreateInvite]).
/// "Thử lại" ([retry]) makes a new invite with the same role; the one that
/// was not confirmed is revoked by the repository.
@riverpod
class InviteController extends _$InviteController {
  @override
  InviteFlowState build() => const InviteFlowState();

  /// Makes an invite for [role]. Does nothing while one is being made or
  /// once one was made. Fails with [PermissionDeniedFailure] at once when
  /// the user may not manage members.
  Future<void> create(HouseholdRole role) async {
    if (state.busy || state.created != null) return;
    final householdId = ref.read(managedHouseholdIdProvider);
    final uid = ref.read(authStateProvider).value?.uid;
    if (householdId == null || uid == null) {
      state = InviteFlowState(
        role: role,
        failure: const PermissionDeniedFailure(),
      );
      return;
    }
    state = InviteFlowState(role: role, busy: true);
    final result = await ref.read(createInviteProvider)(
      householdId: householdId,
      role: role,
      createdBy: uid,
    );
    if (!ref.mounted) return;
    state = switch (result) {
      Ok(:final value) => InviteFlowState(role: role, created: value),
      Err(:final error) => InviteFlowState(role: role, failure: error),
    };
  }

  /// Makes a new invite with the role of the attempt that failed.
  Future<void> retry() async {
    final role = state.role;
    if (role == null || state.failure == null) return;
    state = const InviteFlowState();
    await create(role);
  }
}

/// The [ChangeMemberRole] use case on the app's members repository.
@riverpod
ChangeMemberRole changeMemberRole(Ref ref) =>
    ChangeMemberRole(ref.watch(membersRepositoryProvider));

/// The [TransferOwnership] use case on the app's members repository.
@riverpod
TransferOwnership transferOwnership(Ref ref) =>
    TransferOwnership(ref.watch(membersRepositoryProvider));

/// The [RemoveMember] use case on the app's members repository.
@riverpod
RemoveMember removeMember(Ref ref) =>
    RemoveMember(ref.watch(membersRepositoryProvider));

/// The [LeaveHousehold] use case on the app's members repository.
@Riverpod(keepAlive: true)
LeaveHousehold leaveHousehold(Ref ref) =>
    LeaveHousehold(ref.watch(membersRepositoryProvider));

/// The [DeleteHousehold] use case on the app's members repository (Story
/// 5.3).
@Riverpod(keepAlive: true)
DeleteHousehold deleteHousehold(Ref ref) =>
    DeleteHousehold(ref.watch(membersRepositoryProvider));

/// The active member [memberUid] of the current household, as S22 shows
/// them: loading while the household is read for the first time, then
/// loading and errors as [householdMembersProvider], then the member, or
/// `null` when they are not an active member (they left, were removed, or
/// never were).
@riverpod
AsyncValue<HouseholdMember?> activeMember(Ref ref, String memberUid) {
  final householdLoading = ref.watch(
    currentHouseholdProvider.select(
      (state) => !state.hasValue && !state.hasError,
    ),
  );
  if (householdLoading) return const AsyncLoading();
  return ref
      .watch(householdMembersProvider)
      .whenData(
        (members) => members.where((m) => m.uid == memberUid).firstOrNull,
      );
}

/// Whether the user may change the role of member [memberUid], hand the
/// household over to them or remove them on S22: the user manages members
/// ([managedHouseholdIdProvider]), and the member is active, not the user
/// and not the owner.
@riverpod
bool canManageMember(Ref ref, String memberUid) {
  if (ref.watch(managedHouseholdIdProvider) == null) return false;
  final uid = ref.watch(authStateProvider.select((auth) => auth.value?.uid));
  if (uid == null || uid == memberUid) return false;
  final member = ref.watch(activeMemberProvider(memberUid)).value;
  return member != null && member.role != HouseholdRole.owner;
}

/// Sends the actions of S22 on member [memberUid], one at a time: the state
/// is whether one is on its way (busy).
@riverpod
class MemberActionController extends _$MemberActionController {
  @override
  bool build(String memberUid) => false;

  /// Gives the member [role] ([ChangeMemberRole]). `null` while another
  /// action is on its way (nothing is sent); [PermissionDeniedFailure] at
  /// once when the user may not manage members.
  Future<Result<void, Failure>?> changeRole(HouseholdRole role) => _run(
    (householdId) => ref.read(changeMemberRoleProvider)(
      householdId: householdId,
      memberUid: memberUid,
      role: role,
    ),
  );

  /// Hands the household over to the member ([TransferOwnership]); answers
  /// like [changeRole].
  Future<Result<void, Failure>?> transferOwnership() => _run(
    (householdId) => ref.read(transferOwnershipProvider)(
      householdId: householdId,
      memberUid: memberUid,
    ),
  );

  /// Removes the member from the household ([RemoveMember]); answers like
  /// [changeRole].
  Future<Result<void, Failure>?> removeMember() => _run(
    (householdId) => ref.read(removeMemberProvider)(
      householdId: householdId,
      memberUid: memberUid,
    ),
  );

  Future<Result<void, Failure>?> _run(
    Future<Result<void, Failure>> Function(String householdId) send,
  ) async {
    if (state) return null;
    final householdId = ref.read(managedHouseholdIdProvider);
    if (householdId == null) return const Err(PermissionDeniedFailure());
    state = true;
    try {
      return await send(householdId);
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
