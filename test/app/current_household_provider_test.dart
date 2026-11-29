import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_choice.dart';
import 'package:our_money/domain/settings/user_settings.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_household_repository.dart';
import '../support/fake_user_settings_repository.dart';

const String _olderId = testHouseholdId;
const String _newerId = '019b0000-0000-7000-8000-000000000001';

/// A container signed in as `user-a` (or [auth]), active in the older
/// [testHousehold] and a newer household (or [households]), with the user
/// settings of [settings].
ProviderContainer _container({
  FakeAuthService? auth,
  FakeHouseholdRepository? households,
  FakeUserSettingsRepository? settings,
}) {
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(
        auth ?? FakeAuthService.signedIn(const AuthUser(uid: 'user-a')),
      ),
      householdRepositoryProvider.overrideWithValue(
        households ??
            (FakeHouseholdRepository.loading()..emit([
              testHousehold(),
              testHousehold(id: _newerId, name: 'Nhà mới'),
            ])),
      ),
      userSettingsRepositoryProvider.overrideWithValue(
        settings ?? FakeUserSettingsRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(currentHouseholdIdProvider, (_, _) {});
  return container;
}

void main() {
  test('the preferred household starts again from null when the signed-in '
      'user changes', () async {
    final auth = FakeAuthService.signedIn(const AuthUser(uid: 'user-a'));
    // The fake's settings are shared by every user: refuse A's save, so B
    // has no household used last either.
    final settings = FakeUserSettingsRepository()
      ..resultFor = ((_) => const Err(SyncRejectedFailure()));
    final container = _container(auth: auth, settings: settings);
    await pumpEventQueue();
    expect(container.read(currentHouseholdIdProvider).value, _newerId);

    // User A opens the older household (as S4 does).
    container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
    await pumpEventQueue();
    expect(container.read(currentHouseholdIdProvider).value, _olderId);

    // User B signs in: the newest household again, not A's choice.
    auth.emit(const AuthUser(uid: 'user-b'));
    await pumpEventQueue();

    expect(container.read(preferredHouseholdIdProvider), isNull);
    expect(container.read(currentHouseholdIdProvider).value, _newerId);
  });

  group('the household used last', () {
    test('opens instead of the newest one when still active', () async {
      final container = _container(
        settings: FakeUserSettingsRepository(
          const UserSettings(lastHouseholdId: _olderId),
        ),
      );
      await pumpEventQueue();

      expect(container.read(currentHouseholdIdProvider).value, _olderId);
    });

    test('is skipped when its membership ended or it is unknown', () async {
      final households = FakeHouseholdRepository.loading()
        ..statuses[_olderId] = MemberStatus.left
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Mới')]);
      final ended = _container(
        households: households,
        settings: FakeUserSettingsRepository(
          const UserSettings(lastHouseholdId: _olderId),
        ),
      );
      final unknown = _container(
        settings: FakeUserSettingsRepository(
          const UserSettings(lastHouseholdId: 'not-a-household'),
        ),
      );
      await pumpEventQueue();

      expect(ended.read(currentHouseholdIdProvider).value, _newerId);
      expect(unknown.read(currentHouseholdIdProvider).value, _newerId);
    });

    test('is read once: a change from another device during the session '
        'does not move the household shown', () async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(lastHouseholdId: _olderId),
      );
      final container = _container(settings: settings);
      await pumpEventQueue();
      expect(container.read(currentHouseholdIdProvider).value, _olderId);

      settings.emit(const UserSettings(lastHouseholdId: _newerId));
      await pumpEventQueue();

      expect(container.read(currentHouseholdIdProvider).value, _olderId);
      expect(container.read(lastUsedHouseholdIdProvider).value, _olderId);
    });

    test('keeps the household loading while the settings load', () async {
      final settings = FakeUserSettingsRepository.loading();
      final container = _container(settings: settings);
      await pumpEventQueue();

      expect(container.read(currentHouseholdIdProvider).isLoading, isTrue);

      settings.emit(const UserSettings(lastHouseholdId: _olderId));
      await pumpEventQueue();

      expect(container.read(currentHouseholdIdProvider).value, _olderId);
    });

    test('a read error opens the newest household', () async {
      final settings = FakeUserSettingsRepository()
        ..emitError(StateError('offline'));
      final container = _container(settings: settings);
      await pumpEventQueue();

      expect(container.read(lastUsedHouseholdIdProvider).value, isNull);
      expect(container.read(currentHouseholdIdProvider).value, _newerId);
    });

    test('the preferred household wins over it', () async {
      final container = _container(
        settings: FakeUserSettingsRepository(
          const UserSettings(lastHouseholdId: _olderId),
        ),
      );
      await pumpEventQueue();

      container.read(preferredHouseholdIdProvider.notifier).set(_newerId);
      await pumpEventQueue();

      expect(container.read(currentHouseholdIdProvider).value, _newerId);
    });

    test('is read again when the signed-in user changes', () async {
      final auth = FakeAuthService.signedIn(const AuthUser(uid: 'user-a'));
      final settings = FakeUserSettingsRepository();
      final container = _container(auth: auth, settings: settings);
      await pumpEventQueue();
      expect(container.read(currentHouseholdIdProvider).value, _newerId);
      expect(settings.watchedUids, ['user-a']);

      settings.emit(const UserSettings(lastHouseholdId: _olderId));
      auth.emit(const AuthUser(uid: 'user-b'));
      await pumpEventQueue();

      expect(settings.watchedUids, ['user-a', 'user-b']);
      expect(container.read(currentHouseholdIdProvider).value, _olderId);
    });

    test('is null while nobody is signed in', () async {
      final container = _container(auth: FakeAuthService.signedOut());
      await pumpEventQueue();

      expect(container.read(lastUsedHouseholdIdProvider).value, isNull);
    });
  });

  group('PreferredHouseholdId.set', () {
    test('saves the household as the one used last, for the signed-in '
        'user', () async {
      final settings = FakeUserSettingsRepository();
      final container = _container(settings: settings);
      await pumpEventQueue();

      container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
      await pumpEventQueue();

      expect(settings.calls, [
        (
          method: FakeSettingsMethod.lastHousehold,
          uid: 'user-a',
          value: _olderId,
        ),
      ]);
    });

    test('saves nothing when the household does not change', () async {
      final settings = FakeUserSettingsRepository();
      final container = _container(settings: settings);
      await pumpEventQueue();

      container.read(preferredHouseholdIdProvider.notifier)
        ..set(_olderId)
        ..set(_olderId);
      await pumpEventQueue();

      expect(settings.calls, hasLength(1));
    });

    test('keeps the household of the session when the save is refused, '
        'without waiting for it', () async {
      final settings = FakeUserSettingsRepository()
        ..resultFor = ((_) => const Err(SyncRejectedFailure()));
      final container = _container(settings: settings);
      await pumpEventQueue();

      container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
      expect(container.read(preferredHouseholdIdProvider), _olderId);
      await pumpEventQueue();

      expect(container.read(preferredHouseholdIdProvider), _olderId);
      expect(container.read(currentHouseholdIdProvider).value, _olderId);
    });
  });

  group('householdChoices', () {
    test('lists the active households with the current one marked', () async {
      final container = _container()
        ..listen(householdChoicesProvider, (_, _) {});
      await pumpEventQueue();

      // By name: "nhà minh" before "nhà mới".
      expect(container.read(householdChoicesProvider).value, const [
        HouseholdChoice(
          id: _olderId,
          name: testHouseholdName,
          role: HouseholdRole.owner,
          isCurrent: false,
        ),
        HouseholdChoice(
          id: _newerId,
          name: 'Nhà mới',
          role: HouseholdRole.owner,
          isCurrent: true,
        ),
      ]);

      container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
      await pumpEventQueue();

      expect(
        container
            .read(householdChoicesProvider)
            .value
            ?.where((c) => c.isCurrent)
            .map((c) => c.id),
        [_olderId],
      );
    });

    test('loads while any household loads', () async {
      final answer = StreamController<CurrentHousehold?>.broadcast();
      addTearDown(answer.close);
      final households = FakeHouseholdRepository.loading()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Mới')])
        ..householdAnswer = (() => answer.stream);
      final container = _container(households: households)
        ..listen(householdChoicesProvider, (_, _) {});
      await pumpEventQueue();

      expect(container.read(householdChoicesProvider).isLoading, isTrue);

      answer.add(testHousehold());
      await pumpEventQueue();

      expect(container.read(householdChoicesProvider).hasValue, isTrue);
    });

    test('leaves out a household that cannot be read or shown', () async {
      final households = FakeHouseholdRepository.loading()
        ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Mới')])
        ..householdAnswer = (() => Stream.value(null));
      final container = _container(households: households)
        ..listen(householdChoicesProvider, (_, _) {});
      await pumpEventQueue();

      expect(container.read(householdChoicesProvider).value, isEmpty);
    });

    test(
      'a household whose stream fails is left out, without loading',
      () async {
        final households = FakeHouseholdRepository.loading()
          ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Mới')])
          ..householdAnswers[_olderId] = (() =>
              Stream.error(StateError('permission-denied')));
        final container = _container(households: households)
          ..listen(householdChoicesProvider, (_, _) {});
        await pumpEventQueue();

        final choices = container.read(householdChoicesProvider);
        expect(choices, isA<AsyncData<List<HouseholdChoice>>>());
        expect(choices.value?.map((c) => c.id), [_newerId]);
      },
    );

    test('loads while the memberships load, fails when they fail', () async {
      final households = FakeHouseholdRepository.loading();
      final container = _container(households: households)
        ..listen(householdChoicesProvider, (_, _) {});
      await pumpEventQueue();
      expect(container.read(householdChoicesProvider).isLoading, isTrue);

      households.emitError(StateError('offline'));
      await pumpEventQueue();
      expect(container.read(householdChoicesProvider).hasError, isTrue);
    });
  });
}
