import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderSubscription;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/member_exit.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart';
import 'package:our_money/presentation/household/members_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'household_exit_controller.g.dart';

/// Where the end of a membership stands on this device.
enum HouseholdExitPhase {
  /// Nothing to do: the app shows as usual.
  idle,

  /// The user asked to leave a household, or to delete it: `leaveHousehold`
  /// or `deleteHousehold` is on its way ([HouseholdExitState.reason] tells
  /// which).
  leaving,

  /// A membership ended elsewhere (removed by the owner, left on another
  /// device, or the household deleted): "Bạn không còn trong Hộ …" or "Hộ
  /// … đã bị xoá" waits for "Đã hiểu", or, while changes of that household
  /// wait to sync, for "Bỏ N thay đổi".
  notice,

  /// Waiting for the pending changes of the other households to reach the
  /// server, then clearing the Firestore cache and restarting the app.
  cleaning,
}

/// Why a membership ends.
enum HouseholdExitReason {
  /// The member left or was removed (Story 2.7).
  ended,

  /// The owner deleted the household (Story 5.3).
  deleted,
}

/// The [phase] of the end of a membership, the ID of that household
/// ([householdId], `null` while idle), its name ([householdName], `null`
/// when it was never seen on this device) and why it ends ([reason]).
@immutable
final class HouseholdExitState {
  /// Creates a state; by default [HouseholdExitPhase.idle].
  const new({
    this.phase = HouseholdExitPhase.idle,
    this.householdName,
    this.householdId,
    this.reason = HouseholdExitReason.ended,
  });

  /// Where it stands.
  final HouseholdExitPhase phase;

  /// Why the membership ends: the notice says "Hộ … đã bị xoá" for
  /// [HouseholdExitReason.deleted].
  final HouseholdExitReason reason;

  /// The name of the household whose membership ended, user data (never
  /// logged or reported, AD-15).
  final String? householdName;

  /// The ID of the household whose membership ended.
  final String? householdId;

  @override
  bool operator ==(Object other) =>
      other is HouseholdExitState &&
      other.phase == phase &&
      other.householdName == householdName &&
      other.householdId == householdId &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(phase, householdName, householdId, reason);

  // The name is user data: kept out of logs.
  @override
  String toString() => 'HouseholdExitState(${phase.name}, ${reason.name})';
}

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
@Riverpod(keepAlive: true)
class HouseholdExitController extends _$HouseholdExitController {
  final Map<String, String> _names = {};
  String? _leavingId;
  ({String id, HouseholdExitReason reason})? _endedWhileLeaving;
  bool _leavingEnded = false;
  final Set<String> _resumed = {};
  ProviderSubscription<AsyncValue<PendingChanges>>? _waiting;
  ProviderSubscription<AsyncValue<bool>>? _online;

  @override
  HouseholdExitState build() {
    ref
      ..onDispose(_stopWaiting)
      ..listen(currentHouseholdProvider, (_, next) {
        final household = next.value;
        if (household != null) _names[household.id] = household.name;
      }, fireImmediately: true)
      ..listen(
        householdMembershipsProvider,
        (previous, next) => _onMemberships(previous?.value, next.value),
      )
      ..listen(
        householdMembershipsProvider,
        (_, next) => _resumeDeletions(next.value),
        fireImmediately: true,
      )
      // Known before a notice: it says how many changes would be dropped.
      ..listen(pendingChangesProvider, (_, _) {})
      ..listen(accountDeletedProvider, (_, next) {
        _dropNoticeForAccount();
        // Held back while the tombstone was not known yet.
        if (!next.isLoading) {
          _resumeDeletions(ref.read(householdMembershipsProvider).value);
        }
      })
      ..listen(
        accountDeletionControllerProvider,
        (_, _) => _dropNoticeForAccount(),
      );
    return const HouseholdExitState();
  }

  /// Whether the user's account is being deleted, or already is: the
  /// memberships it ends need no notice (Story 5.4).
  bool get _accountDeletion =>
      ref.read(accountDeletionControllerProvider) !=
          AccountDeletionPhase.idle ||
      (ref.read(accountDeletedProvider).value ?? false);

