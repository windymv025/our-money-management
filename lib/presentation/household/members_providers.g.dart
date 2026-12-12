// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'members_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The active members of the current household as S21 lists them
/// ([membersForDisplay]): loading until the repository answers, then every
/// change; empty while there is no household.

@ProviderFor(householdMembers)
final householdMembersProvider = HouseholdMembersProvider._();

/// The active members of the current household as S21 lists them
/// ([membersForDisplay]): loading until the repository answers, then every
/// change; empty while there is no household.

final class HouseholdMembersProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<HouseholdMember>>,
          List<HouseholdMember>,
          Stream<List<HouseholdMember>>
        >
    with
        $FutureModifier<List<HouseholdMember>>,
        $StreamProvider<List<HouseholdMember>> {
  /// The active members of the current household as S21 lists them
  /// ([membersForDisplay]): loading until the repository answers, then every
  /// change; empty while there is no household.
  HouseholdMembersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdMembersProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdMembersHash();

  @$internal
  @override
  $StreamProviderElement<List<HouseholdMember>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<HouseholdMember>> create(Ref ref) {
    return householdMembers(ref);
  }
}

String _$householdMembersHash() => r'cdd3cdfecde93de2bfb3dd60ac3fc510eb022a26';

/// The ID of the current household when the user may manage its members
/// ([HouseholdPermission.manageMembers], the owner), otherwise `null`.

@ProviderFor(managedHouseholdId)
final managedHouseholdIdProvider = ManagedHouseholdIdProvider._();

/// The ID of the current household when the user may manage its members
/// ([HouseholdPermission.manageMembers], the owner), otherwise `null`.

final class ManagedHouseholdIdProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The ID of the current household when the user may manage its members
  /// ([HouseholdPermission.manageMembers], the owner), otherwise `null`.
  ManagedHouseholdIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'managedHouseholdIdProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$managedHouseholdIdHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return managedHouseholdId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$managedHouseholdIdHash() =>
    r'd7c36cb095af67f17aa77ba1d94920e77ef89cef';

/// The pending invites of the current household, newest first
/// ([invite_list.pendingInvites] at the time of each answer).
///
/// Listens to the invites only while the user may manage members (the
/// rules let only the owner read them): for anyone else, and as soon as
/// the owner loses that right, it is an empty list and no listener runs.

@ProviderFor(pendingInvites)
final pendingInvitesProvider = PendingInvitesProvider._();

/// The pending invites of the current household, newest first
/// ([invite_list.pendingInvites] at the time of each answer).
///
/// Listens to the invites only while the user may manage members (the
/// rules let only the owner read them): for anyone else, and as soon as
/// the owner loses that right, it is an empty list and no listener runs.

final class PendingInvitesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Invite>>,
          List<Invite>,
          Stream<List<Invite>>
        >
    with $FutureModifier<List<Invite>>, $StreamProvider<List<Invite>> {
  /// The pending invites of the current household, newest first
  /// ([invite_list.pendingInvites] at the time of each answer).
  ///
  /// Listens to the invites only while the user may manage members (the
  /// rules let only the owner read them): for anyone else, and as soon as
  /// the owner loses that right, it is an empty list and no listener runs.
  PendingInvitesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingInvitesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingInvitesHash();

  @$internal
  @override
  $StreamProviderElement<List<Invite>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Invite>> create(Ref ref) {
    return pendingInvites(ref);
  }
}

String _$pendingInvitesHash() => r'e69f208a2d0e4fbf0154c5bb14350fc923d308a0';

/// The [CreateInvite] use case on the app's members repository.

@ProviderFor(createInvite)
final createInviteProvider = CreateInviteProvider._();

/// The [CreateInvite] use case on the app's members repository.

final class CreateInviteProvider
    extends $FunctionalProvider<CreateInvite, CreateInvite, CreateInvite>
    with $Provider<CreateInvite> {
  /// The [CreateInvite] use case on the app's members repository.
  CreateInviteProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'createInviteProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$createInviteHash();

  @$internal
  @override
  $ProviderElement<CreateInvite> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CreateInvite create(Ref ref) {
    return createInvite(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CreateInvite value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CreateInvite>(value),
    );
  }
}

String _$createInviteHash() => r'2a457c881df96176f3be0df1226319add807ccf7';

/// The [RevokeInvite] use case on the app's members repository.

