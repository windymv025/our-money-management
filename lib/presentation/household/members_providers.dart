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
