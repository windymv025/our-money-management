import 'dart:async';

import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'proposals_providers.g.dart';

/// How long a dismissed card can be brought back before the proposal is
/// marked `dismissed` (the rules do not allow `dismissed` back to
/// `pending`).
const Duration proposalUndoWindow = Duration(seconds: 5);

/// The signed-in member's `pending` proposals in the open household, newest
/// first, expired ones included (see [visibleProposals]); empty without a
/// household.
@riverpod
Stream<List<AiProposal>> pendingProposals(Ref ref) {
  final scope = ref.watch(ledgerScopeProvider);
  if (scope == null) return Stream.value(const []);
  return ref
      .watch(proposalRepositoryProvider)
      .watchPending(scope.householdId, scope.membershipId);
}

/// The IDs of the proposals dismissed in the last seconds, whose write waits
/// for [proposalUndoWindow]: the cards are hidden, and Hoàn tác brings one
/// back. Leaving the app inside the window leaves the proposal `pending`.
@Riverpod(keepAlive: true)
class DismissedProposals extends _$DismissedProposals {
  final Map<String, Timer> _timers = {};

  @override
  Set<String> build() {
    ref.onDispose(() {
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    });
    return const {};
  }

  /// Hides proposal [id] and marks it `dismissed` after [proposalUndoWindow].
  void dismiss(String id) {
    final scope = ref.read(ledgerScopeProvider);
    if (scope == null) return;
    final repository = ref.read(proposalRepositoryProvider);
    _timers[id]?.cancel();
    state = {...state, id};
    _timers[id] = Timer(proposalUndoWindow, () {
      _timers.remove(id);
      unawaited(
        repository
            .markDismissed(scope.householdId, scope.membershipId, id)
            .then((result) {
              // A refused write shows the card again.
              if (result.isErr) state = {...state}..remove(id);
            }),
      );
    });
  }

  /// Brings proposal [id] back when its write has not been sent yet.
  void undo(String id) {
    final timer = _timers.remove(id);
    if (timer == null) return;
    timer.cancel();
    state = {...state}..remove(id);
  }
}

/// The IDs of the proposals confirmed in this session: the cards stay hidden
/// even while the `confirmed` write still waits in the offline queue.
@Riverpod(keepAlive: true)
class ConfirmedProposals extends _$ConfirmedProposals {
  @override
  Set<String> build() => const {};

  /// Hides proposal [id].
  void add(String id) => state = {...state, id};
}

/// The proposals that show: pending, not expired, not just dismissed and not
/// confirmed.
@riverpod
List<AiProposal> visibleProposals(Ref ref) {
  final all = ref.watch(pendingProposalsProvider).value ?? const [];
  final hidden = {
    ...ref.watch(dismissedProposalsProvider),
    ...ref.watch(confirmedProposalsProvider),
  };
  final now = ref.watch(appClockProvider)();
  return [
    for (final proposal in liveProposals(all, now))
      if (!hidden.contains(proposal.id)) proposal,
  ];
}

/// How many proposals wait (the number on the banner of the book).
@riverpod
int pendingProposalCount(Ref ref) => ref.watch(visibleProposalsProvider).length;
