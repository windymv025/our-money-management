import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/auth/signed_out_elsewhere.dart';
import 'package:our_money/presentation/household/household_exit_controller.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/fake_push_service.dart';
import '../../support/fake_user_settings_repository.dart';

/// The fakes of one test, around a container where
/// [signedOutElsewhereProvider] is listened to, as the root widget does.
class _Harness {
  new({required this.isWeb, FakeAuthService? auth})
    : auth = auth ?? FakeAuthService.signedIn();

  final bool isWeb;
  final FakeAuthService auth;
  final FakeHouseholdRepository households = FakeHouseholdRepository.owner();
  final MemoryPendingChangesRepository pending =
      MemoryPendingChangesRepository();
  final FakePageReloader reloader = FakePageReloader();
  late final ProviderContainer container;

  Future<void> start() async {
    container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        isWebProvider.overrideWithValue(isWeb),
        pageReloaderProvider.overrideWithValue(reloader.call),
        householdRepositoryProvider.overrideWithValue(households),
        userSettingsRepositoryProvider.overrideWithValue(
          FakeUserSettingsRepository(),
        ),
        membersRepositoryProvider.overrideWithValue(FakeMembersRepository()),
        localDataRepositoryProvider.overrideWithValue(
          FakeLocalDataRepository(),
        ),
        pendingChangesRepositoryProvider.overrideWithValue(pending),
        pushServiceProvider.overrideWithValue(FakePushService()),
        appRestarterProvider.overrideWithValue((_) async {}),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(signedOutElsewhereProvider, (_, _) {})
      ..listen(currentHouseholdProvider, (_, _) {})
      ..listen(householdExitControllerProvider, (_, _) {})
      ..listen(pendingChangeCountProvider, (_, _) {});
    await pumpEventQueue();
  }

  /// Another tab signs out: this one hears nobody is signed in.
  Future<void> signOutElsewhere() async {
    auth.emit(null);
    await pumpEventQueue();
  }
}

void main() {
  test(
    'on web, a user signed out by another tab: the page reloads once',
    () async {
      final harness = _Harness(isWeb: true);
      await harness.start();
      expect(harness.reloader.reloads, 0);

      await harness.signOutElsewhere();
      expect(harness.reloader.reloads, 1);

      // Nobody signed in stays nobody: no second reload.
      harness.auth.emit(null);
      await pumpEventQueue();
      expect(harness.reloader.reloads, 1);
    },
  );

  test("this tab's own sign-out reloads only once, by itself", () async {
    final harness = _Harness(isWeb: true);
    await harness.start();

    final done = await harness.container
        .read(signOutControllerProvider.notifier)
        .signOut();

    expect(done, isTrue);
    expect(harness.reloader.reloads, 1);
  });

  test('while this tab waits to sign out, a sign-out elsewhere does not '
      'reload', () async {
    final harness = _Harness(isWeb: true);
    harness.pending.count = 2;
    await harness.start();
    final controller = harness.container.read(
      signOutControllerProvider.notifier,
    );
    final signOut = controller.signOut();
    await pumpEventQueue();
    expect(
      harness.container.read(signOutControllerProvider),
      SignOutPhase.waitingForSync,
    );

    await harness.signOutElsewhere();
    expect(harness.reloader.reloads, 0);
    controller.cancel();
    expect(await signOut, isFalse);
  });

  test("after this tab's own sign-out failed, a sign-out elsewhere still "
      'reloads once', () async {
    final harness = _Harness(isWeb: true);
    harness.auth.errorFor = (_) => AuthError.unknown;
    await harness.start();

    final done = await harness.container
        .read(signOutControllerProvider.notifier)
        .signOut();
    expect(done, isFalse);
    expect(
      harness.container.read(signOutControllerProvider),
      SignOutPhase.failed,
    );

    await harness.signOutElsewhere();
    expect(harness.reloader.reloads, 1);
  });

  test('while this tab clears a household that ended, a sign-out does not '
      'reload', () async {
    final harness = _Harness(isWeb: true);
    harness.pending.count = 1;
    await harness.start();
    harness.households
      ..statuses[testHouseholdId] = MemberStatus.removed
      ..emit(harness.households.households!);
    await pumpEventQueue();
    harness.container
        .read(householdExitControllerProvider.notifier)
        .acknowledge();
    expect(
      harness.container.read(householdExitControllerProvider).phase,
      HouseholdExitPhase.cleaning,
    );

    await harness.signOutElsewhere();
    expect(harness.reloader.reloads, 0);
  });

  test('outside the web nothing reloads', () async {
    final harness = _Harness(isWeb: false);
    await harness.start();

    await harness.signOutElsewhere();
    expect(harness.reloader.reloads, 0);
  });

  test('nobody signed in from the start: nothing reloads', () async {
    final harness = _Harness(isWeb: true, auth: FakeAuthService.signedOut());
    await harness.start();

    await harness.signOutElsewhere();
    expect(harness.reloader.reloads, 0);
  });

  test(
    'the first answer being nobody, after loading: nothing reloads',
    () async {
      final harness = _Harness(isWeb: true, auth: FakeAuthService.loading());
      await harness.start();

      await harness.signOutElsewhere();
      expect(harness.reloader.reloads, 0);
    },
  );
}