@ProviderFor(revokeInvite)
final revokeInviteProvider = RevokeInviteProvider._();

/// The [RevokeInvite] use case on the app's members repository.

final class RevokeInviteProvider
    extends $FunctionalProvider<RevokeInvite, RevokeInvite, RevokeInvite>
    with $Provider<RevokeInvite> {
  /// The [RevokeInvite] use case on the app's members repository.
  RevokeInviteProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'revokeInviteProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$revokeInviteHash();

  @$internal
  @override
  $ProviderElement<RevokeInvite> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  RevokeInvite create(Ref ref) {
    return revokeInvite(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RevokeInvite value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RevokeInvite>(value),
    );
  }
}

String _$revokeInviteHash() => r'3529f2051086dd6a17155843014ef73752605965';

/// Makes one invite for the invite sheet of S21: the owner picks the role,
/// then the invite is written and confirmed by the server ([CreateInvite]).
/// "Thử lại" ([retry]) makes a new invite with the same role; the one that
/// was not confirmed is revoked by the repository.

@ProviderFor(InviteController)
final inviteControllerProvider = InviteControllerProvider._();

/// Makes one invite for the invite sheet of S21: the owner picks the role,
/// then the invite is written and confirmed by the server ([CreateInvite]).
/// "Thử lại" ([retry]) makes a new invite with the same role; the one that
/// was not confirmed is revoked by the repository.
final class InviteControllerProvider
    extends $NotifierProvider<InviteController, InviteFlowState> {
  /// Makes one invite for the invite sheet of S21: the owner picks the role,
  /// then the invite is written and confirmed by the server ([CreateInvite]).
  /// "Thử lại" ([retry]) makes a new invite with the same role; the one that
  /// was not confirmed is revoked by the repository.
  InviteControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'inviteControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$inviteControllerHash();

  @$internal
  @override
  InviteController create() => InviteController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InviteFlowState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InviteFlowState>(value),
    );
  }
}

String _$inviteControllerHash() => r'94030a0db0bb787065656f7dd4e8f4beb55cba63';

/// Makes one invite for the invite sheet of S21: the owner picks the role,
/// then the invite is written and confirmed by the server ([CreateInvite]).
/// "Thử lại" ([retry]) makes a new invite with the same role; the one that
/// was not confirmed is revoked by the repository.

