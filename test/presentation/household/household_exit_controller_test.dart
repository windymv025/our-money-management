import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart';
import 'package:our_money/presentation/household/household_exit_controller.dart';

import '../../support/fake_account_repository.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/fake_user_settings_repository.dart';

/// ID of a household newer than [testHouseholdId], so the app opens it.
const String _newerId = '019b0000-0000-7000-8000-000000000001';

/// An [AppRestarter] for tests: keeps each `whileStopped` in [calls] and
/// runs it, after [hold] when set.
class _FakeRestarter {
  final List<Future<void> Function()> calls = [];
  Completer<void>? hold;

  Future<void> call(Future<void> Function() whileStopped) async {
    calls.add(whileStopped);
    await hold?.future;
    await whileStopped();
  }
}

/// The fakes of one test, around a container signed in as the test user.
class _Harness {
  new({
    FakeHouseholdRepository? households,
    FakeAccountRepository? account,
    this.useDefaultRestarter = false,
  }) : households = households ?? FakeHouseholdRepository.owner(),
       account = account ?? FakeAccountRepository();

  final FakeHouseholdRepository households;
  final FakeAccountRepository account;
  final bool useDefaultRestarter;
  final FakeAuthService auth = FakeAuthService.signedIn();
  final FakeMembersRepository members = FakeMembersRepository();
  final FakeLocalDataRepository localData = FakeLocalDataRepository();
  final MemoryPendingChangesRepository pending =
      MemoryPendingChangesRepository();
  final _FakeRestarter restarter = _FakeRestarter();
  late final ProviderContainer container;
  final List<HouseholdExitState> states = [];

  Future<void> start() async {
    container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        householdRepositoryProvider.overrideWithValue(households),
        userSettingsRepositoryProvider.overrideWithValue(
          FakeUserSettingsRepository(),
        ),
        membersRepositoryProvider.overrideWithValue(members),
        accountRepositoryProvider.overrideWithValue(account),
        localDataRepositoryProvider.overrideWithValue(localData),
        pendingChangesRepositoryProvider.overrideWithValue(pending),
        if (!useDefaultRestarter)
          appRestarterProvider.overrideWithValue(restarter.call),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(currentHouseholdProvider, (_, _) {})
      ..listen(
        householdExitControllerProvider,
        (_, next) => states.add(next),
        fireImmediately: true,
      );
    await pumpEventQueue();
  }

  HouseholdExitState get state =>
      container.read(householdExitControllerProvider);

  HouseholdExitController get controller =>
      container.read(householdExitControllerProvider.notifier);

  /// Ends the user's membership of [householdId] with [status] on the
  /// server, as the memberships listener hears it.
  Future<void> end(String householdId, MemberStatus status) async {
    households
      ..statuses[householdId] = status
      ..emit(households.households!);
    await pumpEventQueue();
  }

  /// Puts the tombstone of `deleteHousehold` on the user's membership of
  /// [householdId], as the memberships listener hears it.
  Future<void> markDeleted(String householdId) async {
    households
      ..deleted.add(householdId)
      ..emit(households.households!);
    await pumpEventQueue();
  }
}

