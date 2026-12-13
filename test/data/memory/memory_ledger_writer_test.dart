import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/transaction.dart';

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

    test('keeps the event rules of the Firestore Rules (Story 15.1): event_id '
        'only on an income or expense that is not a fee, a string of at most '
        '36 characters; events and guests in the shared book only', () {
      List<PlannedWrite> writesOf(LedgerChange change, {String zone = 'm1'}) {
        final planned = LedgerWritePlanner(
          householdId: _householdId,
          uid: 'u1',
          membershipId: zone,
          accountLookup: account,
          clock: DateTime.now,
          newWriteId: () => 'w1',
        ).plan([LedgerOperation(change)]);
        return switch (planned) {
          Ok(:final value) => value.single.writes,
          Err(:final error) => fail('$error'),
        };
      }

      Map<String, Object?> withEventId(PlannedWrite write, Object? eventId) => {
        ...write.data,
        'event_id': eventId,
      };

      final write = writesOf(
        TransactionChange.create(expense('t1', amount: vnd(5), eventId: 'E')),
      ).single;
      expect(write.data['event_id'], 'E');
      final server = MemoryLedgerServer();
      bool put(Map<String, Object?> data) => server.apply(
        [PlannedWrite(path: write.path, data: data, merge: false)],
        uid: 'u1',
        membershipId: 'm1',
      );
      expect(put(withEventId(write, 'x' * 37)), isFalse);
      expect(put(withEventId(write, 5)), isFalse);
      expect(put(withEventId(write, '')), isFalse);
      expect(put({...write.data, 'kind': 'transfer'}), isFalse);
      expect(put({...write.data, 'origin': 'fee', 'fee_of': 'T'}), isFalse);
      expect(server.paths, isEmpty);
      expect(put(write.data), isTrue);

      final eventWrite = writesOf(EventChange.create(event('E'))).single;
      expect(server.apply([eventWrite], uid: 'u1', membershipId: 'm1'), isTrue);
      final privateEvent = PlannedWrite(
        path: 'households/$_householdId/private/m1/events/E',
        data: eventWrite.data,
        merge: false,
      );
      expect(
        server.apply([privateEvent], uid: 'u1', membershipId: 'm1'),
        isFalse,
      );
      final guestWrite = writesOf(EventGuestChange.create(eventGuest('G')))
          .single;
      expect(
        server.apply(
          [
            PlannedWrite(
              path: 'households/$_householdId/private/m1/event_guests/G',
              data: guestWrite.data,
              merge: false,
            ),
          ],
          uid: 'u1',
          membershipId: 'm1',
        ),
        isFalse,
      );
      expect(server.apply([guestWrite], uid: 'u1', membershipId: 'm1'), isTrue);
    });

    test('takes a move (Story 6.5) only whole and from the creator; a '
        'tombstone takes no create, update or restore', () {
      final server = MemoryLedgerServer();
      final accounts = {
        'A': account('A'),
        'F': account(
          'F',
          type: AccountType.fund,
          visibility: const AccountVisibility.private('m1'),
        ),
      };
      var now = DateTime.now().toUtc();
      var count = 0;
      List<PlannedWrite> plan(
        List<LedgerOperation> operations, {
        String uid = 'u1',
      }) {
        now = now.add(const Duration(seconds: 1));
        final planned = LedgerWritePlanner(
          householdId: _householdId,
          uid: uid,
          membershipId: 'm1',
          accountLookup: (id) => accounts[id],
          clock: () => now,
          newWriteId: () => 'w${++count}',
        ).plan(operations);
        return switch (planned) {
          Ok(:final value) => value.single.writes,
          Err(:final error) => fail('$error'),
        };
      }

      bool apply(List<PlannedWrite> writes, {String uid = 'u1'}) =>
          server.apply(writes, uid: uid, membershipId: 'm1');
      const sharedPath = 'households/$_householdId/transactions/t1';
      const zonePath = 'households/$_householdId/private/m1/transactions/t1';

      final created = expense('t1', amount: vnd(5000), account: owned('A'));
      expect(
        apply(plan([LedgerOperation(TransactionChange.create(created))])),
        isTrue,
      );
      // As stored: the writer stamps the creation time.
      final shared = created.copyWith(
        createdAt: server.document(sharedPath)!['created_at']! as DateTime,
      );
      final inFund = (shared as Expense).copyWith(account: owned('F'));
      final moveOut = plan([
        LedgerOperation(
          TransactionChange.move(
            before: shared,
            after: inFund,
            overTombstone: false,
          ),
        ),
      ]);
      final tombstone = moveOut[1];
      expect(tombstone.path, sharedPath);

      // A tombstone alone, or with a field too many, is refused.
      expect(apply([tombstone]), isFalse);
      expect(
        apply([
          moveOut[0],
          PlannedWrite(
            path: tombstone.path,
            data: {...tombstone.data, 'amount': 5000},
            merge: false,
          ),
          moveOut[2],
        ]),
        isFalse,
      );
      // Only the creator moves it: u2, stamped as u2, with a valid create
      // of its own in the zone, leaves u1's expense alone (the writer plans
      // no move of another user's transaction, so the batch is forged).
      final byOther = plan([
        LedgerOperation(
          TransactionChange.move(
            before: shared,
            after: inFund,
            overTombstone: false,
          ),
        ),
      ]);
      expect(
        apply([
          PlannedWrite(
            path: byOther[0].path,
            data: {
              ...byOther[0].data,
              LedgerFields.createdBy: 'u2',
              LedgerFields.updatedBy: 'u2',
            },
            merge: false,
          ),
          PlannedWrite(
            path: byOther[1].path,
            data: {...byOther[1].data, LedgerFields.updatedBy: 'u2'},
            merge: false,
          ),
        ], uid: 'u2'),
        isFalse,
      );
      // A move older than the stored edit loses (AD-12).
      final later = now;
      now = (server.document(sharedPath)!['edited_at']! as DateTime).subtract(
        const Duration(seconds: 2),
      );
      expect(
        apply(
          plan([
            LedgerOperation(
              TransactionChange.move(
                before: shared,
                after: inFund,
                overTombstone: false,
              ),
            ),
          ]),
        ),
        isFalse,
      );
      now = later;
      expect(server.document(sharedPath)!['amount'], 5000);
      expect(apply(moveOut), isTrue);
      expect(server.document(sharedPath)!['moved'], isTrue);
      expect(server.document(zonePath)!['account_id'], 'F');

      // The tombstone takes no create, update, delete or restore.
      expect(
        apply(plan([LedgerOperation(TransactionChange.create(shared))])),
        isFalse,
      );
      for (final change in [
        TransactionChange.update(before: shared, after: shared),
        TransactionChange.delete(shared),
        TransactionChange.restore(shared.copyWith(deletedAt: now)),
      ]) {
        expect(
          apply(plan([LedgerOperation(change)])),
          isFalse,
          reason: '$change',
        );
      }

      // Back over the tombstone: refused alone, taken with the tombstone it
      // leaves in the zone, and taken again when sent again unchanged.
      final back = plan([
        LedgerOperation(
          TransactionChange.move(
            before: inFund,
            after: shared,
            overTombstone: true,
          ),
        ),
      ]);
      expect(apply([back[0]]), isFalse);
      expect(server.document(sharedPath)!['moved'], isTrue);
      expect(apply(back), isTrue);
      expect(server.document(sharedPath)!['write_op'], 'move_in');
      expect(server.document(sharedPath)!.containsKey('moved'), isFalse);
      expect(server.document(zonePath)!['moved'], isTrue);
      expect(apply(back), isTrue);
      expect(apply([back[0]]), isTrue);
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