abstract class _$InviteController extends $Notifier<InviteFlowState> {
  InviteFlowState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<InviteFlowState, InviteFlowState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<InviteFlowState, InviteFlowState>,
              InviteFlowState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The [ChangeMemberRole] use case on the app's members repository.

@ProviderFor(changeMemberRole)
final changeMemberRoleProvider = ChangeMemberRoleProvider._();

/// The [ChangeMemberRole] use case on the app's members repository.

final class ChangeMemberRoleProvider
    extends
        $FunctionalProvider<
          ChangeMemberRole,
          ChangeMemberRole,
          ChangeMemberRole
        >
    with $Provider<ChangeMemberRole> {
  /// The [ChangeMemberRole] use case on the app's members repository.
  ChangeMemberRoleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'changeMemberRoleProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$changeMemberRoleHash();

  @$internal
  @override
  $ProviderElement<ChangeMemberRole> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ChangeMemberRole create(Ref ref) {
    return changeMemberRole(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChangeMemberRole value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChangeMemberRole>(value),
    );
  }
}

String _$changeMemberRoleHash() => r'53bd111845b6f5264a1da4dfd06af98ed1b6b2f1';

/// The [TransferOwnership] use case on the app's members repository.

@ProviderFor(transferOwnership)
final transferOwnershipProvider = TransferOwnershipProvider._();

/// The [TransferOwnership] use case on the app's members repository.

final class TransferOwnershipProvider
    extends
        $FunctionalProvider<
          TransferOwnership,
          TransferOwnership,
          TransferOwnership
        >
    with $Provider<TransferOwnership> {
  /// The [TransferOwnership] use case on the app's members repository.
  TransferOwnershipProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'transferOwnershipProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$transferOwnershipHash();

  @$internal
  @override
  $ProviderElement<TransferOwnership> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  TransferOwnership create(Ref ref) {
    return transferOwnership(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TransferOwnership value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TransferOwnership>(value),
    );
  }
}

String _$transferOwnershipHash() => r'731dc9b6b44f621d5a5a58eeba54b34d779d3bbe';

/// The [RemoveMember] use case on the app's members repository.

@ProviderFor(removeMember)
final removeMemberProvider = RemoveMemberProvider._();

/// The [RemoveMember] use case on the app's members repository.

final class RemoveMemberProvider
    extends $FunctionalProvider<RemoveMember, RemoveMember, RemoveMember>
    with $Provider<RemoveMember> {
  /// The [RemoveMember] use case on the app's members repository.
  RemoveMemberProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'removeMemberProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$removeMemberHash();

  @$internal
  @override
  $ProviderElement<RemoveMember> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  RemoveMember create(Ref ref) {
    return removeMember(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RemoveMember value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RemoveMember>(value),
    );
  }
}

String _$removeMemberHash() => r'809e2abc225d921b6608bf4074e1c0f6589241ae';

/// The [LeaveHousehold] use case on the app's members repository.

@ProviderFor(leaveHousehold)
final leaveHouseholdProvider = LeaveHouseholdProvider._();

/// The [LeaveHousehold] use case on the app's members repository.

final class LeaveHouseholdProvider
    extends $FunctionalProvider<LeaveHousehold, LeaveHousehold, LeaveHousehold>
    with $Provider<LeaveHousehold> {
  /// The [LeaveHousehold] use case on the app's members repository.
  LeaveHouseholdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'leaveHouseholdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$leaveHouseholdHash();

  @$internal
  @override
  $ProviderElement<LeaveHousehold> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LeaveHousehold create(Ref ref) {
    return leaveHousehold(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LeaveHousehold value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LeaveHousehold>(value),
    );
  }
}

String _$leaveHouseholdHash() => r'b775584b4980403853cd435933d8c713c84380d9';

/// The [DeleteHousehold] use case on the app's members repository (Story
/// 5.3).

@ProviderFor(deleteHousehold)
final deleteHouseholdProvider = DeleteHouseholdProvider._();

/// The [DeleteHousehold] use case on the app's members repository (Story
/// 5.3).

final class DeleteHouseholdProvider
    extends
        $FunctionalProvider<DeleteHousehold, DeleteHousehold, DeleteHousehold>
    with $Provider<DeleteHousehold> {
  /// The [DeleteHousehold] use case on the app's members repository (Story
  /// 5.3).
  DeleteHouseholdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deleteHouseholdProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deleteHouseholdHash();

  @$internal
  @override
  $ProviderElement<DeleteHousehold> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DeleteHousehold create(Ref ref) {
    return deleteHousehold(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeleteHousehold value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeleteHousehold>(value),
    );
  }
}

String _$deleteHouseholdHash() => r'f1f608ff6fc7494f8be42471c6bba66221632efd';

/// The active member [memberUid] of the current household, as S22 shows
/// them: loading while the household is read for the first time, then
/// loading and errors as [householdMembersProvider], then the member, or
/// `null` when they are not an active member (they left, were removed, or
/// never were).

@ProviderFor(activeMember)
final activeMemberProvider = ActiveMemberFamily._();

/// The active member [memberUid] of the current household, as S22 shows
/// them: loading while the household is read for the first time, then
/// loading and errors as [householdMembersProvider], then the member, or
/// `null` when they are not an active member (they left, were removed, or
/// never were).

final class ActiveMemberProvider
    extends
        $FunctionalProvider<
          AsyncValue<HouseholdMember?>,
          AsyncValue<HouseholdMember?>,
          AsyncValue<HouseholdMember?>
        >
    with $Provider<AsyncValue<HouseholdMember?>> {
  /// The active member [memberUid] of the current household, as S22 shows
  /// them: loading while the household is read for the first time, then
  /// loading and errors as [householdMembersProvider], then the member, or
  /// `null` when they are not an active member (they left, were removed, or
  /// never were).
  ActiveMemberProvider._({
    required ActiveMemberFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'activeMemberProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$activeMemberHash();

  @override
  String toString() {
    return r'activeMemberProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<AsyncValue<HouseholdMember?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<HouseholdMember?> create(Ref ref) {
    final argument = this.argument as String;
    return activeMember(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<HouseholdMember?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<HouseholdMember?>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ActiveMemberProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$activeMemberHash() => r'd36478d3481aff7c2b0d9d428f0b2cd507cba99b';

/// The active member [memberUid] of the current household, as S22 shows
/// them: loading while the household is read for the first time, then
/// loading and errors as [householdMembersProvider], then the member, or
/// `null` when they are not an active member (they left, were removed, or
/// never were).

final class ActiveMemberFamily extends $Family
    with $FunctionalFamilyOverride<AsyncValue<HouseholdMember?>, String> {
  ActiveMemberFamily._()
    : super(
        retry: null,
        name: r'activeMemberProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The active member [memberUid] of the current household, as S22 shows
  /// them: loading while the household is read for the first time, then
  /// loading and errors as [householdMembersProvider], then the member, or
  /// `null` when they are not an active member (they left, were removed, or
  /// never were).

  ActiveMemberProvider call(String memberUid) =>
      ActiveMemberProvider._(argument: memberUid, from: this);

  @override
  String toString() => r'activeMemberProvider';
}

/// Whether the user may change the role of member [memberUid], hand the
/// household over to them or remove them on S22: the user manages members
/// ([managedHouseholdIdProvider]), and the member is active, not the user
/// and not the owner.

@ProviderFor(canManageMember)
final canManageMemberProvider = CanManageMemberFamily._();

/// Whether the user may change the role of member [memberUid], hand the
/// household over to them or remove them on S22: the user manages members
/// ([managedHouseholdIdProvider]), and the member is active, not the user
/// and not the owner.

final class CanManageMemberProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the user may change the role of member [memberUid], hand the
  /// household over to them or remove them on S22: the user manages members
  /// ([managedHouseholdIdProvider]), and the member is active, not the user
  /// and not the owner.
  CanManageMemberProvider._({
    required CanManageMemberFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'canManageMemberProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$canManageMemberHash();

  @override
  String toString() {
    return r'canManageMemberProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as String;
    return canManageMember(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CanManageMemberProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$canManageMemberHash() => r'b5a187f506387097e58653d71f3bc68d65b548c4';

/// Whether the user may change the role of member [memberUid], hand the
/// household over to them or remove them on S22: the user manages members
/// ([managedHouseholdIdProvider]), and the member is active, not the user
/// and not the owner.

final class CanManageMemberFamily extends $Family
    with $FunctionalFamilyOverride<bool, String> {
  CanManageMemberFamily._()
    : super(
        retry: null,
        name: r'canManageMemberProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the user may change the role of member [memberUid], hand the
  /// household over to them or remove them on S22: the user manages members
  /// ([managedHouseholdIdProvider]), and the member is active, not the user
  /// and not the owner.

  CanManageMemberProvider call(String memberUid) =>
      CanManageMemberProvider._(argument: memberUid, from: this);

  @override
  String toString() => r'canManageMemberProvider';
}

/// Sends the actions of S22 on member [memberUid], one at a time: the state
/// is whether one is on its way (busy).

@ProviderFor(MemberActionController)
final memberActionControllerProvider = MemberActionControllerFamily._();

/// Sends the actions of S22 on member [memberUid], one at a time: the state
/// is whether one is on its way (busy).
final class MemberActionControllerProvider
    extends $NotifierProvider<MemberActionController, bool> {
  /// Sends the actions of S22 on member [memberUid], one at a time: the state
  /// is whether one is on its way (busy).
  MemberActionControllerProvider._({
    required MemberActionControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'memberActionControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$memberActionControllerHash();

  @override
  String toString() {
    return r'memberActionControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  MemberActionController create() => MemberActionController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MemberActionControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$memberActionControllerHash() =>
    r'b0779f7c55a8a82bd749ccd4d7ae6f837448b374';

/// Sends the actions of S22 on member [memberUid], one at a time: the state
/// is whether one is on its way (busy).

final class MemberActionControllerFamily extends $Family
    with
        $ClassFamilyOverride<MemberActionController, bool, bool, bool, String> {
  MemberActionControllerFamily._()
    : super(
        retry: null,
        name: r'memberActionControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Sends the actions of S22 on member [memberUid], one at a time: the state
  /// is whether one is on its way (busy).

  MemberActionControllerProvider call(String memberUid) =>
      MemberActionControllerProvider._(argument: memberUid, from: this);

  @override
  String toString() => r'memberActionControllerProvider';
}

/// Sends the actions of S22 on member [memberUid], one at a time: the state
/// is whether one is on its way (busy).

abstract class _$MemberActionController extends $Notifier<bool> {
  late final _$args = ref.$arg as String;
  String get memberUid => _$args;

  bool build(String memberUid);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
