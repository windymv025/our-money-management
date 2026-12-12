// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sign_out_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Signs the user out of this device and removes the data kept on it (FR-1,
/// AD-15), from S36.
///
/// Never drops unsynced changes: while the pending-change count is above 0
/// (or not known yet), [signOut] waits, without a time limit, until it is 0;
/// while it waits, it asks the outbox to settle
/// (`PendingChangesRepository.settle`) whenever the device is online, at
/// once and each time it is online again. Then, in order:
///
/// 1. removes this device's push token, while still signed in;
/// 2. signs out through the `AuthService`; on failure it stops in
///    [SignOutPhase.failed] with nothing cleared; then waits for the app to
///    see nobody signed in (the daily reminder, Story 12.2, is cancelled and
///    the quick-record widget store, Story 12.4, emptied once sign-out
///    succeeded), so no listener reads the user's Firestore data any more;
/// 3. removes the data kept on the device: the outbox (nothing waits in it
///    any more), the record drafts, then the Firestore cache;
/// 4. reloads the page on web.
///
/// The phase then stays [SignOutPhase.signingOut] until S36 has closed and
/// calls [finish], so the router does not move to S1 (where someone could
/// sign in again) while the cache is being cleared.
///
/// One sign-out runs at a time: a call while one runs is ignored.

@ProviderFor(SignOutController)
final signOutControllerProvider = SignOutControllerProvider._();

/// Signs the user out of this device and removes the data kept on it (FR-1,
/// AD-15), from S36.
///
/// Never drops unsynced changes: while the pending-change count is above 0
/// (or not known yet), [signOut] waits, without a time limit, until it is 0;
/// while it waits, it asks the outbox to settle
/// (`PendingChangesRepository.settle`) whenever the device is online, at
/// once and each time it is online again. Then, in order:
///
/// 1. removes this device's push token, while still signed in;
/// 2. signs out through the `AuthService`; on failure it stops in
///    [SignOutPhase.failed] with nothing cleared; then waits for the app to
///    see nobody signed in (the daily reminder, Story 12.2, is cancelled and
///    the quick-record widget store, Story 12.4, emptied once sign-out
///    succeeded), so no listener reads the user's Firestore data any more;
/// 3. removes the data kept on the device: the outbox (nothing waits in it
///    any more), the record drafts, then the Firestore cache;
/// 4. reloads the page on web.
///
/// The phase then stays [SignOutPhase.signingOut] until S36 has closed and
/// calls [finish], so the router does not move to S1 (where someone could
/// sign in again) while the cache is being cleared.
///
/// One sign-out runs at a time: a call while one runs is ignored.
final class SignOutControllerProvider
    extends $NotifierProvider<SignOutController, SignOutPhase> {
  /// Signs the user out of this device and removes the data kept on it (FR-1,
  /// AD-15), from S36.
  ///
  /// Never drops unsynced changes: while the pending-change count is above 0
  /// (or not known yet), [signOut] waits, without a time limit, until it is 0;
  /// while it waits, it asks the outbox to settle
  /// (`PendingChangesRepository.settle`) whenever the device is online, at
  /// once and each time it is online again. Then, in order:
  ///
  /// 1. removes this device's push token, while still signed in;
  /// 2. signs out through the `AuthService`; on failure it stops in
  ///    [SignOutPhase.failed] with nothing cleared; then waits for the app to
  ///    see nobody signed in (the daily reminder, Story 12.2, is cancelled and
  ///    the quick-record widget store, Story 12.4, emptied once sign-out
  ///    succeeded), so no listener reads the user's Firestore data any more;
  /// 3. removes the data kept on the device: the outbox (nothing waits in it
  ///    any more), the record drafts, then the Firestore cache;
  /// 4. reloads the page on web.
  ///
  /// The phase then stays [SignOutPhase.signingOut] until S36 has closed and
  /// calls [finish], so the router does not move to S1 (where someone could
  /// sign in again) while the cache is being cleared.
  ///
  /// One sign-out runs at a time: a call while one runs is ignored.
  SignOutControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signOutControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signOutControllerHash();

  @$internal
  @override
  SignOutController create() => SignOutController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SignOutPhase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SignOutPhase>(value),
    );
  }
}

String _$signOutControllerHash() => r'b679dddfbd2bdd4169bc53e03c24cd57406c921f';

/// Signs the user out of this device and removes the data kept on it (FR-1,
/// AD-15), from S36.
///
/// Never drops unsynced changes: while the pending-change count is above 0
/// (or not known yet), [signOut] waits, without a time limit, until it is 0;
/// while it waits, it asks the outbox to settle
/// (`PendingChangesRepository.settle`) whenever the device is online, at
/// once and each time it is online again. Then, in order:
///
/// 1. removes this device's push token, while still signed in;
/// 2. signs out through the `AuthService`; on failure it stops in
///    [SignOutPhase.failed] with nothing cleared; then waits for the app to
///    see nobody signed in (the daily reminder, Story 12.2, is cancelled and
///    the quick-record widget store, Story 12.4, emptied once sign-out
///    succeeded), so no listener reads the user's Firestore data any more;
/// 3. removes the data kept on the device: the outbox (nothing waits in it
///    any more), the record drafts, then the Firestore cache;
/// 4. reloads the page on web.
///
/// The phase then stays [SignOutPhase.signingOut] until S36 has closed and
/// calls [finish], so the router does not move to S1 (where someone could
/// sign in again) while the cache is being cleared.
///
/// One sign-out runs at a time: a call while one runs is ignored.

abstract class _$SignOutController extends $Notifier<SignOutPhase> {
  SignOutPhase build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SignOutPhase, SignOutPhase>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SignOutPhase, SignOutPhase>,
              SignOutPhase,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
