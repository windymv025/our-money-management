import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/household/household_exit_controller.dart';

import '../../support/fake_account_repository.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/fake_push_service.dart';
import '../../support/fake_user_settings_repository.dart';

/// The fakes of one test, around a container signed in as the test user.
class _Harness {
  new({FakeAccountRepository? account})
    : account = account ?? FakeAccountRepository();

  final FakeAccountRepository account;
  final FakeAuthService auth = FakeAuthService.signedIn();
  final FakeHouseholdRepository households = FakeHouseholdRepository.owner();
  final FakeLocalDataRepository localData = FakeLocalDataRepository();
  final MemoryPendingChangesRepository pending =
      MemoryPendingChangesRepository();
  final FakePushService push = FakePushService();
  final FakePageReloader reloader = FakePageReloader();
  final List<Future<void> Function()> restarts = [];
  final List<HouseholdExitState> exitStates = [];
  late final ProviderContainer container;

  Future<void> start() async {
    container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        householdRepositoryProvider.overrideWithValue(households),
        userSettingsRepositoryProvider.overrideWithValue(
          FakeUserSettingsRepository(),
        ),
        consentRepositoryProvider.overrideWithValue(
          FakeConsentRepository.accepted(),
        ),
        membersRepositoryProvider.overrideWithValue(FakeMembersRepository()),
        accountRepositoryProvider.overrideWithValue(account),
        localDataRepositoryProvider.overrideWithValue(localData),
        pendingChangesRepositoryProvider.overrideWithValue(pending),
        pushServiceProvider.overrideWithValue(push),
        pageReloaderProvider.overrideWithValue(reloader.call),
        appRestarterProvider.overrideWithValue((whileStopped) async {
          restarts.add(whileStopped);
          await whileStopped();
        }),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(currentHouseholdProvider, (_, _) {})
      ..listen(signOutControllerProvider, (_, _) {})
      ..listen(
        householdExitControllerProvider,
        (_, next) => exitStates.add(next),
        fireImmediately: true,
      )
      ..listen(accountDeletionControllerProvider, (_, _) {});
    await pumpEventQueue();
  }

  AccountDeletionController get controller =>
      container.read(accountDeletionControllerProvider.notifier);

  AccountDeletionPhase get phase =>
      container.read(accountDeletionControllerProvider);

  SignOutPhase get signOutPhase => container.read(signOutControllerProvider);

  /// Ends the user's membership of the test household on the server, as
  /// `deleteAccount` does, as the memberships listener hears it.
  Future<void> leaveOnServer() async {
    households
      ..statuses[testHouseholdId] = MemberStatus.left
      ..emit(households.households!);
    await pumpEventQueue();
  }

  /// Whether the device was cleared the way sign-out clears it.
  void expectCleared() {
    expect(push.removals, 1);
    expect(
      auth.calls.map((call) => call.method),
      contains(FakeAuthMethod.signOut),
    );
    expect(pending.clears, 1);
    expect(localData.clears, 1);
    expect(reloader.reloads, 1);
  }

  void expectNotCleared() {
    expect(auth.calls, isEmpty);
    expect(pending.clears, 0);
    expect(localData.clears, 0);
  }
}

