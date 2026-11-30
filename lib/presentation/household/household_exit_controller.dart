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
import 'package:our_money/presentation/household/members_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'household_exit_controller.g.dart';

/// Where the end of a membership stands on this device.
enum HouseholdExitPhase {
  /// Nothing to do: the app shows as usual.
  idle,

  /// The user asked to leave a household; `leaveHousehold` is on its way.
  leaving,

  /// A membership ended elsewhere (removed by the owner, or left on another
  /// device): "Bạn không còn trong Hộ …" waits for "Đã hiểu", or, while
  /// changes of that household wait to sync, for "Bỏ N thay đổi".
  notice,

  /// Waiting for the pending changes of the other households to reach the
  /// server, then clearing the Firestore cache and restarting the app.
  cleaning,
}

/// The [phase] of the end of a membership, the ID of that household
/// ([householdId], `null` while idle) and its name ([householdName], `null`
/// when it was never seen on this device).
@immutable
final class HouseholdExitState {
  /// Creates a state; by default [HouseholdExitPhase.idle].
  const new({
    this.phase = HouseholdExitPhase.idle,
    this.householdName,
    this.householdId,
  });

  /// Where it stands.
  final HouseholdExitPhase phase;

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
      other.householdId == householdId;

  @override
  int get hashCode => Object.hash(phase, householdName, householdId);

  @override
  String toString() => 'HouseholdExitState(${phase.name})';
}

/// Notices, anywhere in the app, that a membership of the user ended, and
/// clears the device afterwards (FR-6, AD-15).
///
/// - It listens to `householdMembershipsProvider` ([endedHouseholdIdsOf]):
///   a membership that goes from `active` to `left` or `removed` while the
///   app is open. It remembers the name of every household
///   `currentHouseholdProvider` shows, by ID.
/// - A household this device is leaving ([leave]) is skipped. Any other,
///   while [HouseholdExitPhase.idle], shows the notice
///   ([HouseholdExitPhase.notice]) with the remembered name. While the
///   notice or the cleaning runs nothing changes: one cleaning clears the
///   whole cache. One that ends while [leave] runs shows its notice if the
///   leaving fails.
/// - [acknowledge] (from the notice) and a [leave] that succeeds go to
///   [HouseholdExitPhase.cleaning]. Both drop the changes of the household
///   that ended (`PendingChangesRepository.discard`), its refused ones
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
@Riverpod(keepAlive: true)
class HouseholdExitController extends _$HouseholdExitController {
  final Map<String, String> _names = {};
  String? _leavingId;
  String? _endedWhileLeaving;
  bool _leavingEnded = false;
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
      // Known before a notice: it says how many changes would be dropped.
      ..listen(pendingChangesProvider, (_, _) {});
    return const HouseholdExitState();
  }

  void _onMemberships(
    List<HouseholdMembership>? previous,
    List<HouseholdMembership>? next,
  ) {
    final allEnded = endedHouseholdIdsOf(previous, next);
    if (_leavingId != null && allEnded.contains(_leavingId)) {
      _leavingEnded = true;
    }
    final ended = allEnded.where((id) => id != _leavingId);
    if (ended.isEmpty) return;
    switch (state.phase) {
      case HouseholdExitPhase.idle:
        state = HouseholdExitState(
          phase: HouseholdExitPhase.notice,
          householdName: _names[ended.first],
          householdId: ended.first,
        );
      case HouseholdExitPhase.leaving:
        _endedWhileLeaving ??= ended.first;
      case HouseholdExitPhase.notice || HouseholdExitPhase.cleaning:
        break;
    }
  }

  /// Takes the user out of household [householdId] ([LeaveHousehold]):
  /// `null` while busy (nothing is sent). On success the device is cleaned
  /// ([HouseholdExitPhase.cleaning]) without the notice; on failure it is
  /// back to [HouseholdExitPhase.idle] and the failure is returned for S21,
  /// unless the membership of [householdId] ended meanwhile (the server
  /// committed but the answer was lost, or the owner removed the user): then
  /// the device is cleaned all the same and the answer is `Ok`.
  Future<Result<void, Failure>?> leave(String householdId) async {
    if (state.phase != HouseholdExitPhase.idle) return null;
    _leavingId = householdId;
    _endedWhileLeaving = null;
    _leavingEnded = false;
    state = HouseholdExitState(
      phase: HouseholdExitPhase.leaving,
      householdName: _names[householdId],
      householdId: householdId,
    );
    final result = await ref.read(leaveHouseholdProvider)(householdId);
    if (!ref.mounted) return result;
    switch (result) {
      case Ok():
        _clean(discard: true);
      case Err() when _leavingEnded:
        _clean(discard: true);
        return const Ok(null);
      case Err():
        _leavingId = null;
        final ended = _endedWhileLeaving;
        _endedWhileLeaving = null;
        state = ended == null
            ? const HouseholdExitState()
            : HouseholdExitState(
                phase: HouseholdExitPhase.notice,
                householdName: _names[ended],
                householdId: ended,
              );
    }
    return result;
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
