// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'account_deletion_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The [DeleteAccount] use case on the app's account repository (Story
/// 5.4).

@ProviderFor(deleteAccount)
final deleteAccountProvider = DeleteAccountProvider._();

/// The [DeleteAccount] use case on the app's account repository (Story
/// 5.4).

final class DeleteAccountProvider
    extends $FunctionalProvider<DeleteAccount, DeleteAccount, DeleteAccount>
    with $Provider<DeleteAccount> {
  /// The [DeleteAccount] use case on the app's account repository (Story
  /// 5.4).
  DeleteAccountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deleteAccountProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deleteAccountHash();

  @$internal
  @override
  $ProviderElement<DeleteAccount> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DeleteAccount create(Ref ref) {
    return deleteAccount(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeleteAccount value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeleteAccount>(value),
    );
  }
}

String _$deleteAccountHash() => r'f556b61954bb1951f7343b6d8613085b1b1e3501';

/// Every member of household [householdId], whatever their status, then
/// every change: for the plan of S37, which covers every household of the
/// user, not only the one shown.

@ProviderFor(membersOfHousehold)
final membersOfHouseholdProvider = MembersOfHouseholdFamily._();

/// Every member of household [householdId], whatever their status, then
/// every change: for the plan of S37, which covers every household of the
/// user, not only the one shown.

