// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'household_exit_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Notices, anywhere in the app, that a membership of the user ended, and
/// clears the device afterwards (FR-6, AD-15).
///
/// - It listens to `householdMembershipsProvider` ([endedHouseholdIdsOf],
///   [deletedHouseholdIdsOf]): a membership that goes from `active` to
///   `left` or `removed` while the app is open ([HouseholdExitReason.ended]),
///   or whose household gets `household_deleted_at` or disappears
///   ([HouseholdExitReason.deleted], Story 5.3). It remembers the name of
///   every household `currentHouseholdProvider` shows, by ID.
/// - A household this device is leaving or deleting ([leave],
///   [deleteHousehold]) is skipped. Any other, while
///   [HouseholdExitPhase.idle], shows the notice
///   ([HouseholdExitPhase.notice]) with the remembered name and its reason.
///   While the notice or the cleaning runs nothing changes: one cleaning
///   clears the whole cache. One that ends while [leave] or
///   [deleteHousehold] runs shows its notice if that call fails.
/// - [acknowledge] (from the notice) and a [leave] or [deleteHousehold]
///   that succeeds go to [HouseholdExitPhase.cleaning]. Both drop the
///   changes of the household that ended
///   (`PendingChangesRepository.discard`), its refused ones
///   too, so none of its content stays on the device (AD-15): S21 said
///   how many would go, the notice says "Bỏ N thay đổi" while some wait.
///   Then, once
///   nothing waits in any other household (waiting without a time limit,
///   so unsynced changes are never dropped, and asking the outbox to
///   settle whenever the device is online), it calls
///   `appRestarterProvider` with `LocalDataRepository.clear` (read before
///   the container is disposed), which drops every provider, clears the
///   Firestore cache and builds the app again: it opens in another
///   household, or S3.
/// - A deletion the server left unfinished (its job still `running`, so
///   the user's member document still carries the tombstone) is resumed:
///   whenever the memberships hold a tombstone of a household the user owns,
///   the first emission after a restart included, `deleteHousehold` is
///   sent again for it, once per controller, without waiting for or showing
///   the answer ([_resumeDeletions]).
/// - While the user's account is being deleted
///   (`AccountDeletionController` not idle) or carries the `deleteAccount`
///   tombstone ([accountDeletedProvider], Story 5.4), the memberships that
///   deletion ends show no notice and no deletion is resumed (nor while the
///   tombstone is not known yet): the device is cleared and goes to S1. A
///   notice already showing then goes away.

@ProviderFor(HouseholdExitController)
final householdExitControllerProvider = HouseholdExitControllerProvider._();

/// Notices, anywhere in the app, that a membership of the user ended, and
/// clears the device afterwards (FR-6, AD-15).
///
/// - It listens to `householdMembershipsProvider` ([endedHouseholdIdsOf],
///   [deletedHouseholdIdsOf]): a membership that goes from `active` to
///   `left` or `removed` while the app is open ([HouseholdExitReason.ended]),
///   or whose household gets `household_deleted_at` or disappears
///   ([HouseholdExitReason.deleted], Story 5.3). It remembers the name of
///   every household `currentHouseholdProvider` shows, by ID.
/// - A household this device is leaving or deleting ([leave],
///   [deleteHousehold]) is skipped. Any other, while
///   [HouseholdExitPhase.idle], shows the notice
///   ([HouseholdExitPhase.notice]) with the remembered name and its reason.
///   While the notice or the cleaning runs nothing changes: one cleaning
///   clears the whole cache. One that ends while [leave] or
///   [deleteHousehold] runs shows its notice if that call fails.
/// - [acknowledge] (from the notice) and a [leave] or [deleteHousehold]
///   that succeeds go to [HouseholdExitPhase.cleaning]. Both drop the
///   changes of the household that ended
///   (`PendingChangesRepository.discard`), its refused ones
///   too, so none of its content stays on the device (AD-15): S21 said
///   how many would go, the notice says "Bỏ N thay đổi" while some wait.
///   Then, once
///   nothing waits in any other household (waiting without a time limit,
///   so unsynced changes are never dropped, and asking the outbox to
///   settle whenever the device is online), it calls
///   `appRestarterProvider` with `LocalDataRepository.clear` (read before
///   the container is disposed), which drops every provider, clears the
///   Firestore cache and builds the app again: it opens in another
///   household, or S3.
/// - A deletion the server left unfinished (its job still `running`, so
///   the user's member document still carries the tombstone) is resumed:
///   whenever the memberships hold a tombstone of a household the user owns,
///   the first emission after a restart included, `deleteHousehold` is
///   sent again for it, once per controller, without waiting for or showing
///   the answer ([_resumeDeletions]).
/// - While the user's account is being deleted
///   (`AccountDeletionController` not idle) or carries the `deleteAccount`
///   tombstone ([accountDeletedProvider], Story 5.4), the memberships that
///   deletion ends show no notice and no deletion is resumed (nor while the
///   tombstone is not known yet): the device is cleared and goes to S1. A
///   notice already showing then goes away.
final class HouseholdExitControllerProvider
    extends $NotifierProvider<HouseholdExitController, HouseholdExitState> {
  /// Notices, anywhere in the app, that a membership of the user ended, and
  /// clears the device afterwards (FR-6, AD-15).
  ///
  /// - It listens to `householdMembershipsProvider` ([endedHouseholdIdsOf],
  ///   [deletedHouseholdIdsOf]): a membership that goes from `active` to
  ///   `left` or `removed` while the app is open ([HouseholdExitReason.ended]),
  ///   or whose household gets `household_deleted_at` or disappears
  ///   ([HouseholdExitReason.deleted], Story 5.3). It remembers the name of
  ///   every household `currentHouseholdProvider` shows, by ID.
  /// - A household this device is leaving or deleting ([leave],
  ///   [deleteHousehold]) is skipped. Any other, while
  ///   [HouseholdExitPhase.idle], shows the notice
  ///   ([HouseholdExitPhase.notice]) with the remembered name and its reason.
  ///   While the notice or the cleaning runs nothing changes: one cleaning
  ///   clears the whole cache. One that ends while [leave] or
  ///   [deleteHousehold] runs shows its notice if that call fails.
  /// - [acknowledge] (from the notice) and a [leave] or [deleteHousehold]
  ///   that succeeds go to [HouseholdExitPhase.cleaning]. Both drop the
  ///   changes of the household that ended
  ///   (`PendingChangesRepository.discard`), its refused ones
  ///   too, so none of its content stays on the device (AD-15): S21 said
  ///   how many would go, the notice says "Bỏ N thay đổi" while some wait.
  ///   Then, once
  ///   nothing waits in any other household (waiting without a time limit,
  ///   so unsynced changes are never dropped, and asking the outbox to
  ///   settle whenever the device is online), it calls
  ///   `appRestarterProvider` with `LocalDataRepository.clear` (read before
  ///   the container is disposed), which drops every provider, clears the
  ///   Firestore cache and builds the app again: it opens in another
  ///   household, or S3.
  /// - A deletion the server left unfinished (its job still `running`, so
  ///   the user's member document still carries the tombstone) is resumed:
  ///   whenever the memberships hold a tombstone of a household the user owns,
  ///   the first emission after a restart included, `deleteHousehold` is
  ///   sent again for it, once per controller, without waiting for or showing
  ///   the answer ([_resumeDeletions]).
  /// - While the user's account is being deleted
  ///   (`AccountDeletionController` not idle) or carries the `deleteAccount`
  ///   tombstone ([accountDeletedProvider], Story 5.4), the memberships that
  ///   deletion ends show no notice and no deletion is resumed (nor while the
  ///   tombstone is not known yet): the device is cleared and goes to S1. A
  ///   notice already showing then goes away.
  HouseholdExitControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdExitControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdExitControllerHash();

  @$internal
  @override
  HouseholdExitController create() => HouseholdExitController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HouseholdExitState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HouseholdExitState>(value),
    );
  }
}