  /// Drops a notice shown about a membership that the account deletion
  /// ended: the device is cleared and goes to S1 anyway.
  void _dropNoticeForAccount() {
    if (state.phase == HouseholdExitPhase.notice && _accountDeletion) {
      state = const HouseholdExitState();
    }
  }

  void _onMemberships(
    List<HouseholdMembership>? previous,
    List<HouseholdMembership>? next,
  ) {
    if (_accountDeletion) return;
    final deleted = deletedHouseholdIdsOf(previous, next);
    final allEnded = {...endedHouseholdIdsOf(previous, next), ...deleted};
    if (_leavingId != null && allEnded.contains(_leavingId)) {
      _leavingEnded = true;
    }
    final ended = allEnded.where((id) => id != _leavingId);
    if (ended.isEmpty) return;
    final id = ended.first;
    final reason = deleted.contains(id)
        ? HouseholdExitReason.deleted
        : HouseholdExitReason.ended;
    switch (state.phase) {
      case HouseholdExitPhase.idle:
        state = HouseholdExitState(
          phase: HouseholdExitPhase.notice,
          householdName: _names[id],
          householdId: id,
          reason: reason,
        );
      case HouseholdExitPhase.leaving:
        _endedWhileLeaving ??= (id: id, reason: reason);
      case HouseholdExitPhase.notice || HouseholdExitPhase.cleaning:
        break;
    }
  }

  /// Sends `deleteHousehold` again, once per controller and fire and
  /// forget, for every household of [memberships] that carries the
  /// tombstone and that the user owns, except the one [_exit] is running
  /// for: its job may have stopped before the hard delete was done.
  void _resumeDeletions(List<HouseholdMembership>? memberships) {
    // `deleteAccount` deletes them itself, and refuses every other Command.
    if (_accountDeletion || ref.read(accountDeletedProvider).isLoading) return;
    for (final membership in memberships ?? const <HouseholdMembership>[]) {
      final id = membership.householdId;
      if (!membership.householdDeleted ||
          membership.role != HouseholdRole.owner ||
          id == _leavingId ||
          !_resumed.add(id)) {
        continue;
      }
      final delete = ref.read(deleteHouseholdProvider);
      unawaited(delete(id).then<void>((_) {}, onError: (Object _) {}));
    }
  }

  /// Takes the user out of household [householdId] ([LeaveHousehold]):
  /// `null` while busy (nothing is sent). On success the device is cleaned
  /// ([HouseholdExitPhase.cleaning]) without the notice; on failure it is
  /// back to [HouseholdExitPhase.idle] and the failure is returned for S21,
  /// unless the membership of [householdId] ended meanwhile (the server
  /// committed but the answer was lost, or the owner removed the user): then
  /// the device is cleaned all the same and the answer is `Ok`.
  Future<Result<void, Failure>?> leave(String householdId) => _exit(
    householdId,
    reason: HouseholdExitReason.ended,
    send: () => ref.read(leaveHouseholdProvider)(householdId),
  );

  /// Deletes household [householdId] ([DeleteHousehold], Story 5.3), like
  /// [leave]: `null` while busy; on success the device is cleaned without
  /// the notice; on failure back to [HouseholdExitPhase.idle] with the
  /// failure for S21. When the call fails but the membership of
  /// [householdId] already carries the tombstone (the server committed and
  /// the hard delete stopped, or the answer was lost), the Command is called
  /// up to [deleteRetries] more times to finish the job, then the device is
  /// cleaned whatever they answer, and the answer is `Ok`.
  Future<Result<void, Failure>?> deleteHousehold(String householdId) => _exit(
    householdId,
    reason: HouseholdExitReason.deleted,
    send: () => ref.read(deleteHouseholdProvider)(householdId),
    retries: deleteRetries,
  );

  /// How many more times [deleteHousehold] calls the Command once the
  /// household carries its tombstone.
  static const int deleteRetries = 2;

