import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../contract/ledger_store_contract.dart';
import '../../contract/ledger_writer_contract.dart';
import '../../support/ledger_fixtures.dart';

const String _householdId = 'h1';

/// The contract on a [MemoryLedgerServer] whose time is the real time, like
/// the Emulator's.
final class _MemoryHarness implements LedgerWriterHarness {
  new() {
    writer = MemoryLedgerWriter(
      server: server,
      householdId: _householdId,
      uid: uid,
      membershipId: membershipId,
      accountLookup: (id) => _accounts[id],
      clock: () => _now,
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  final Map<String, Account> _accounts = {};
  DateTime _now = DateTime.now().toUtc();

  @override
  late final LedgerWriter writer;

  @override
  String get uid => 'u1';

  @override
  String get membershipId => 'm1';

  @override
  String get otherMembershipId => 'm2';

  @override
  void registerAccount(Account account) => _accounts[account.id] = account;

  @override
  Future<Map<String, Object?>?> serverDoc(String path) async =>
      server.document('households/$_householdId/$path');

  @override
  Future<void> patchServerDoc(String path, Map<String, Object?> fields) async =>
      server.patch('households/$_householdId/$path', fields);

  @override
  void setClock(DateTime now) => _now = now;
}

void main() {
  ledgerWriterContract(() async => _MemoryHarness());

  group('MemoryLedgerServer', () {
    test('a template on an own fund (Story 6.2) is stored in the private '
        'zone and read back into the store', () async {
      const scope = LedgerScope(
        householdId: _householdId,
        uid: 'u1',
        membershipId: 'm1',
      );
      final server = MemoryLedgerServer();
      final backend = MemoryLedgerBackend(server);
      final store = LedgerStore(backend.source(scope));
      addTearDown(store.dispose);
      final writer = OptimisticLedgerWriter(
        backend.writer(scope, (id) => store.current.snapshot.account(id)),
        store,
      );
      final fund = account(
        'F',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('m1'),
      );
      Future<void> write(LedgerOperation operation) async {
        final result = await writer.write([operation]);
        final batch = switch (result) {
          Ok(:final value) => value.single,
          Err(:final error) => fail('$error'),
        };
        expect(await batch.confirmed, const Ok<void, Failure>(null));
      }

      await write(LedgerOperation(AccountChange.create(fund)));
      await write(
        LedgerOperation(TemplateChange.create(template('T', accountId: 'F'))),
      );

      final stored = server.document(
        'households/$_householdId/private/m1/templates/T',
      );
      expect(stored?['account_id'], 'F');
      expect(server.document('households/$_householdId/templates/T'), isNull);
      // A second store has no pending writes: it reads T from the server.
      final reader = LedgerStore(backend.source(scope));
      addTearDown(reader.dispose);
      final state = await waitForLedger(
        reader,
        (state) => state.loaded && state.snapshot.template('T') != null,
      );
      expect(state.snapshot.template('T')!.accountId, 'F');

      // Another member (the owner too) on the same server never sees it.
      const other = LedgerScope(
        householdId: _householdId,
        uid: 'u2',
        membershipId: 'm2',
      );
      final otherStore = LedgerStore(backend.source(other));
      addTearDown(otherStore.dispose);
      final otherState = await waitForLedger(
        otherStore,
        (state) => state.loaded,
      );
      expect(otherState.snapshot.template('T'), isNull);
      expect(otherState.snapshot.templates, isEmpty);
      expect(otherState.snapshot.account('F'), isNull);
    });

    test('takes a private zone write only from its holder', () {
      final server = MemoryLedgerServer();
      final planned =
          LedgerWritePlanner(
            householdId: _householdId,
            uid: 'u2',
            membershipId: 'm1',
            accountLookup: (_) => null,
            clock: DateTime.now,
            newWriteId: () => 'w1',
          ).plan([
            LedgerOperation(
              AccountChange.create(
                account('F', visibility: const AccountVisibility.private('m1')),
              ),
            ),
          ]);
      final writes = switch (planned) {
        Ok(:final value) => value.single.writes,
        Err(:final error) => fail('$error'),
      };
      expect(server.apply(writes, uid: 'u2', membershipId: 'm2'), isFalse);
      expect(server.paths, isEmpty);
      expect(server.apply(writes, uid: 'u2', membershipId: 'm1'), isTrue);
      expect(
        server.document('households/$_householdId/private/m1/accounts/F'),
        isNotNull,
      );
    });

    test('refuses a schema below min_write_schema', () async {
      final h = _MemoryHarness();
      h.server.minWriteSchema = 2;
      final result = await h.writer.write([
        LedgerOperation(AccountChange.create(account('A'))),
      ]);
      final batch = switch (result) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      expect(
        await batch.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect(await h.serverDoc('accounts/A'), isNull);
    });

    test('refuses an edited_at more than 5 minutes ahead', () async {
      final h = _MemoryHarness()
        ..setClock(DateTime.now().toUtc().add(const Duration(minutes: 6)));
      final result = await h.writer.write([
        LedgerOperation(AccountChange.create(account('A'))),
      ]);
      final batch = switch (result) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      expect(
        await batch.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
    });

    test('restores a deleted account at any time, a transaction within '
        '30 days', () async {
      var serverNow = DateTime.now().toUtc();
      final server = MemoryLedgerServer(clock: () => serverNow);
      final accounts = <String, Account>{};
      var deviceNow = serverNow;
      final writer = MemoryLedgerWriter(
        server: server,
        householdId: _householdId,
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: (id) => accounts[id],
        clock: () => deviceNow,
      );
      Future<Result<void, Failure>> run(LedgerChange change) async {
        deviceNow = serverNow;
        final result = await writer.write([LedgerOperation(change)]);
        return switch (result) {
          Ok(:final value) => await value.single.confirmed,
          Err(:final error) => Err(error),
        };
      }

      final a = account('A');
      accounts['A'] = a;
      expect(await run(AccountChange.create(a)), const Ok<void, Failure>(null));
      final t = expense('t1', amount: vnd(5));
      expect(
        await run(TransactionChange.create(t)),
        const Ok<void, Failure>(null),
      );
      serverNow = serverNow.add(const Duration(seconds: 1));
      expect(await run(AccountChange.delete(a)), const Ok<void, Failure>(null));
      expect(
        await run(TransactionChange.delete(t)),
        const Ok<void, Failure>(null),
      );
      serverNow = serverNow.add(const Duration(days: 31));
      expect(
        await run(TransactionChange.restore(t)),
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      expect(
        await run(AccountChange.restore(a)),
        const Ok<void, Failure>(null),
      );
    });
  });
}