final class MembersOfHouseholdProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<HouseholdMember>>,
          List<HouseholdMember>,
          Stream<List<HouseholdMember>>
        >
    with
        $FutureModifier<List<HouseholdMember>>,
        $StreamProvider<List<HouseholdMember>> {
  /// Every member of household [householdId], whatever their status, then
  /// every change: for the plan of S37, which covers every household of the
  /// user, not only the one shown.
  MembersOfHouseholdProvider._({
    required MembersOfHouseholdFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'membersOfHouseholdProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$membersOfHouseholdHash();

  @override
  String toString() {
    return r'membersOfHouseholdProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<HouseholdMember>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<HouseholdMember>> create(Ref ref) {
    final argument = this.argument as String;
    return membersOfHousehold(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MembersOfHouseholdProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$membersOfHouseholdHash() =>
    r'bd3651cd058cd84779b0048f1cd291608a319afe';

/// Every member of household [householdId], whatever their status, then
/// every change: for the plan of S37, which covers every household of the
/// user, not only the one shown.

final class MembersOfHouseholdFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<HouseholdMember>>, String> {
  MembersOfHouseholdFamily._()
    : super(
        retry: null,
        name: r'membersOfHouseholdProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Every member of household [householdId], whatever their status, then
  /// every change: for the plan of S37, which covers every household of the
  /// user, not only the one shown.

  MembersOfHouseholdProvider call(String householdId) =>
      MembersOfHouseholdProvider._(argument: householdId, from: this);

  @override
  String toString() => r'membersOfHouseholdProvider';
}

/// The [AccountDeletionPreview] of the signed-in user
/// ([accountDeletionPlanOf] on the memberships and the members of every
/// active household), or `null` while any of them, or the name of any of
/// those households, is still loading. A failed read stays `null`: step 1
/// keeps "Tiếp tục" off.

@ProviderFor(accountDeletionPreview)
final accountDeletionPreviewProvider = AccountDeletionPreviewProvider._();

/// The [AccountDeletionPreview] of the signed-in user
/// ([accountDeletionPlanOf] on the memberships and the members of every
/// active household), or `null` while any of them, or the name of any of
/// those households, is still loading. A failed read stays `null`: step 1
/// keeps "Tiếp tục" off.

final class AccountDeletionPreviewProvider
    extends
        $FunctionalProvider<
          AccountDeletionPreview?,
          AccountDeletionPreview?,
          AccountDeletionPreview?
        >
    with $Provider<AccountDeletionPreview?> {
  /// The [AccountDeletionPreview] of the signed-in user
  /// ([accountDeletionPlanOf] on the memberships and the members of every
  /// active household), or `null` while any of them, or the name of any of
  /// those households, is still loading. A failed read stays `null`: step 1
  /// keeps "Tiếp tục" off.
  AccountDeletionPreviewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountDeletionPreviewProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountDeletionPreviewHash();

  @$internal
  @override
  $ProviderElement<AccountDeletionPreview?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AccountDeletionPreview? create(Ref ref) {
    return accountDeletionPreview(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountDeletionPreview? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountDeletionPreview?>(value),
    );
  }
}

String _$accountDeletionPreviewHash() =>
    r'44bcd13b7760bb90b177d958cd06667426254147';

/// Deletes the user's account (Story 5.4, FR-31, CR-1, AD-15) from S37,
/// and clears the device afterwards.
///
/// - [deleteAccount] sends [DeleteAccount]. On success it clears the device
///   without waiting for the sync ([SignOutController.signOutWithoutSync]:
///   the push token, sign-out, the outbox, the drafts and the Firestore
///   cache, a reload on web), then answers `Ok`; S37 closes and calls
///   [SignOutController.finish], which lets the router go to S1. On a
///   failure while the account already carries the tombstone
///   ([accountDeletedProvider]: the server committed, the job stopped or
///   the answer was lost) it calls the Command up to [retries] more times
///   to finish the job, then clears the device all the same and answers
///   `Ok`. Any other failure is back to [AccountDeletionPhase.idle] and
///   returned for S34 to report.
/// - When the account of the signed-in user carries the tombstone while
///   nothing runs (the app opens after a deletion that stopped, or another
///   device deleted the account), it sends `deleteAccount` once to continue
///   the job, then clears the device and goes to S1 whatever the answer.
///
/// While it is not [AccountDeletionPhase.idle], or the tombstone is there,
/// `HouseholdExitController` shows no notice about the households the
/// deletion ends.

@ProviderFor(AccountDeletionController)
final accountDeletionControllerProvider = AccountDeletionControllerProvider._();

/// Deletes the user's account (Story 5.4, FR-31, CR-1, AD-15) from S37,
/// and clears the device afterwards.
///
/// - [deleteAccount] sends [DeleteAccount]. On success it clears the device
///   without waiting for the sync ([SignOutController.signOutWithoutSync]:
///   the push token, sign-out, the outbox, the drafts and the Firestore
///   cache, a reload on web), then answers `Ok`; S37 closes and calls
///   [SignOutController.finish], which lets the router go to S1. On a
///   failure while the account already carries the tombstone
///   ([accountDeletedProvider]: the server committed, the job stopped or
///   the answer was lost) it calls the Command up to [retries] more times
///   to finish the job, then clears the device all the same and answers
///   `Ok`. Any other failure is back to [AccountDeletionPhase.idle] and
///   returned for S34 to report.
/// - When the account of the signed-in user carries the tombstone while
///   nothing runs (the app opens after a deletion that stopped, or another
///   device deleted the account), it sends `deleteAccount` once to continue
///   the job, then clears the device and goes to S1 whatever the answer.
///
/// While it is not [AccountDeletionPhase.idle], or the tombstone is there,
/// `HouseholdExitController` shows no notice about the households the
/// deletion ends.
final class AccountDeletionControllerProvider
    extends $NotifierProvider<AccountDeletionController, AccountDeletionPhase> {
  /// Deletes the user's account (Story 5.4, FR-31, CR-1, AD-15) from S37,
  /// and clears the device afterwards.
  ///
  /// - [deleteAccount] sends [DeleteAccount]. On success it clears the device
  ///   without waiting for the sync ([SignOutController.signOutWithoutSync]:
  ///   the push token, sign-out, the outbox, the drafts and the Firestore
  ///   cache, a reload on web), then answers `Ok`; S37 closes and calls
  ///   [SignOutController.finish], which lets the router go to S1. On a
  ///   failure while the account already carries the tombstone
  ///   ([accountDeletedProvider]: the server committed, the job stopped or
  ///   the answer was lost) it calls the Command up to [retries] more times
  ///   to finish the job, then clears the device all the same and answers
  ///   `Ok`. Any other failure is back to [AccountDeletionPhase.idle] and
  ///   returned for S34 to report.
  /// - When the account of the signed-in user carries the tombstone while
  ///   nothing runs (the app opens after a deletion that stopped, or another
  ///   device deleted the account), it sends `deleteAccount` once to continue
  ///   the job, then clears the device and goes to S1 whatever the answer.
  ///
  /// While it is not [AccountDeletionPhase.idle], or the tombstone is there,
  /// `HouseholdExitController` shows no notice about the households the
  /// deletion ends.
  AccountDeletionControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountDeletionControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountDeletionControllerHash();

  @$internal
  @override
  AccountDeletionController create() => AccountDeletionController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountDeletionPhase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountDeletionPhase>(value),
    );
  }
}

String _$accountDeletionControllerHash() =>
    r'fbe731375cdf0cb1b53ffab2d6bf5809109e896d';

/// Deletes the user's account (Story 5.4, FR-31, CR-1, AD-15) from S37,
/// and clears the device afterwards.
///
/// - [deleteAccount] sends [DeleteAccount]. On success it clears the device
///   without waiting for the sync ([SignOutController.signOutWithoutSync]:
///   the push token, sign-out, the outbox, the drafts and the Firestore
///   cache, a reload on web), then answers `Ok`; S37 closes and calls
///   [SignOutController.finish], which lets the router go to S1. On a
///   failure while the account already carries the tombstone
///   ([accountDeletedProvider]: the server committed, the job stopped or
///   the answer was lost) it calls the Command up to [retries] more times
///   to finish the job, then clears the device all the same and answers
///   `Ok`. Any other failure is back to [AccountDeletionPhase.idle] and
///   returned for S34 to report.
/// - When the account of the signed-in user carries the tombstone while
///   nothing runs (the app opens after a deletion that stopped, or another
///   device deleted the account), it sends `deleteAccount` once to continue
///   the job, then clears the device and goes to S1 whatever the answer.
///
/// While it is not [AccountDeletionPhase.idle], or the tombstone is there,
/// `HouseholdExitController` shows no notice about the households the
/// deletion ends.

abstract class _$AccountDeletionController
    extends $Notifier<AccountDeletionPhase> {
  AccountDeletionPhase build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AccountDeletionPhase, AccountDeletionPhase>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AccountDeletionPhase, AccountDeletionPhase>,
              AccountDeletionPhase,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
