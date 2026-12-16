import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderSubscription;
import 'package:our_money/app/providers.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sign_out_controller.g.dart';

/// How long sign-out waits for the sign-in state to say nobody is signed in
/// before clearing the device anyway.
const Duration signedOutStateTimeout = Duration(seconds: 5);

/// Where sign-out stands.
enum SignOutPhase {
  /// Nothing running.
  idle,

  /// Waiting for the changes on this device to reach the server before
  /// signing out ("Đồng bộ rồi đăng xuất"). Can be cancelled.
  waitingForSync,

  /// Signing out and clearing the device. Cannot be cancelled; the router
  /// stays where it is until [SignOutController.finish].
  signingOut,

  /// Signing out failed: the user is still signed in and nothing was
  /// cleared. Can be tried again.
  failed,
}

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
@Riverpod(keepAlive: true)
class SignOutController extends _$SignOutController {
  ProviderSubscription<AsyncValue<int>>? _waiting;
  ProviderSubscription<AsyncValue<bool>>? _online;
  Completer<bool>? _waitResult;

  @override
  SignOutPhase build() {
    ref.onDispose(() => _stopWaiting(result: false));
    return SignOutPhase.idle;
  }

  bool get _busy =>
      state == SignOutPhase.waitingForSync || state == SignOutPhase.signingOut;

  /// Signs out, after waiting for the pending changes to sync when there are
  /// any. Returns `true` once the device is signed out and cleared (step 4
  /// done); `false` when it failed, was cancelled, or was ignored because a
  /// sign-out is already running.
  Future<bool> signOut() {
    if (_busy) return Future.value(false);
    if (ref.read(pendingChangeCountProvider).value == 0) return _run();
    state = SignOutPhase.waitingForSync;
    final result = Completer<bool>();
    _waitResult = result;
    _waiting = ref.listen(pendingChangeCountProvider, (_, next) {
      if (next.value != 0 || !identical(_waitResult, result)) return;
      _stopWaiting();
      unawaited(_run().then(result.complete));
    });
    // Changes of an earlier session reach 0 only once the outbox settles.
    _online = ref.listen(isOnlineProvider, (previous, next) {
      if (next.value != true || previous?.value == true) return;
      if (!identical(_waitResult, result)) return;
      unawaited(ref.read(pendingChangesRepositoryProvider).settle());
    }, fireImmediately: true);
    return result.future;
  }

  /// Signs out and clears the device at once, without waiting for the
  /// pending changes: steps 1 to 4 of [signOut], where step 3 drops the
  /// outbox. Only for an account that `deleteAccount` deleted (Story 5.4),
  /// whose changes the server refuses anyway. A wait for the sync that
  /// runs stops first. Returns `true` once the device is signed out and
  /// cleared; `false` when signing out failed, or a sign-out is already
  /// signing out. The phase stays [SignOutPhase.signingOut] until
  /// [finish], like [signOut].
  Future<bool> signOutWithoutSync() {
    if (state == SignOutPhase.signingOut) return Future.value(false);
    _stopWaiting(result: false);
    return _run();
  }

  /// Stops waiting for the sync, or forgets a failure: back to
  /// [SignOutPhase.idle] without signing out. Does nothing while signing
  /// out, which cannot be stopped.
  void cancel() {
    if (state == SignOutPhase.signingOut) return;
    _stopWaiting(result: false);
    state = SignOutPhase.idle;
  }

  /// Called once S36 has closed after a sign-out: back to
  /// [SignOutPhase.idle], which lets the router go to S1.
  void finish() {
    if (state == SignOutPhase.signingOut) state = SignOutPhase.idle;
  }

  Future<bool> _run() async {
    state = SignOutPhase.signingOut;
    try {
      await ref.read(pushServiceProvider).removeDeviceToken();
    } on Object {
      // Never throws by contract; a token left behind must not block
      // sign-out.
    }
    final result = await ref.read(authServiceProvider).signOut();
    if (!ref.mounted) return false;
    if (result.isErr) {
      state = SignOutPhase.failed;
      return false;
    }
    try {
      await ref.read(reminderSchedulerProvider).cancel();
    } on Object {
      // Never throws by contract; a reminder left scheduled must not block
      // sign-out (the reconciler cancels it once nobody is signed in).
    }
    try {
      await ref.read(quickRecordSurfaceProvider).clear();
    } on Object {
      // Never throws by contract; a widget store left behind must not block
      // sign-out (the widget sync empties it once nobody is signed in).
    }
    try {
      await ref.read(quickNotificationProvider).cancel();
    } on Object {
      // Never throws by contract; a notification left behind must not block
      // sign-out (the reconciler removes it once nobody is signed in).
    }
    if (!ref.mounted) return false;
    await _settleSignedOut();
    if (!ref.mounted) return false;
    try {
      await ref.read(pendingChangesRepositoryProvider).clear();
    } on Object {
      // Never throws by contract.
    }
    if (!ref.mounted) return false;
    try {
      await ref.read(adsStateStoreProvider).clear();
    } on Object {
      // Never throws by contract; counters left behind hold no ledger data
      // and must not block sign-out.
    }
    if (!ref.mounted) return false;
    try {
      await ref.read(recordDraftRepositoryProvider).clearAll();
    } on Object {
      // Never throws by contract; a draft left behind must not block
      // sign-out.
    }
    if (!ref.mounted) return false;
    try {
      await ref.read(localDataRepositoryProvider).clear();
    } on Object {
      // Never throws by contract (the adapter reports its failures); the
      // user is signed out already, so go on to S1 whatever happens.
    }
    if (!ref.mounted) return false;
    ref.read(pageReloaderProvider)();
    return true;
  }

  /// Waits (at most [signedOutStateTimeout]) until the app sees nobody
  /// signed in, then rebuilds the providers that read the user's Firestore
  /// data, so their listeners are closed before the cache is terminated.
  Future<void> _settleSignedOut() async {
    final signedOut = Completer<void>();
    final subscription = ref.listen(authStateProvider, (_, next) {
      if (next.hasValue && next.value == null && !signedOut.isCompleted) {
        signedOut.complete();
      }
    }, fireImmediately: true);
    try {
      await signedOut.future.timeout(signedOutStateTimeout, onTimeout: () {});
    } finally {
      subscription.close();
    }
    if (!ref.mounted) return;
    // Reading a provider waiting to rebuild rebuilds it now.
    ref
      ..read(consentStateProvider)
      ..read(userSettingsProvider)
      ..read(ledgerStoreProvider);
  }

  /// Stops listening to the count; completes the waiting [signOut] with
  /// [result] when given.
  void _stopWaiting({bool? result}) {
    _waiting?.close();
    _waiting = null;
    _online?.close();
    _online = null;
    final waitResult = _waitResult;
    _waitResult = null;
    if (result != null && waitResult != null && !waitResult.isCompleted) {
      waitResult.complete(result);
    }
  }
}