String _$householdExitControllerHash() =>
    r'dddecfa10329263d5f0270014215345613218436';

/// Notices, anywhere in the app, that a membership of the user ended, and
/// clears the device afterwards (FR-6, AD-15).
///
/// - It listens to `householdMembershipsProvider` ([endedHouseholdIdsOf],
///   [deletedHouseholdIdsOf]): a membership that goes from `active` to
///   `left` or `removed` while the app is open ([HouseholdExitReason.ended]),
///   or whose household gets `household_deleted_at` or disappears
///   ([HouseholdExitReason.deleted], Story 5.3). It remembers the name of
///   every household `currentHouseholdProvider` shows, by ID.
/// - A household this device is leaving or deleting ([leave],
///   [deleteHousehold]) is skipped. Any other, while
///   [HouseholdExitPhase.idle], shows the notice
///   ([HouseholdExitPhase.notice]) with the remembered name and its reason.
///   While the notice or the cleaning runs nothing changes: one cleaning
///   clears the whole cache. One that ends while [leave] or
///   [deleteHousehold] runs shows its notice if that call fails.
/// - [acknowledge] (from the notice) and a [leave] or [deleteHousehold]
///   that succeeds go to [HouseholdExitPhase.cleaning]. Both drop the
///   changes of the household that ended
///   (`PendingChangesRepository.discard`), its refused ones
///   too, so none of its content stays on the device (AD-15): S21 said
///   how many would go, the notice says "Bỏ N thay đổi" while some wait.
///   Then, once
///   nothing waits in any other household (waiting without a time limit,
///   so unsynced changes are never dropped, and asking the outbox to
///   settle whenever the device is online), it calls
///   `appRestarterProvider` with `LocalDataRepository.clear` (read before
///   the container is disposed), which drops every provider, clears the
///   Firestore cache and builds the app again: it opens in another
///   household, or S3.
/// - A deletion the server left unfinished (its job still `running`, so
///   the user's member document still carries the tombstone) is resumed:
///   whenever the memberships hold a tombstone of a household the user owns,
///   the first emission after a restart included, `deleteHousehold` is
///   sent again for it, once per controller, without waiting for or showing
///   the answer ([_resumeDeletions]).
/// - While the user's account is being deleted
///   (`AccountDeletionController` not idle) or carries the `deleteAccount`
///   tombstone ([accountDeletedProvider], Story 5.4), the memberships that
///   deletion ends show no notice and no deletion is resumed (nor while the
///   tombstone is not known yet): the device is cleared and goes to S1. A
///   notice already showing then goes away.

abstract class _$HouseholdExitController extends $Notifier<HouseholdExitState> {
  HouseholdExitState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HouseholdExitState, HouseholdExitState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HouseholdExitState, HouseholdExitState>,
              HouseholdExitState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