void main() {
  const owners = {testHouseholdId: 'uid-lan'};

  test('starts idle', () async {
    final harness = _Harness();
    await harness.start();
    expect(harness.phase, AccountDeletionPhase.idle);
    expect(harness.account.calls, isEmpty);
  });

  test('success: sends the owners, clears the device without waiting for '
      'the sync, and shows no notice for the households that ended', () async {
    final harness = _Harness();
    await harness.start();
    harness.pending.count = 2;
    final hold = harness.account.hold = Completer<void>();

    final answer = harness.controller.deleteAccount(owners);
    await pumpEventQueue();
    expect(harness.phase, AccountDeletionPhase.deleting);
    await harness.leaveOnServer();
    expect(harness.exitStates.last, const HouseholdExitState());

    hold.complete();
    expect(await answer, const Ok<void, Failure>(null));

    expect(harness.account.calls, [owners]);
    harness.expectCleared();
    // The router waits for S37 to close: then `finish` lets it go to S1.
    expect(harness.signOutPhase, SignOutPhase.signingOut);
    expect(harness.phase, AccountDeletionPhase.idle);
    expect(
      harness.exitStates.where(
        (state) => state.phase != HouseholdExitPhase.idle,
      ),
      isEmpty,
    );
    expect(harness.restarts, isEmpty);
  });

  test('a failure without the tombstone: back to idle with it, nothing '
      'cleared, sent once', () async {
    final harness = _Harness();
    await harness.start();
    harness.account.result = (_) => const Err(NetworkRequiredFailure());

    final answer = await harness.controller.deleteAccount(owners);

    expect(answer, const Err<void, Failure>(NetworkRequiredFailure()));
    expect(harness.phase, AccountDeletionPhase.idle);
    expect(harness.account.calls, hasLength(1));
    harness.expectNotCleared();
    expect(harness.signOutPhase, SignOutPhase.idle);
  });

  test('a failure with the tombstone: called twice more, then cleared and '
      'Ok', () async {
    final harness = _Harness();
    await harness.start();
    harness.account
      ..tombstoneOnDelete = true
      ..result = (_) => const Err(SyncRejectedFailure());

    final answer = await harness.controller.deleteAccount(owners);

    expect(answer, const Ok<void, Failure>(null));
    expect(harness.account.calls, [owners, owners, owners]);
    harness.expectCleared();
  });

  test('the tombstone, and the second call succeeds: no third call', () async {
    final harness = _Harness();
    await harness.start();
    harness.account
      ..tombstoneOnDelete = true
      ..result = (call) =>
          call == 1 ? const Err(NetworkRequiredFailure()) : const Ok(null);

    expect(
      await harness.controller.deleteAccount(owners),
      const Ok<void, Failure>(null),
    );
    expect(harness.account.calls, hasLength(2));
    harness.expectCleared();
  });

  test('while busy: null, nothing sent', () async {
    final harness = _Harness();
    await harness.start();
    final hold = harness.account.hold = Completer<void>();
    final first = harness.controller.deleteAccount(owners);
    await pumpEventQueue();

    expect(await harness.controller.deleteAccount(const {}), isNull);
    expect(harness.account.calls, hasLength(1));

    hold.complete();
    await first;
  });

  test('the app opens on an account with the tombstone: deleteAccount once '
      'to continue the job, then cleared and on to S1', () async {
    final harness = _Harness(account: FakeAccountRepository(deleted: true));
    await harness.start();
    await pumpEventQueue();

    expect(harness.account.calls, [<String, String>{}]);
    harness.expectCleared();
    expect(harness.signOutPhase, SignOutPhase.idle);
    expect(harness.phase, AccountDeletionPhase.idle);
  });

  test('the tombstone arrives while the app is open (another device): '
      'cleared even when the call fails, no notice', () async {
    final harness = _Harness();
    await harness.start();
    harness.account.result = (_) => const Err(PermissionDeniedFailure());

    await harness.leaveOnServer();
    harness.account.emitDeleted();
    await pumpEventQueue();

    expect(harness.account.calls, hasLength(1));
    harness.expectCleared();
    expect(harness.signOutPhase, SignOutPhase.idle);
    expect(
      harness.container.read(householdExitControllerProvider),
      const HouseholdExitState(),
    );
  });

  test('the tombstone arrives while S36 waits for the sync: that wait stops '
      'with false, and the device is cleared once', () async {
    final harness = _Harness();
    await harness.start();
    harness.pending.count = 2;
    await pumpEventQueue();
    final waiting = harness.container
        .read(signOutControllerProvider.notifier)
        .signOut();
    await pumpEventQueue();
    expect(harness.signOutPhase, SignOutPhase.waitingForSync);

    harness.account.emitDeleted();
    await pumpEventQueue();

    expect(await waiting, isFalse);
    harness.expectCleared();
    // The count reaching 0 later starts no second sign-out.
    harness.pending.count = 0;
    await pumpEventQueue();
    expect(harness.localData.clears, 1);
    expect(harness.push.removals, 1);
  });

  group('accountDeletionPreview', () {
    test('null while the members load, then the plan and the names', () async {
      final harness = _Harness();
      await harness.start();
      final sub = harness.container.listen(
        accountDeletionPreviewProvider,
        (_, _) {},
      );
      addTearDown(sub.close);
      await pumpEventQueue();

      final preview = harness.container.read(accountDeletionPreviewProvider)!;
      expect(preview.names, {testHouseholdId: testHouseholdName});
      expect(preview.plan.deletedHouseholdIds, isEmpty);
      final change = preview.plan.ownerChanges.single;
      expect(change.householdId, testHouseholdId);
      expect(change.candidates.map((m) => m.uid), ['uid-lan', 'uid-viewer']);
      expect(preview.toString(), isNot(contains(testHouseholdName)));
    });
  });
}