void main() {
  test('starts idle', () async {
    final harness = _Harness();
    await harness.start();
    expect(harness.state, const HouseholdExitState());
    expect(harness.restarter.calls, isEmpty);
  });

  for (final status in [MemberStatus.removed, MemberStatus.left]) {
    test('the household shown ends (${status.wireName}) elsewhere: the notice '
        'with its name', () async {
      final harness = _Harness();
      await harness.start();

      await harness.end(testHouseholdId, status);

      expect(
        harness.state,
        const HouseholdExitState(
          phase: HouseholdExitPhase.notice,
          householdName: testHouseholdName,
          householdId: testHouseholdId,
        ),
      );
      expect(harness.restarter.calls, isEmpty);
      expect(harness.localData.clears, 0);
    });
  }

  test('a household never shown on this device ends: the notice without a '
      'name', () async {
    final harness = _Harness(
      households: FakeHouseholdRepository.owner()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]),
    );
    await harness.start();
    expect(
      harness.container.read(currentHouseholdProvider).value?.id,
      _newerId,
    );

    await harness.end(testHouseholdId, MemberStatus.removed);

    expect(
      harness.state,
      const HouseholdExitState(
        phase: HouseholdExitPhase.notice,
        householdId: testHouseholdId,
      ),
    );
  });

  test('the name of a household shown earlier is remembered', () async {
    final harness = _Harness(
      households: FakeHouseholdRepository.owner()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]),
    );
    await harness.start();
    // Open the older household, then come back to the newer one.
    harness.container
        .read(preferredHouseholdIdProvider.notifier)
        .set(testHouseholdId);
    await pumpEventQueue();
    harness.container.read(preferredHouseholdIdProvider.notifier).set(_newerId);
    await pumpEventQueue();

    await harness.end(testHouseholdId, MemberStatus.left);

    expect(harness.state.householdName, testHouseholdName);
  });

  test('switching households, signing out and the first load: '
      'nothing', () async {
    final harness = _Harness(
      households: FakeHouseholdRepository.owner()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]),
    );
    await harness.start();
    harness.container
        .read(preferredHouseholdIdProvider.notifier)
        .set(testHouseholdId);
    await pumpEventQueue();
    // A household the user joins arrives at once, ended ones were never active.
    harness.households
      ..statuses['019c0000-0000-7000-8000-000000000001'] = MemberStatus.left
      ..emit([
        ...harness.households.households!,
        testHousehold(id: '019c0000-0000-7000-8000-000000000001'),
      ]);
    await pumpEventQueue();
    harness.auth.emit(null);
    await pumpEventQueue();

    expect(harness.states.map((s) => s.phase), [HouseholdExitPhase.idle]);
  });

  test('"Đã hiểu" cleans: with nothing pending, the app restarts with the '
      'local data cleared while stopped', () async {
    final harness = _Harness();
    await harness.start();
    harness.restarter.hold = Completer<void>();
    await harness.end(testHouseholdId, MemberStatus.removed);

    harness.controller.acknowledge();
    await pumpEventQueue();

    expect(harness.state.phase, HouseholdExitPhase.cleaning);
    expect(harness.state.householdName, testHouseholdName);
    expect(harness.restarter.calls, hasLength(1));
    expect(harness.localData.clears, 0);

    harness.restarter.hold!.complete();
    await pumpEventQueue();
    expect(harness.localData.clears, 1);
  });

  test('pending changes: the cleaning waits for them to reach 0', () async {
    final harness = _Harness();
    await harness.start();
    harness.pending.count = 2;
    await pumpEventQueue();
    await harness.end(testHouseholdId, MemberStatus.removed);

    harness.controller.acknowledge();
    await pumpEventQueue();
    expect(harness.state.phase, HouseholdExitPhase.cleaning);
    expect(harness.restarter.calls, isEmpty);

    harness.pending.count = 1;
    await pumpEventQueue();
    expect(harness.restarter.calls, isEmpty);

    harness.pending.count = 0;
    await pumpEventQueue();
    expect(harness.restarter.calls, hasLength(1));
    expect(harness.localData.clears, 1);
  });

  test('removed with changes of that household waiting: acknowledging drops '
      'them, then the cleaning waits only for the other households', () async {
    final harness = _Harness();
    await harness.start();
    harness.pending
      ..setCount(testHouseholdId, 2)
      ..setCount(_newerId, 1);
    await pumpEventQueue();
    await harness.end(testHouseholdId, MemberStatus.removed);
    expect(harness.pending.discards, isEmpty);

    harness.controller.acknowledge();
    await pumpEventQueue();
    expect(harness.pending.discards, [testHouseholdId]);
    expect(harness.state.phase, HouseholdExitPhase.cleaning);
    expect(harness.restarter.calls, isEmpty);
    // Online: the outbox is asked to settle the other household's change.
    expect(harness.pending.settles, 1);

    harness.pending.setCount(_newerId, 0);
    await pumpEventQueue();
    expect(harness.restarter.calls, hasLength(1));
    expect(harness.localData.clears, 1);
  });

  test(
    '"Đã hiểu" with nothing of that household waiting still drops what '
    'it kept (refused changes), and waits for the other households',
    () async {
      final harness = _Harness();
      await harness.start();
      harness.pending.setCount(_newerId, 1);
      await pumpEventQueue();
      await harness.end(testHouseholdId, MemberStatus.removed);

      harness.controller.acknowledge();
      await pumpEventQueue();
      expect(harness.pending.discards, [testHouseholdId]);
      expect(harness.state.phase, HouseholdExitPhase.cleaning);
      expect(harness.restarter.calls, isEmpty);
    },
  );

  test('a leave that succeeds drops the changes of that household; one that '
      'fails drops nothing', () async {
    final failing = _Harness();
    await failing.start();
    failing.pending.setCount(testHouseholdId, 2);
    failing.members.leaveResult = const Err(NetworkRequiredFailure());
    await failing.controller.leave(testHouseholdId);
    await pumpEventQueue();
    expect(failing.pending.discards, isEmpty);
    expect(failing.pending.count, 0);
    expect(failing.pending.current.of(testHouseholdId), 2);

    final harness = _Harness();
    await harness.start();
    harness.pending.setCount(testHouseholdId, 2);
    await harness.controller.leave(testHouseholdId);
    await pumpEventQueue();
    expect(harness.pending.discards, [testHouseholdId]);
    expect(harness.pending.current.total, 0);
    expect(harness.restarter.calls, hasLength(1));
  });

  test('another membership ending during the notice or the cleaning changes '
      'nothing', () async {
    final harness = _Harness(
      households: FakeHouseholdRepository.owner()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]),
    );
    await harness.start();
    harness.pending.count = 1;
    await harness.end(_newerId, MemberStatus.removed);
    const notice = HouseholdExitState(
      phase: HouseholdExitPhase.notice,
      householdName: 'Nhà mới',
      householdId: _newerId,
    );
    expect(harness.state, notice);

    await harness.end(testHouseholdId, MemberStatus.removed);
    expect(harness.state, notice);

    harness.controller.acknowledge();
    harness.households.statuses.clear();
    harness.households.emit(harness.households.households!);
    await pumpEventQueue();
    await harness.end(testHouseholdId, MemberStatus.left);
    expect(harness.state.phase, HouseholdExitPhase.cleaning);
    expect(harness.state.householdName, 'Nhà mới');
  });

  test('"Đã hiểu" outside the notice does nothing', () async {
    final harness = _Harness();
    await harness.start();
    harness.controller.acknowledge();
    await pumpEventQueue();
    expect(harness.state, const HouseholdExitState());
    expect(harness.restarter.calls, isEmpty);
  });

  test('leave: leaving, then cleaning without the notice, even when the '
      'ended membership arrives before the answer', () async {
    final harness = _Harness(
      households: FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.editor),
      ),
    );
    await harness.start();
    final hold = Completer<void>();
    harness.members.hold = hold;
    harness.restarter.hold = Completer<void>();

    final leaving = harness.controller.leave(testHouseholdId);
    await pumpEventQueue();
    expect(
      harness.state,
      const HouseholdExitState(
        phase: HouseholdExitPhase.leaving,
        householdName: testHouseholdName,
        householdId: testHouseholdId,
      ),
    );
    await harness.end(testHouseholdId, MemberStatus.left);
    expect(harness.state.phase, HouseholdExitPhase.leaving);

    hold.complete();
    expect(await leaving, const Ok<void, Failure>(null));
    await pumpEventQueue();

    expect(harness.members.leaves, [testHouseholdId]);
    expect(
      harness.states.map((s) => s.phase),
      isNot(contains(HouseholdExitPhase.notice)),
    );
    expect(harness.state.phase, HouseholdExitPhase.cleaning);
    expect(harness.restarter.calls, hasLength(1));

    harness.restarter.hold!.complete();
    await pumpEventQueue();
    expect(harness.localData.clears, 1);
  });

  test('leave while busy: null, nothing sent', () async {
    final harness = _Harness();
    await harness.start();
    final hold = Completer<void>();
    harness.members.hold = hold;

    final first = harness.controller.leave(testHouseholdId);
    expect(await harness.controller.leave(testHouseholdId), isNull);
    hold.complete();
    await first;
    expect(harness.members.leaves, hasLength(1));
    expect(await harness.controller.leave(testHouseholdId), isNull);
    expect(harness.members.leaves, hasLength(1));
  });

  test('leave fails: back to idle with the failure, nothing cleared', () async {
    final harness = _Harness();
    await harness.start();
    harness.members.leaveResult = const Err(NetworkRequiredFailure());

    expect(
      await harness.controller.leave(testHouseholdId),
      const Err<void, Failure>(NetworkRequiredFailure()),
    );
    await pumpEventQueue();

    expect(harness.state, const HouseholdExitState());
    expect(harness.restarter.calls, isEmpty);
    expect(harness.localData.clears, 0);

    // The household is not skipped any more: ending it elsewhere notices.
    await harness.end(testHouseholdId, MemberStatus.removed);
    expect(harness.state.phase, HouseholdExitPhase.notice);
  });

  test('leave fails but its own membership ended meanwhile: cleaning, and '
      'Ok', () async {
    final harness = _Harness(
      households: FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.editor),
      ),
    );
    await harness.start();
    final hold = Completer<void>();
    harness.members
      ..hold = hold
      ..leaveResult = const Err(NetworkRequiredFailure());
    harness.restarter.hold = Completer<void>();
    harness.pending.setCount(testHouseholdId, 2);

    final leaving = harness.controller.leave(testHouseholdId);
    await harness.end(testHouseholdId, MemberStatus.left);
    hold.complete();

    expect(await leaving, const Ok<void, Failure>(null));
    await pumpEventQueue();
    expect(harness.state.phase, HouseholdExitPhase.cleaning);
    expect(
      harness.states.map((s) => s.phase),
      isNot(contains(HouseholdExitPhase.notice)),
    );
    expect(harness.pending.discards, [testHouseholdId]);
    expect(harness.restarter.calls, hasLength(1));
  });

  test('another household ending while leave runs: its notice if the leave '
      'fails', () async {
    final harness = _Harness(
      households: FakeHouseholdRepository.owner()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]),
    );
    await harness.start();
    final hold = Completer<void>();
    harness.members
      ..hold = hold
      ..leaveResult = const Err(ConflictFailure());

    final leaving = harness.controller.leave(_newerId);
    await harness.end(testHouseholdId, MemberStatus.removed);
    expect(harness.state.phase, HouseholdExitPhase.leaving);
    hold.complete();
    await leaving;

    expect(
      harness.state,
      const HouseholdExitState(
        phase: HouseholdExitPhase.notice,
        householdId: testHouseholdId,
      ),
    );
  });

  test('without an AppRestartScope the default restarter only clears, then '
      'idle', () async {
    final harness = _Harness(useDefaultRestarter: true);
    await harness.start();
    await harness.end(testHouseholdId, MemberStatus.removed);

    harness.controller.acknowledge();
    await pumpEventQueue();

    expect(harness.localData.clears, 1);
    expect(harness.state, const HouseholdExitState());
  });

  group('deleteHousehold (Story 5.3)', () {
    test('success: leaving (deleted), then cleaning without the notice, even '
        'when the tombstone arrives before the answer', () async {
      final harness = _Harness();
      await harness.start();
      final hold = Completer<void>();
      harness.members.hold = hold;
      harness.restarter.hold = Completer<void>();

      final deleting = harness.controller.deleteHousehold(testHouseholdId);
      await pumpEventQueue();
      expect(
        harness.state,
        const HouseholdExitState(
          phase: HouseholdExitPhase.leaving,
          householdName: testHouseholdName,
          householdId: testHouseholdId,
          reason: HouseholdExitReason.deleted,
        ),
      );
      await harness.markDeleted(testHouseholdId);
      expect(harness.state.phase, HouseholdExitPhase.leaving);

      hold.complete();
      expect(await deleting, const Ok<void, Failure>(null));
      await pumpEventQueue();

      expect(harness.members.deletions, [testHouseholdId]);
      expect(
        harness.states.map((s) => s.phase),
        isNot(contains(HouseholdExitPhase.notice)),
      );
      expect(harness.state.phase, HouseholdExitPhase.cleaning);
      expect(harness.restarter.calls, hasLength(1));
      harness.restarter.hold!.complete();
      await pumpEventQueue();
      expect(harness.localData.clears, 1);
    });

    test('while busy: null, nothing sent', () async {
      final harness = _Harness();
      await harness.start();
      final hold = Completer<void>();
      harness.members.hold = hold;

      final first = harness.controller.deleteHousehold(testHouseholdId);
      expect(await harness.controller.deleteHousehold(testHouseholdId), isNull);
      expect(await harness.controller.leave(testHouseholdId), isNull);
      hold.complete();
      await first;
      expect(harness.members.deletions, hasLength(1));
      expect(harness.members.leaves, isEmpty);
    });

    for (final failure in const <Failure>[
      NetworkRequiredFailure(),
      RecentSignInRequiredFailure(),
      PermissionDeniedFailure(),
    ]) {
      test('fails without a tombstone (${failure.name}): back to idle with '
          'the failure, called once, nothing cleared', () async {
        final harness = _Harness();
        await harness.start();
        harness.members.deleteResult = (_) => Err(failure);

        expect(
          await harness.controller.deleteHousehold(testHouseholdId),
          Err<void, Failure>(failure),
        );
        await pumpEventQueue();

        expect(harness.members.deletions, [testHouseholdId]);
        expect(harness.state, const HouseholdExitState());
        expect(harness.restarter.calls, isEmpty);
        expect(harness.localData.clears, 0);
      });
    }

    test('fails but the tombstone is there: called twice more, then cleaning '
        'and Ok whatever they answer', () async {
      final harness = _Harness();
      await harness.start();
      harness.members
        ..onDelete = (id) {
          harness.households
            ..deleted.add(id)
            ..emit(harness.households.households!);
        }
        ..deleteResult = (_) => const Err(SyncRejectedFailure());
      harness.restarter.hold = Completer<void>();
      harness.pending.setCount(testHouseholdId, 2);

      expect(
        await harness.controller.deleteHousehold(testHouseholdId),
        const Ok<void, Failure>(null),
      );
      await pumpEventQueue();

      expect(harness.members.deletions, [
        testHouseholdId,
        testHouseholdId,
        testHouseholdId,
      ]);
      expect(harness.state.phase, HouseholdExitPhase.cleaning);
      expect(
        harness.states.map((s) => s.phase),
        isNot(contains(HouseholdExitPhase.notice)),
      );
      expect(harness.pending.discards, [testHouseholdId]);
      expect(harness.restarter.calls, hasLength(1));
    });

    test('fails once with the tombstone already held, then the second call '
        'finishes: two calls, cleaning', () async {
      final harness = _Harness();
      await harness.start();
      final hold = Completer<void>();
      harness.members
        ..hold = hold
        ..deleteResult = (call) =>
            call == 1 ? const Err(SyncRejectedFailure()) : const Ok(null);
      harness.restarter.hold = Completer<void>();

      final deleting = harness.controller.deleteHousehold(testHouseholdId);
      await harness.markDeleted(testHouseholdId);
      hold.complete();

      expect(await deleting, const Ok<void, Failure>(null));
      expect(harness.members.deletions, hasLength(2));
      expect(harness.state.phase, HouseholdExitPhase.cleaning);
    });

    test('another device: the tombstone of the household shown gives the '
        'notice "deleted" with its name', () async {
      final harness = _Harness(
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
      );
      await harness.start();

      await harness.markDeleted(testHouseholdId);

      expect(
        harness.state,
        const HouseholdExitState(
          phase: HouseholdExitPhase.notice,
          householdName: testHouseholdName,
          householdId: testHouseholdId,
          reason: HouseholdExitReason.deleted,
        ),
      );
      expect(harness.restarter.calls, isEmpty);
    });

    test('offline through the deletion: a membership that disappears gives '
        'the notice "deleted"', () async {
      final harness = _Harness(
        households: FakeHouseholdRepository.owner()
          ..emit([
            testHousehold(),
            testHousehold(id: _newerId, name: 'Nhà mới'),
          ]),
      );
      await harness.start();

      harness.households.emit([testHousehold()]);
      await pumpEventQueue();

      expect(
        harness.state,
        const HouseholdExitState(
          phase: HouseholdExitPhase.notice,
          householdName: 'Nhà mới',
          householdId: _newerId,
          reason: HouseholdExitReason.deleted,
        ),
      );
    });

    test('another household gets its tombstone while a deletion runs and '
        'fails: its notice, "deleted"', () async {
      final harness = _Harness(
        households: FakeHouseholdRepository.owner()
          ..emit([
            testHousehold(role: HouseholdRole.editor),
            testHousehold(id: _newerId, name: 'Nhà mới'),
          ]),
      );
      await harness.start();
      final hold = Completer<void>();
      harness.members
        ..hold = hold
        ..deleteResult = (_) => const Err(ConflictFailure());

      final deleting = harness.controller.deleteHousehold(_newerId);
      await harness.markDeleted(testHouseholdId);
      expect(harness.state.phase, HouseholdExitPhase.leaving);
      hold.complete();
      await deleting;

      expect(
        harness.state,
        const HouseholdExitState(
          phase: HouseholdExitPhase.notice,
          householdId: testHouseholdId,
          reason: HouseholdExitReason.deleted,
        ),
      );
    });

    test('another household disappears while a leave runs and fails: its '
        'notice, "deleted"', () async {
      final harness = _Harness(
        households: FakeHouseholdRepository.owner()
          ..emit([
            testHousehold(role: HouseholdRole.editor),
            testHousehold(
              id: _newerId,
              name: 'Nhà mới',
              role: HouseholdRole.editor,
            ),
          ]),
      );
      await harness.start();
      final hold = Completer<void>();
      harness.members
        ..hold = hold
        ..leaveResult = const Err(ConflictFailure());

      final leaving = harness.controller.leave(_newerId);
      harness.households.emit([
        testHousehold(
          id: _newerId,
          name: 'Nhà mới',
          role: HouseholdRole.editor,
        ),
      ]);
      await pumpEventQueue();
      hold.complete();
      await leaving;

      expect(
        harness.state,
        const HouseholdExitState(
          phase: HouseholdExitPhase.notice,
          householdId: testHouseholdId,
          reason: HouseholdExitReason.deleted,
        ),
      );
    });

    group('an unfinished deletion is resumed', () {
      test('first emission with a tombstone of a household the user owns: '
          'one deleteHousehold, no notice', () async {
        final harness = _Harness(
          households: FakeHouseholdRepository.owner()
            ..deleted.add(testHouseholdId),
        );
        await harness.start();

        expect(harness.members.deletions, [testHouseholdId]);
        expect(harness.state, const HouseholdExitState());
      });

      test('a tombstone of a household the user does not own: none', () async {
        final harness = _Harness(
          households: FakeHouseholdRepository.owner(
            testHousehold(role: HouseholdRole.editor),
          )..deleted.add(testHouseholdId),
        );
        await harness.start();

        expect(harness.members.deletions, isEmpty);
      });

      test('the same household emitted twice: still one call', () async {
        final harness = _Harness(
          households: FakeHouseholdRepository.owner()
            ..deleted.add(testHouseholdId),
        );
        await harness.start();
        harness.households.emit(harness.households.households!);
        await pumpEventQueue();

        expect(harness.members.deletions, [testHouseholdId]);
      });
    });

    group('the account is being deleted (Story 5.4)', () {
      test(
        'a membership that ends while deleteAccount runs: no notice',
        () async {
          final harness = _Harness();
          await harness.start();
          final hold = harness.account.hold = Completer<void>();
          final deletion = harness.container
              .read(accountDeletionControllerProvider.notifier)
              .deleteAccount(const {});
          await pumpEventQueue();

          await harness.end(testHouseholdId, MemberStatus.left);
          await harness.markDeleted(testHouseholdId);

          expect(harness.state, const HouseholdExitState());
          expect(harness.members.deletions, isEmpty);
          hold.complete();
          await deletion;
          expect(harness.states.map((state) => state.phase).toSet(), {
            HouseholdExitPhase.idle,
          });
        },
      );

      test('with the tombstone: no notice, and no deletion of a household '
          'is resumed', () async {
        final harness = _Harness(
          households: FakeHouseholdRepository.owner()
            ..deleted.add(testHouseholdId),
          account: FakeAccountRepository(deleted: true)
            ..hold = Completer<void>(),
        );
        await harness.start();

        await harness.end(testHouseholdId, MemberStatus.left);

        expect(harness.state, const HouseholdExitState());
        expect(harness.members.deletions, isEmpty);
      });

      test(
        'a notice already showing goes away when the tombstone arrives',
        () async {
          final harness = _Harness();
          await harness.start();
          await harness.end(testHouseholdId, MemberStatus.left);
          expect(harness.state.phase, HouseholdExitPhase.notice);
          harness.account.hold = Completer<void>();

          harness.account.emitDeleted();
          await pumpEventQueue();

          expect(harness.state, const HouseholdExitState());
        },
      );
    });

    test('left or removed stays "ended"', () async {
      final harness = _Harness();
      await harness.start();

      await harness.end(testHouseholdId, MemberStatus.removed);

      expect(harness.state.reason, HouseholdExitReason.ended);
    });

    test('toString keeps the name out', () {
      const state = HouseholdExitState(
        phase: HouseholdExitPhase.notice,
        householdName: 'Nhà Minh',
        householdId: testHouseholdId,
        reason: HouseholdExitReason.deleted,
      );
      expect('$state', 'HouseholdExitState(notice, deleted)');
    });
  });
}
