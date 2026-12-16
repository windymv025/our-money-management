import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_note_suggestion_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/ledger/signaling_ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/note_suggestion_repository.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_household_repository.dart';
import '../support/fake_user_settings_repository.dart';
import '../support/ledger_fixtures.dart';
import '../support/ledger_seed.dart';

const String _olderId = testHouseholdId;
const String _newerId = '019b0000-0000-7000-8000-000000000001';

/// A container signed in as `user-a`, active in the older [testHousehold]
/// and a newer one, with the ledger on [backend] (none when `null`).
ProviderContainer _container({
  required FakeAuthService auth,
  required FakeHouseholdRepository households,
  LedgerBackend? backend,
  List<Override> overrides = const [],
}) {
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      householdRepositoryProvider.overrideWithValue(households),
      userSettingsRepositoryProvider.overrideWithValue(
        FakeUserSettingsRepository(),
      ),
      if (backend != null) ledgerBackendProvider.overrideWithValue(backend),
      ...overrides,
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

/// Note suggestions in memory that count, per household, the listeners of
/// [watch] still listening.
final class _TrackedRepository implements NoteSuggestionRepository {
  final MemoryNoteSuggestionRepository inner = MemoryNoteSuggestionRepository();
  final Map<String, int> listening = {};

  @override
  Stream<StoredNoteSuggestions> watch(String uid, String householdId) {
    late final StreamController<StoredNoteSuggestions> controller;
    StreamSubscription<StoredNoteSuggestions>? reads;
    controller = StreamController(
      onListen: () {
        listening[householdId] = (listening[householdId] ?? 0) + 1;
        reads = inner
            .watch(uid, householdId)
            .listen(controller.add, onError: controller.addError);
      },
      onCancel: () {
        listening[householdId] = listening[householdId]! - 1;
        return reads?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<Result<void, Failure>> save(
    String uid,
    List<NoteSuggestion> suggestions,
  ) => inner.save(uid, suggestions);

  @override
  Stream<DateTime?> watchClearedAt(String uid) => inner.watchClearedAt(uid);

  @override
  Future<Result<void, Failure>> clear(String uid, DateTime at) =>
      inner.clear(uid, at);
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
      // The usage marker signal wraps the optimistic writer (Story 18.4).
      expect(writer, isA<SignalingLedgerWriter>());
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

  test('note suggestions and their harvester follow the open household; '
      'sign-out leaves none', () async {
    final repository = _TrackedRepository();
    repository.inner.seed('user-a', [
      NoteSuggestion(
        id: 'n-old',
        householdId: _olderId,
        text: 'Đi chợ',
        lastUsedAt: DateTime.utc(2026, 12),
      ),
      NoteSuggestion(
        id: 'n-new',
        householdId: _newerId,
        text: 'Học phí',
        lastUsedAt: DateTime.utc(2026, 12),
      ),
    ]);
    final container =
        _container(
            auth: auth,
            households: households,
            backend: MemoryLedgerBackend(server),
            overrides: [
              noteSuggestionRepositoryProvider.overrideWithValue(repository),
            ],
          )
          ..listen(noteSuggestionsProvider, (_, _) {})
          ..listen(noteSuggestionHarvesterProvider, (_, _) {});
    List<String>? texts() => container
        .read(noteSuggestionsProvider)
        .value
        ?.map((suggestion) => suggestion.text)
        .toList();

    await pumpEventQueue();
    expect(texts(), ['Học phí']);
    final first = container.read(noteSuggestionHarvesterProvider);
    expect(first, isNotNull);
    // The list and the harvester.
    expect(repository.listening[_newerId], 2);

    container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
    await pumpEventQueue();
    expect(texts(), ['Đi chợ']);
    final second = container.read(noteSuggestionHarvesterProvider);
    expect(second, isNotNull);
    expect(second, isNot(same(first)));
    // The old harvester stopped listening: it was disposed.
    expect(repository.listening[_newerId], 0);
    expect(repository.listening[_olderId], 2);

    auth.emit(null);
    await pumpEventQueue();
    expect(texts(), isEmpty);
    expect(container.read(noteSuggestionHarvesterProvider), isNull);
    expect(repository.listening[_olderId], 0);
  });

  test('the private transfer pinner (Story 6.3) pins a transfer into the '
      "member's private funds with the scope's membership; another "
      'household makes a new one, a viewer or sign-out none', () async {
    const membershipId = 'm-$_newerId';
    seedAccount(server, account('X'), householdId: _newerId);
    seedPrivateAccount(
      server,
      account(
        'A',
        type: AccountType.fund,
        visibility: const AccountVisibility.private(membershipId),
      ),
      membershipId: membershipId,
      householdId: _newerId,
    );
    seedPrivateZone(
      server,
      'A',
      membershipId: membershipId,
      householdId: _newerId,
    );
    seedTransaction(
      server,
      transfer(
        't-in',
        amount: vnd(200000),
        createdBy: 'user-b',
        from: owned('X'),
        to: const AccountRef.privateFundOf(membershipId),
      ),
      householdId: _newerId,
    );
    final container = _container(
      auth: auth,
      households: households,
      backend: MemoryLedgerBackend(server),
    )..listen(privateTransferPinnerProvider, (_, _) {});
    await pumpEventQueue();
    final first = container.read(privateTransferPinnerProvider);
    expect(first, isNotNull);

    // After its delay, the pin is in the member's zone, on fund A.
    const sidePath =
        'households/$_newerId/private/$membershipId/transfer_sides/t-in';
    for (var i = 0; i < 50 && server.document(sidePath) == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(server.document(sidePath)?['fund_id'], 'A');

    container.read(preferredHouseholdIdProvider.notifier).set(_olderId);
    await pumpEventQueue();
    final second = container.read(privateTransferPinnerProvider);
    expect(second, isNotNull);
    expect(second, isNot(same(first)));

    households.emit([
      testHousehold(role: HouseholdRole.viewer),
      testHousehold(id: _newerId, name: 'Nhà mới'),
    ]);
    await pumpEventQueue();
    expect(container.read(privateTransferPinnerProvider), isNull);

    auth.emit(null);
    await pumpEventQueue();
    expect(container.read(privateTransferPinnerProvider), isNull);
  });
}
