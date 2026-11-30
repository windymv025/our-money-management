import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_household_repository.dart';
import '../support/fake_user_settings_repository.dart';
import '../support/ledger_fixtures.dart';

const String _olderId = testHouseholdId;
const String _newerId = '019b0000-0000-7000-8000-000000000001';

/// A container signed in as `user-a`, active in the older [testHousehold]
/// and a newer one, with the ledger on [backend] (none when `null`).
ProviderContainer _container({
  required FakeAuthService auth,
  required FakeHouseholdRepository households,
  LedgerBackend? backend,
}) {
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      householdRepositoryProvider.overrideWithValue(households),
      userSettingsRepositoryProvider.overrideWithValue(
        FakeUserSettingsRepository(),
      ),
      if (backend != null) ledgerBackendProvider.overrideWithValue(backend),
    ],
  );
  addTearDown(container.dispose);
  // Listened, as the root widget and the screens do: a provider nobody
  // listens to is paused.
  container
    ..listen(ledgerScopeProvider, (_, _) {})
    ..listen(ledgerStoreProvider, (_, _) {})
    ..listen(ledgerStateProvider, (_, _) {});
  return container;
}

void main() {
  late FakeAuthService auth;
  late FakeHouseholdRepository households;
  late MemoryLedgerServer server;

  setUp(() {
    auth = FakeAuthService.signedIn(const AuthUser(uid: 'user-a'));
    households = FakeHouseholdRepository.loading()
      ..emit([testHousehold(), testHousehold(id: _newerId, name: 'Nhà mới')]);
    server = MemoryLedgerServer();
  });

  test('the scope is the user, the household shown and their active '
      'membership in it', () async {
    final container = _container(
      auth: auth,
      households: households,
      backend: MemoryLedgerBackend(server),
    );
    await pumpEventQueue();
    expect(
      container.read(ledgerScopeProvider),
      const LedgerScope(
        householdId: _newerId,
        uid: 'user-a',
        membershipId: 'm-$_newerId',
      ),
    );
  });

  test('one store per open household: another household disposes the old '
      'store and makes a new one', () async {
    final container = _container(
      auth: auth,
      households: households,
      backend: MemoryLedgerBackend(server),
    );
    await pumpEventQueue();
    final first = container.read(ledgerStoreProvider)!;
    expect(first.isDisposed, isFalse);

    // Something else changes (a new list, same scope): the same store.
    households.emit([
      testHousehold(),
      testHousehold(id: _newerId, name: 'Nhà mới đổi tên'),
    ]);
    await pumpEventQueue();
    expect(container.read(ledgerStoreProvider), same(first));

    container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
    await pumpEventQueue();
    final second = container.read(ledgerStoreProvider)!;
    expect(second, isNot(same(first)));
    expect(first.isDisposed, isTrue);
    expect(second.isDisposed, isFalse);
  });

  test('sign-out disposes the store', () async {
    final container = _container(
      auth: auth,
      households: households,
      backend: MemoryLedgerBackend(server),
    );
    await pumpEventQueue();
    final store = container.read(ledgerStoreProvider)!;

    auth.emit(null);
    await pumpEventQueue();
    expect(container.read(ledgerScopeProvider), isNull);
    expect(container.read(ledgerStoreProvider), isNull);
    expect(store.isDisposed, isTrue);
  });

  test('a membership that ended has no scope', () async {
    households.statuses[_newerId] = MemberStatus.left;
    households.statuses[_olderId] = MemberStatus.left;
    households.emit(households.households!);
    final container = _container(
      auth: auth,
      households: households,
      backend: MemoryLedgerBackend(server),
    );
    await pumpEventQueue();
    expect(container.read(ledgerScopeProvider), isNull);
    expect(container.read(ledgerStoreProvider), isNull);
  });

  test('without a backend there is no store, writer or runner', () async {
    final container = _container(auth: auth, households: households);
    await pumpEventQueue();
    expect(container.read(ledgerScopeProvider), isNotNull);
    expect(container.read(ledgerStoreProvider), isNull);
    expect(container.read(ledgerWriterProvider), isNull);
    expect(container.read(backgroundTaskRunnerProvider), isNull);
    expect(await container.read(ledgerStateProvider.future), isNull);
  });

  test(
    'the writer shows each write in the store and finds accounts there',
    () async {
      final container = _container(
        auth: auth,
        households: households,
        backend: MemoryLedgerBackend(server),
      );
      await pumpEventQueue();
      final writer = container.read(ledgerWriterProvider)!;
      expect(writer, isA<OptimisticLedgerWriter>());
      server.reachable = false;
      await writer.write([LedgerOperation(AccountChange.create(account('A')))]);
      final written = await writer.write([
        LedgerOperation(
          TransactionChange.create(
            income('i1', amount: vnd(1000), createdBy: 'user-a'),
          ),
        ),
      ]);
      expect(written.isOk, isTrue);
      final store = container.read(ledgerStoreProvider)!;
      expect(store.current.snapshot.transaction('i1'), isNotNull);
      server.reachable = true;
      await pumpEventQueue();
      expect(
        server.document('households/$_newerId/transactions/i1'),
        isNotNull,
      );
      final state = await container.read(ledgerStateProvider.future);
      expect(state?.snapshot.account('A'), isNotNull);
    },
  );

  test('the runner locks per household with the device lock', () async {
    final lock = InProcessDeviceLock();
    final container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        householdRepositoryProvider.overrideWithValue(households),
        userSettingsRepositoryProvider.overrideWithValue(
          FakeUserSettingsRepository(),
        ),
        ledgerBackendProvider.overrideWithValue(MemoryLedgerBackend(server)),
        deviceLockProvider.overrideWithValue(lock),
      ],
    );
    addTearDown(container.dispose);
    container.listen(ledgerStoreProvider, (_, _) {});
    await pumpEventQueue();
    final runner = container.read(backgroundTaskRunnerProvider)!;
    expect(runner.lockName('recurring'), 'ourmoney.$_newerId.recurring');
    expect(
      await runner.run(
        'recurring',
        needs: LedgerChannel.values.toSet(),
        task: () async {},
      ),
      BackgroundTaskOutcome.ran,
    );
  });
}