  Future<Result<void, Failure>?> _exit(
    String householdId, {
    required HouseholdExitReason reason,
    required Future<Result<void, Failure>> Function() send,
    int retries = 0,
  }) async {
    if (state.phase != HouseholdExitPhase.idle) return null;
    _leavingId = householdId;
    _endedWhileLeaving = null;
    _leavingEnded = false;
    state = HouseholdExitState(
      phase: HouseholdExitPhase.leaving,
      householdName: _names[householdId],
      householdId: householdId,
      reason: reason,
    );
    var result = await send();
    if (!ref.mounted) return result;
    if (result is Err && _endedNow(householdId, reason)) {
      for (var attempt = 0; attempt < retries && result is Err; attempt++) {
        result = await send();
        if (!ref.mounted) return result;
      }
      _clean(discard: true);
      return const Ok(null);
    }
    switch (result) {
      case Ok():
        _clean(discard: true);
      case Err():
        _leavingId = null;
        final ended = _endedWhileLeaving;
        _endedWhileLeaving = null;
        state = ended == null
            ? const HouseholdExitState()
            : HouseholdExitState(
                phase: HouseholdExitPhase.notice,
                householdName: _names[ended.id],
                householdId: ended.id,
                reason: ended.reason,
              );
    }
    return result;
  }

  /// Whether the membership of [householdId] ended while [_exit] ran: seen
  /// by the listener, or, for a deletion, its tombstone is already in the
  /// memberships the app holds.
  bool _endedNow(String householdId, HouseholdExitReason reason) {
    if (_leavingEnded) return true;
    if (reason != HouseholdExitReason.deleted) return false;
    final memberships = ref.read(householdMembershipsProvider).value;
    return memberships?.any(
          (membership) =>
              membership.householdId == householdId &&
              membership.householdDeleted,
        ) ??
        false;
  }

  /// "Đã hiểu" or "Bỏ N thay đổi" on the notice: drops the changes of that
  /// household kept on the device (waiting or refused), then cleans the
  /// device. Does nothing otherwise.
  void acknowledge() {
    if (state.phase != HouseholdExitPhase.notice) return;
    _clean(discard: state.householdId != null);
  }

  /// Goes to [HouseholdExitPhase.cleaning]; drops the changes of the
  /// household that ended first when [discard].
  void _clean({bool discard = false}) {
    final householdId = state.householdId;
    state = HouseholdExitState(
      phase: HouseholdExitPhase.cleaning,
      householdName: state.householdName,
      householdId: householdId,
      reason: state.reason,
    );
    unawaited(_cleanAfter(discard ? householdId : null));
  }

  Future<void> _cleanAfter(String? discardId) async {
    if (discardId != null) {
      try {
        await ref.read(pendingChangesRepositoryProvider).discard(discardId);
      } on Object {
        // Never throws by contract.
      }
      if (!ref.mounted) return;
    }
    final householdId = state.householdId;
    int? othersOf(PendingChanges? changes) => changes == null
        ? null
        : changes.total - (householdId == null ? 0 : changes.of(householdId));
    if (othersOf(ref.read(pendingChangesProvider).value) == 0) {
      unawaited(_restart());
      return;
    }
    _waiting = ref.listen(pendingChangesProvider, (_, next) {
      if (othersOf(next.value) != 0 || _waiting == null) return;
      _stopWaiting();
      unawaited(_restart());
    });
    // Changes of an earlier session reach the server only once the outbox
    // settles.
    _online = ref.listen(isOnlineProvider, (previous, next) {
      if (next.value != true || previous?.value == true) return;
      if (_waiting == null) return;
      unawaited(ref.read(pendingChangesRepositoryProvider).settle());
    }, fireImmediately: true);
  }

  Future<void> _restart() async {
    // Read now: the restart disposes this container.
    final clear = ref.read(localDataRepositoryProvider).clear;
    await ref.read(appRestarterProvider)(clear);
    // Only without an `AppRestartScope` is this container still here.
    if (ref.mounted) {
      _leavingId = null;
      state = const HouseholdExitState();
    }
  }

  void _stopWaiting() {
    _waiting?.close();
    _waiting = null;
    _online?.close();
    _online = null;
  }
}
