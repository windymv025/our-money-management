import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

/// A [LedgerSource] the test feeds by hand.
class _FakeSource implements LedgerSource {
  final StreamController<LedgerSourceState> _states =
      StreamController<LedgerSourceState>.broadcast();
  bool closed = false;

  void emit(LedgerSourceState state) => _states.add(state);

  @override
  Stream<LedgerSourceState> watch() => _states.stream;

  @override
  Future<void> close() async {
    closed = true;
    await _states.close();
  }
}

/// A [PausableLedgerSource] that counts its pauses and resumes.
final class _FakePausableSource extends _FakeSource
    implements PausableLedgerSource {
  final List<String> calls = [];

  @override
  void pause() => calls.add('pause');

  @override
  void resume() => calls.add('resume');
}

/// A [LedgerWriter] that answers [result].
final class _FakeWriter implements LedgerWriter {
  new(this.result);

  final Result<List<LedgerBatch>, Failure> result;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => result;
}

final DateTime _t1 = DateTime.utc(2026, 11, 30, 1);
final DateTime _t2 = DateTime.utc(2026, 11, 30, 2);
final DateTime _t3 = DateTime.utc(2026, 11, 30, 3);

LedgerBatch _batch(
  String writeId,
  DateTime editedAt,
  List<LedgerChange> changes, {
  Future<Result<void, Failure>>? confirmed,
}) => LedgerBatch(
  writeId: writeId,
  editedAt: editedAt,
  changes: changes,
  confirmed: confirmed ?? Completer<Result<void, Failure>>().future,
);

LedgerSourceState _synced(
  Transaction transaction,
  EntryStamp stamp, {
  Set<LedgerChannel> loaded = const {},
  Set<LedgerChannel> serverSynced = const {},
}) => LedgerSourceState(
  transactions: {transaction.id: transaction},
  transactionStamps: {transaction.id: stamp},
  loadedChannels: loaded,
  serverSyncedChannels: serverSynced,
);

void main() {
  late _FakeSource source;
  late LedgerStore store;

  setUp(() {
    source = _FakeSource();
    store = LedgerStore(source);
  });

  tearDown(() => store.dispose());

  String? noteOf(String id) => store.current.snapshot.transaction(id)?.note;

  group('the optimistic layer', () {
    test('shows a batch at once, and goes once the synced document has '
        'its write_id', () async {
      store.applyBatches([
        _batch('w1', _t2, [
          TransactionChange.create(expense('e1', amount: vnd(1), note: 'mine')),
        ]),
        _batch('w1', _t2, [AccountChange.create(account('A'))]),
      ]);
      expect(noteOf('e1'), 'mine');
      expect(store.current.snapshot.account('A'), isNotNull);

      source.emit(
        _synced(
          expense('e1', amount: vnd(1), note: 'synced'),
          EntryStamp('w1', _t2),
        ),
      );
      await pumpEventQueue();
      expect(noteOf('e1'), 'synced');
      // The account overlay stays until the account is synced.
      expect(store.current.snapshot.account('A'), isNotNull);
    });

    test('goes when the synced document has a later edited_at', () async {
      store.applyBatches([
        _batch('w1', _t2, [
          TransactionChange.create(expense('e1', amount: vnd(1), note: 'mine')),
        ]),
      ]);
      source.emit(
        _synced(
          expense('e1', amount: vnd(1), note: 'other'),
          EntryStamp('w9', _t3),
        ),
      );
      await pumpEventQueue();
      expect(noteOf('e1'), 'other');
    });

    test(
      'stays over an older synced version until the batch is refused',
      () async {
        final confirmed = Completer<Result<void, Failure>>();
        store.applyBatches([
          _batch('w2', _t2, [
            TransactionChange(
              WriteOp.update,
              before: expense('e1', amount: vnd(1)),
              after: expense('e1', amount: vnd(1), note: 'mine'),
            ),
          ], confirmed: confirmed.future),
        ]);
        source.emit(
          _synced(
            expense('e1', amount: vnd(1), note: 'stored'),
            EntryStamp('w1', _t1),
          ),
        );
        await pumpEventQueue();
        expect(noteOf('e1'), 'mine');

        confirmed.complete(const Err(SyncRejectedFailure()));
        await pumpEventQueue();
        expect(noteOf('e1'), 'stored');
      },
    );

    test('a taken create goes once the synced ledger has its ID, '
        'whatever its write_id', () async {
      final confirmed = Completer<Result<void, Failure>>();
      store.applyBatches([
        _batch('w2', _t3, [
          TransactionChange.create(expense('e1', amount: vnd(1), note: 'mine')),
        ], confirmed: confirmed.future),
      ]);
      confirmed.complete(const Ok(null));
      await pumpEventQueue();
      expect(noteOf('e1'), 'mine');

      // The first create of the same ID, older.
      source.emit(
        _synced(
          expense('e1', amount: vnd(1), note: 'first'),
          EntryStamp('w1', _t1),
        ),
      );
      await pumpEventQueue();
      expect(noteOf('e1'), 'first');
    });

    test('a taken update stays until its version is synced', () async {
      store.applyBatches([
        _batch('w2', _t2, [
          TransactionChange(
            WriteOp.update,
            before: expense('e1', amount: vnd(1)),
            after: expense('e1', amount: vnd(1), note: 'mine'),
          ),
        ], confirmed: Future.value(const Ok(null))),
      ]);
      source.emit(
        _synced(expense('e1', amount: vnd(1)), EntryStamp('w1', _t1)),
      );
      await pumpEventQueue();
      expect(noteOf('e1'), 'mine');
    });

    test('a later batch replaces the overlay of the same document', () async {
      final first = Completer<Result<void, Failure>>();
      store
        ..applyBatches([
          _batch('w1', _t1, [
            TransactionChange.create(expense('e1', amount: vnd(1), note: 'a')),
          ], confirmed: first.future),
        ])
        ..applyBatches([
          _batch('w2', _t2, [
            TransactionChange(
              WriteOp.update,
              before: expense('e1', amount: vnd(1), note: 'a'),
              after: expense('e1', amount: vnd(1), note: 'b'),
            ),
          ]),
        ]);
      // The refusal of the first batch does not drop the second one.
      first.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(noteOf('e1'), 'b');
    });
  });

  test('drops what is left of an account deleted for good: its incomes and '
      'expenses, not its transfers', () async {
    final items = [
      expense('e', amount: vnd(1), account: const Owned('gone')),
      income('i', amount: vnd(1), account: const Owned('gone')),
      expense('kept', amount: vnd(1), account: const Owned('live')),
      transfer(
        't',
        amount: vnd(1),
        from: const Owned('gone'),
        to: const Owned('live'),
      ),
    ];
    source.emit(
      LedgerSourceState(
        accounts: {
          'gone': account('gone', deletedAt: _t1).copyWith(purgedAt: _t1),
          'live': account('live'),
        },
        transactions: {for (final item in items) item.id: item},
      ),
    );
    await pumpEventQueue();
    final snapshot = store.current.snapshot;
    expect({for (final item in snapshot.transactions) item.id}, {'kept', 't'});
    expect(deletedAccounts(snapshot), isEmpty);
  });

  group('holdSource', () {
    test('pauses the source once and resumes it after the last hold; '
        'writes of this device show meanwhile', () async {
      final pausable = _FakePausableSource();
      final held = LedgerStore(pausable);
      addTearDown(held.dispose);

      final first = held.holdSource();
      final second = held.holdSource();
      expect(pausable.calls, ['pause']);
      held.applyBatches([
        _batch('w1', _t2, [
          TransactionChange.create(expense('e1', amount: vnd(1))),
        ], confirmed: Future.value(const Ok(null))),
      ]);
      await pumpEventQueue();
      expect(held.current.snapshot.transaction('e1'), isNotNull);

      first();
      first();
      expect(pausable.calls, ['pause']);
      second();
      expect(pausable.calls, ['pause', 'resume']);
    });

    test('a store closed during a hold does not resume its source', () async {
      final pausable = _FakePausableSource();
      final held = LedgerStore(pausable);
      final release = held.holdSource();
      await held.dispose();
      release();
      expect(pausable.calls, ['pause']);
    });

    test('a source that cannot pause is left alone', () {
      expect(store.holdSource(), returnsNormally);
    });
  });

  group('moves between zones (Story 6.5)', () {
    final shared = expense('e1', amount: vnd(1), account: owned('A'));
    final inFund = (shared as Expense).copyWith(account: owned('F'));

    test('a move shows at once as an edit of its ID, its ID moved; it goes '
        'once the synced document has its write_id, and the synced '
        'tombstone keeps the ID moved', () async {
      source.emit(_synced(shared, EntryStamp('w0', _t1)));
      await pumpEventQueue();
      final confirmed = Completer<Result<void, Failure>>();
      store.applyBatches([
        _batch('w1', _t2, [
          TransactionChange.move(
            before: shared,
            after: inFund,
            overTombstone: false,
          ),
        ], confirmed: confirmed.future),
      ]);
      expect(
        store.current.snapshot.transaction('e1'),
        isA<Expense>().having((tx) => tx.account, 'account', owned('F')),
      );
      expect(store.current.snapshot.movedTransactionIds, {'e1'});

      // The tombstone came first: the synced ledger lost the transaction.
      source.emit(LedgerSourceState(movedTransactionIds: const {'e1'}));
      await pumpEventQueue();
      expect(store.current.snapshot.transaction('e1'), isNotNull);

      confirmed.complete(const Ok(null));
      source.emit(
        LedgerSourceState(
          transactions: {'e1': inFund},
          transactionStamps: {'e1': EntryStamp('w1', _t2)},
          movedTransactionIds: const {'e1'},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.transaction('e1'), inFund);
      expect(store.current.snapshot.movedTransactionIds, {'e1'});
    });

    test('a refused move goes back to the synced transaction, its ID no '
        'longer moved', () async {
      source.emit(_synced(shared, EntryStamp('w0', _t1)));
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          TransactionChange.move(
            before: shared,
            after: inFund,
            overTombstone: false,
          ),
        ], confirmed: Future.value(const Err(SyncRejectedFailure()))),
      ]);
      await pumpEventQueue();
      expect(store.current.snapshot.transaction('e1'), shared);
      expect(store.current.snapshot.movedTransactionIds, isEmpty);
    });
  });

  group('the private zone document (Story 6.1)', () {
    const zone = PrivateZone(membershipId: 'm1', defaultReceivingFundId: 'F');

    test('shows a written zone at once; it goes once the synced zone has its '
        'write_id', () async {
      store.applyBatches([
        _batch('w1', _t2, [const PrivateZoneChange.create(zone)]),
      ]);
      await pumpEventQueue();
      expect(store.current.snapshot.privateZone, zone);
      source.emit(
        LedgerSourceState(
          privateZone: zone.copyWith(defaultReceivingFundId: 'G'),
          privateZoneStamp: EntryStamp('w1', _t2),
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.privateZone?.defaultReceivingFundId, 'G');
    });

    test('an older synced zone does not replace the written one; a refused '
        'batch drops it', () async {
      final confirmed = Completer<Result<void, Failure>>();
      store.applyBatches([
        _batch('w2', _t2, [
          PrivateZoneChange.update(
            before: zone,
            after: zone.copyWith(defaultReceivingFundId: 'G'),
          ),
        ], confirmed: confirmed.future),
      ]);
      source.emit(
        LedgerSourceState(
          privateZone: zone,
          privateZoneStamp: EntryStamp('w1', _t1),
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.privateZone?.defaultReceivingFundId, 'G');
      confirmed.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.privateZone, zone);
    });

    test('without a zone document the snapshot has none', () async {
      source.emit(
        LedgerSourceState(loadedChannels: LedgerChannel.values.toSet()),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isTrue);
      expect(store.current.snapshot.privateZone, isNull);
    });
  });

  group('transfer sides (Story 6.3)', () {
    final pinnedAt = DateTime.utc(2026, 11);
    TransferSidePin pin(String fundId, {Money? toAmount, String? rate}) =>
        TransferSidePin(
          transactionId: 't1',
          side: FundSide.dest,
          fundId: fundId,
          toAmount: toAmount,
          toFxToMain: rate,
          createdBy: 'u1',
          createdAt: pinnedAt,
        );
    // Another member's transfer into pf:me, not pinned yet.
    final incoming = transfer(
      't1',
      amount: usd(10),
      from: owned('A'),
      to: const AccountRef.privateFundOf('m1'),
    ) as Transfer;

    test('a pin shows at once on the transfer and in the sides; it goes '
        'once the synced side has its write_id', () async {
      source.emit(_synced(incoming, EntryStamp('w0', _t1)));
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          TransferSideChange.create(pin('F', toAmount: vnd(250000), rate: '1')),
        ]),
      ]);
      await pumpEventQueue();
      var shown = store.current.snapshot.transaction('t1')! as Transfer;
      expect(shown.to, owned('F'));
      expect(shown.toAmount, vnd(250000));
      expect(shown.toFxToMain, '1');
      expect(store.current.snapshot.transferSides['t1']!.fundId, 'F');
      // The sync resolves it itself once the side is on the server.
      source.emit(
        LedgerSourceState(
          transactions: {
            't1': incoming.copyWith(
              to: owned('F'),
              toAmount: vnd(250000),
              toFxToMain: '1',
            ),
          },
          transactionStamps: {'t1': EntryStamp('w0', _t1)},
          transferSides: {'t1': pin('F', toAmount: vnd(250000), rate: '1')},
          transferSideStamps: {'t1': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      shown = store.current.snapshot.transaction('t1')! as Transfer;
      expect(shown.to, owned('F'));
    });

    test('once the synced side has the write_id of the pin, the synced '
        'fund shows, not the one written here', () async {
      source.emit(_synced(incoming, EntryStamp('w0', _t1)));
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [TransferSideChange.create(pin('F'))]),
      ]);
      await pumpEventQueue();
      // A repin from another device of the member got there after it.
      source.emit(
        LedgerSourceState(
          transactions: {'t1': incoming.copyWith(to: owned('G'))},
          transactionStamps: {'t1': EntryStamp('w0', _t1)},
          transferSides: {'t1': pin('G')},
          transferSideStamps: {'t1': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      final shown = store.current.snapshot.transaction('t1')! as Transfer;
      expect(shown.to, owned('G'));
      expect(store.current.snapshot.transferSides['t1']!.fundId, 'G');
    });

    test('a repin moves the side to the new fund and drops the amount the '
        'side gave; a refused batch puts it back', () async {
      final confirmed = Completer<Result<void, Failure>>();
      final stored = pin('F', toAmount: vnd(250000), rate: '1');
      source.emit(
        LedgerSourceState(
          transactions: {
            't1': incoming.copyWith(
              to: owned('F'),
              toAmount: vnd(250000),
              toFxToMain: '1',
            ),
          },
          transactionStamps: {'t1': EntryStamp('w0', _t1)},
          transferSides: {'t1': stored},
          transferSideStamps: {'t1': EntryStamp('w1', _t1)},
        ),
      );
      await pumpEventQueue();
      store.applyBatches([
        _batch('w2', _t2, [
          TransferSideChange.repin(before: stored, after: pin('F2')),
        ], confirmed: confirmed.future),
      ]);
      await pumpEventQueue();
      var shown = store.current.snapshot.transaction('t1')! as Transfer;
      expect(shown.to, owned('F2'));
      expect(shown.toAmount, isNull);
      expect(shown.toFxToMain, isNull);
      confirmed.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      shown = store.current.snapshot.transaction('t1')! as Transfer;
      expect(shown.to, owned('F'));
      expect(store.current.snapshot.transferSides['t1'], stored);
    });
  });

  test('loaded once every channel delivered its first load', () async {
    expect(store.current.loaded, isFalse);
    source.emit(
      LedgerSourceState(loadedChannels: const {LedgerChannel.sharedAccounts}),
    );
    await pumpEventQueue();
    expect(store.current.loaded, isFalse);
    source.emit(
      LedgerSourceState(loadedChannels: LedgerChannel.values.toSet()),
    );
    await pumpEventQueue();
    expect(store.current.loaded, isTrue);
  });

  group('serverSynced', () {
    test('completes once every channel asked for synced', () async {
      final needs = {
        LedgerChannel.sharedTransactions,
        LedgerChannel.privateTransactions,
      };
      var done = false;
      final synced = store.serverSynced(needs);
      unawaited(synced.then((_) => done = true));
      source.emit(
        LedgerSourceState(
          serverSyncedChannels: const {LedgerChannel.sharedTransactions},
        ),
      );
      await pumpEventQueue();
      expect(done, isFalse);
      source.emit(LedgerSourceState(serverSyncedChannels: needs));
      expect(await synced, isTrue);
      expect(await store.serverSynced(needs), isTrue);
    });

    test('answers false when the store is disposed first', () async {
      final synced = store.serverSynced({LedgerChannel.sharedAccounts});
      await store.dispose();
      expect(await synced, isFalse);
      expect(await store.serverSynced({LedgerChannel.sharedAccounts}), isFalse);
    });
  });

  test('dispose closes the source and ends watch', () async {
    final states = <LedgerState>[];
    final done = Completer<void>();
    store.watch().listen(states.add, onDone: done.complete);
    await pumpEventQueue();
    await store.dispose();
    await done.future;
    expect(source.closed, isTrue);
    expect(store.isDisposed, isTrue);
    expect(states, hasLength(1));
    // A batch after dispose changes nothing.
    store.applyBatches([
      _batch('w1', _t1, [AccountChange.create(account('A'))]),
    ]);
    expect(store.current.snapshot.account('A'), isNull);
  });

  test('watch sends the current state first', () async {
    store.applyBatches([
      _batch('w1', _t1, [AccountChange.create(account('A'))]),
    ]);
    final first = await store.watch().first;
    expect(first.snapshot.account('A'), isNotNull);
  });

  group('OptimisticLedgerWriter', () {
    test('shows every batch written in the store', () async {
      final batch = _batch('w1', _t1, [AccountChange.create(account('A'))]);
      final writer = OptimisticLedgerWriter(_FakeWriter(Ok([batch])), store);
      final result = await writer.write([]);
      expect(
        result,
        isA<Ok<List<LedgerBatch>, Failure>>().having(
          (ok) => ok.value,
          'value',
          [batch],
        ),
      );
      expect(store.current.snapshot.account('A'), isNotNull);
    });

    test('shows nothing on a failure', () async {
      final writer = OptimisticLedgerWriter(
        _FakeWriter(const Err(NotFoundFailure())),
        store,
      );
      expect(
        await writer.write([]),
        const Err<List<LedgerBatch>, Failure>(NotFoundFailure()),
      );
      expect(store.current.snapshot.accounts, isEmpty);
    });
  });

  test('an account overlay follows the same rules', () async {
    store.applyBatches([
      _batch('w1', _t2, [
        AccountChange.create(account('A').copyWith(name: 'mine')),
      ]),
    ]);
    source.emit(
      LedgerSourceState(
        accounts: {'A': account('A').copyWith(name: 'synced')},
        accountStamps: {'A': EntryStamp('w1', _t2)},
      ),
    );
    await pumpEventQueue();
    expect(store.current.snapshot.account('A')!.name, 'synced');
    expect(
      store.current.snapshot.account('A')!.visibility,
      const AccountVisibility.shared(),
    );
  });

  group('account groups (Story 3.4)', () {
    test('an overlay shows at once and goes with its synced version', () async {
      store.applyBatches([
        _batch('w1', _t2, [
          AccountGroupChange.create(accountGroup('G', name: 'mine')),
        ]),
      ]);
      expect(store.current.snapshot.accountGroup('G')!.name, 'mine');
      source.emit(
        LedgerSourceState(
          accountGroups: {'G': accountGroup('G', name: 'synced')},
          accountGroupStamps: {'G': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.accountGroup('G')!.name, 'synced');
    });

    test('an older synced version keeps the overlay; a refused batch drops '
        'it', () async {
      final refused = Completer<Result<void, Failure>>();
      source.emit(
        LedgerSourceState(
          accountGroups: {'G': accountGroup('G', name: 'old')},
          accountGroupStamps: {'G': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          AccountGroupChange.update(
            before: accountGroup('G', name: 'old'),
            after: accountGroup('G', name: 'new', sortOrder: 1),
          ),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.accountGroup('G')!.sortOrder, 1);
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.accountGroup('G')!.name, 'old');
    });

    test('loaded waits for the group channel too', () async {
      source.emit(
        LedgerSourceState(
          loadedChannels: {
            for (final channel in LedgerChannel.values)
              if (channel != LedgerChannel.sharedAccountGroups) channel,
          },
        ),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isFalse);
      expect(LedgerChannel.sharedAccountGroups.isPrivate, isFalse);
    });
  });

  group('categories (Story 3.6)', () {
    test('an overlay shows at once and goes with its synced version', () async {
      store.applyBatches([
        _batch('w1', _t2, [CategoryChange.create(category('C', name: 'mine'))]),
      ]);
      expect(store.current.snapshot.category('C')!.name, 'mine');
      source.emit(
        LedgerSourceState(
          categories: {'C': category('C', name: 'synced')},
          categoryStamps: {'C': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.category('C')!.name, 'synced');
    });

    test('an older synced version keeps the overlay; a refused batch drops '
        'it', () async {
      final refused = Completer<Result<void, Failure>>();
      source.emit(
        LedgerSourceState(
          categories: {'C': category('C', name: 'old')},
          categoryStamps: {'C': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          CategoryChange.update(
            before: category('C', name: 'old'),
            after: category('C', name: 'new', hidden: true),
          ),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.category('C')!.hidden, isTrue);
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.category('C')!.name, 'old');
    });

    test('loaded waits for the category channel too', () async {
      source.emit(
        LedgerSourceState(
          loadedChannels: {
            for (final channel in LedgerChannel.values)
              if (channel != LedgerChannel.sharedCategories) channel,
          },
        ),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isFalse);
      expect(LedgerChannel.sharedCategories.isPrivate, isFalse);
    });
  });

  group('recurring rules (Story 8.1)', () {
    test('an overlay shows at once and goes with its synced version, even '
        'when the synced content differs', () async {
      store.applyBatches([
        _batch('w1', _t2, [
          RecurringRuleChange.create(recurringRule('R', note: 'mine')),
        ]),
      ]);
      expect(store.current.snapshot.recurringRule('R')!.note, 'mine');
      source.emit(
        LedgerSourceState(
          recurringRules: {'R': recurringRule('R', note: 'synced')},
          recurringRuleStamps: {'R': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.recurringRule('R')!.note, 'synced');
    });

    test('an older synced version keeps the overlay; a refused batch drops '
        'it', () async {
      final refused = Completer<Result<void, Failure>>();
      final old = recurringRule('R', note: 'old');
      source.emit(
        LedgerSourceState(
          recurringRules: {'R': old},
          recurringRuleStamps: {'R': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          RecurringRuleChange.update(
            before: old,
            after: old.copyWith(note: 'new', interval: 2, version: 2),
          ),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.recurringRule('R')!.interval, 2);
      source.emit(
        LedgerSourceState(
          recurringRules: {'R': recurringRule('R', note: 'older')},
          recurringRuleStamps: {'R': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.recurringRule('R')!.note, 'new');
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.recurringRule('R')!.note, 'older');
    });

    test('a delete overlay shows at once', () async {
      final rule = recurringRule('R');
      source.emit(
        LedgerSourceState(
          recurringRules: {'R': rule},
          recurringRuleStamps: {'R': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          RecurringRuleChange.delete(rule.copyWith(deletedAt: _t2)),
        ]),
      ]);
      expect(store.current.snapshot.recurringRule('R')!.deletedAt, isNotNull);
    });

    test('loaded waits for both rule channels; one is shared, one '
        'private', () async {
      for (final waiting in [
        LedgerChannel.sharedRecurringRules,
        LedgerChannel.privateRecurringRules,
      ]) {
        source.emit(
          LedgerSourceState(
            loadedChannels: {
              for (final channel in LedgerChannel.values)
                if (channel != waiting) channel,
            },
          ),
        );
        await pumpEventQueue();
        expect(store.current.loaded, isFalse, reason: '$waiting');
      }
      expect(LedgerChannel.sharedRecurringRules.isPrivate, isFalse);
      expect(LedgerChannel.privateRecurringRules.isPrivate, isTrue);
    });
  });

  group('templates (Story 3.14)', () {
    test('an overlay shows at once and goes with its synced version, even '
        'when the synced content differs', () async {
      store.applyBatches([
        _batch('w1', _t2, [TemplateChange.create(template('T', name: 'mine'))]),
      ]);
      expect(store.current.snapshot.template('T')!.name, 'mine');
      source.emit(
        LedgerSourceState(
          templates: {'T': template('T', name: 'synced')},
          templateStamps: {'T': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.template('T')!.name, 'synced');
    });

    test('an older synced version keeps the overlay; a refused batch drops '
        'it', () async {
      final refused = Completer<Result<void, Failure>>();
      final old = template('T', name: 'old');
      source.emit(
        LedgerSourceState(
          templates: {'T': old},
          templateStamps: {'T': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          TemplateChange.update(
            before: old,
            after: old.copyWith(name: 'new'),
          ),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.template('T')!.name, 'new');
      source.emit(
        LedgerSourceState(
          templates: {'T': template('T', name: 'older')},
          templateStamps: {'T': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.template('T')!.name, 'new');
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.template('T')!.name, 'older');
    });

    test('loaded waits for the template channel too; it is shared', () async {
      source.emit(
        LedgerSourceState(
          loadedChannels: {
            for (final channel in LedgerChannel.values)
              if (channel != LedgerChannel.sharedTemplates) channel,
          },
        ),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isFalse);
      expect(LedgerChannel.sharedTemplates.isPrivate, isFalse);
    });

    test('loaded waits for the private template channel (Story 6.2) too; it '
        'is private', () async {
      source.emit(
        LedgerSourceState(
          loadedChannels: {
            for (final channel in LedgerChannel.values)
              if (channel != LedgerChannel.privateTemplates) channel,
          },
        ),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isFalse);
      expect(LedgerChannel.privateTemplates.isPrivate, isTrue);

      source.emit(
        LedgerSourceState(loadedChannels: LedgerChannel.values.toSet()),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isTrue);
    });
  });

  group('installment plans (Story 7.3)', () {
    final plan = InstallmentPlan(
      id: 'P',
      transactionId: 'T',
      cardAccountId: 'V',
      n: 6,
      startCycle: CalendarDay(2027, 3, 20),
      partAmount: vnd(2000000),
    );

    test('an overlay shows at once and goes with its synced version', () async {
      store.applyBatches([
        _batch('w1', _t2, [InstallmentPlanChange.create(plan)]),
      ]);
      expect(store.current.snapshot.installmentPlan('P'), plan);
      expect(store.current.snapshot.planOfTransaction('T'), plan);
      source.emit(
        LedgerSourceState(
          installmentPlans: {'P': plan},
          installmentPlanStamps: {'P': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.installmentPlan('P'), plan);
    });

    test('a refused batch drops the overlay; a synced plan stays', () async {
      final refused = Completer<Result<void, Failure>>();
      store.applyBatches([
        _batch('w1', _t2, [
          InstallmentPlanChange.create(plan),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.installmentPlans, hasLength(1));
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.installmentPlans, isEmpty);
    });

    test('a deleted plan shows as deleted and is no live plan', () async {
      source.emit(
        LedgerSourceState(
          installmentPlans: {'P': plan},
          installmentPlanStamps: {'P': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      store.applyBatches([
        _batch('w1', _t2, [
          InstallmentPlanChange.delete(plan.withDeletedAt(_t2)),
        ]),
      ]);
      expect(store.current.snapshot.installmentPlan('P')!.deletedAt, _t2);
      expect(store.current.snapshot.planOfTransaction('T'), isNull);
    });

    test('loaded waits for the plan channel too; it is shared', () async {
      source.emit(
        LedgerSourceState(
          loadedChannels: {
            for (final channel in LedgerChannel.values)
              if (channel != LedgerChannel.sharedInstallmentPlans) channel,
          },
        ),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isFalse);
      expect(LedgerChannel.sharedInstallmentPlans.isPrivate, isFalse);
    });
  });

  group('budgets (Story 10.1)', () {
    final saved = budget('food', '2026-12');

    test('an overlay shows at once and goes with its synced version', () async {
      store.applyBatches([
        _batch('w1', _t2, [BudgetChange.create(saved)]),
      ]);
      expect(store.current.snapshot.budget(saved.id), saved);
      source.emit(
        LedgerSourceState(
          budgets: {saved.id: saved},
          budgetStamps: {saved.id: EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.budget(saved.id), saved);
    });

    test(
      'an update shows over the synced limit; a refused batch drops it',
      () async {
        source.emit(
          LedgerSourceState(
            budgets: {saved.id: saved},
            budgetStamps: {saved.id: EntryStamp('w0', _t1)},
          ),
        );
        await pumpEventQueue();
        final edited = budget('food', '2026-12', amount: vnd(6000000));
        final refused = Completer<Result<void, Failure>>();
        store.applyBatches([
          _batch('w1', _t2, [
            BudgetChange.update(before: saved, after: edited),
          ], confirmed: refused.future),
        ]);
        expect(store.current.snapshot.budget(saved.id), edited);
        refused.complete(const Err(SyncRejectedFailure()));
        await pumpEventQueue();
        expect(store.current.snapshot.budget(saved.id), saved);
      },
    );

    test('loaded waits for the budget channel too; it is shared', () async {
      source.emit(
        LedgerSourceState(
          loadedChannels: {
            for (final channel in LedgerChannel.values)
              if (channel != LedgerChannel.sharedBudgets) channel,
          },
        ),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isFalse);
      expect(LedgerChannel.sharedBudgets.isPrivate, isFalse);
    });
  });

  group('day notes (Story 11.3)', () {
    final saved = dayNote('N', color: 'chart-3');

    test('an overlay shows at once and goes with its synced version', () async {
      store.applyBatches([
        _batch('w1', _t2, [DayNoteChange.create(saved)]),
      ]);
      expect(store.current.snapshot.dayNote('N'), saved);
      source.emit(
        LedgerSourceState(
          dayNotes: {'N': saved},
          dayNoteStamps: {'N': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.dayNote('N'), saved);
    });

    test('an update shows over the synced note; a refused delete drops its '
        'overlay', () async {
      source.emit(
        LedgerSourceState(
          dayNotes: {'N': saved},
          dayNoteStamps: {'N': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      final edited = dayNote('N', text: 'Đổi');
      store.applyBatches([
        _batch('w1', _t2, [DayNoteChange.update(before: saved, after: edited)]),
      ]);
      expect(store.current.snapshot.dayNote('N'), edited);
      final refused = Completer<Result<void, Failure>>();
      store.applyBatches([
        _batch('w2', _t2.add(const Duration(seconds: 1)), [
          DayNoteChange.delete(edited.withDeletedAt(_t2)),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.dayNote('N')!.deletedAt, _t2);
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      // The one overlay of the note is gone: the synced version shows.
      expect(store.current.snapshot.dayNote('N'), saved);
    });

    test('loaded waits for the day notes channel too; it is shared', () async {
      source.emit(
        LedgerSourceState(
          loadedChannels: {
            for (final channel in LedgerChannel.values)
              if (channel != LedgerChannel.sharedDayNotes) channel,
          },
        ),
      );
      await pumpEventQueue();
      expect(store.current.loaded, isFalse);
      expect(LedgerChannel.sharedDayNotes.isPrivate, isFalse);
    });
  });

  group('events and guests (Story 15.1)', () {
    final saved = event('E', budget: vnd(1000000));
    final guest = eventGuest('G', gift: vnd(500000));

    test('an event overlay shows at once, goes with its synced version, and '
        'a guest overlay does the same', () async {
      store.applyBatches([
        _batch('w1', _t2, [EventChange.create(saved)]),
        _batch('w2', _t2, [EventGuestChange.create(guest)]),
      ]);
      expect(store.current.snapshot.event('E'), saved);
      expect(store.current.snapshot.eventGuests.single, guest);
      source.emit(
        LedgerSourceState(
          events: {'E': saved},
          eventStamps: {'E': EntryStamp('w1', _t2)},
          eventGuests: {'G': guest},
          eventGuestStamps: {'G': EntryStamp('w2', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.event('E'), saved);
      expect(store.current.snapshot.eventGuests.single, guest);
    });

    test('an update shows over the synced event; a refused delete drops its '
        'overlay', () async {
      source.emit(
        LedgerSourceState(
          events: {'E': saved},
          eventStamps: {'E': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      final edited = saved.copyWith(name: 'Đổi tên');
      store.applyBatches([
        _batch('w1', _t2, [EventChange.update(before: saved, after: edited)]),
      ]);
      expect(store.current.snapshot.event('E'), edited);
      final refused = Completer<Result<void, Failure>>();
      store.applyBatches([
        _batch('w2', _t2.add(const Duration(seconds: 1)), [
          EventChange.delete(edited.copyWith(deletedAt: _t2)),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.event('E')!.deletedAt, _t2);
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.event('E'), saved);
    });

    test('deleting an event hides its guests from the totals but keeps the '
        'guests and the transactions as they are; a restore brings them '
        'back', () async {
      final spent = expense('t1', amount: vnd(4000), eventId: 'E');
      source.emit(
        LedgerSourceState(
          accounts: {'A': account('A')},
          transactions: {'t1': spent},
          events: {'E': saved},
          eventStamps: {'E': EntryStamp('w0', _t1)},
          eventGuests: {'G': guest},
          eventGuestStamps: {'G': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      EventTotals totals() => eventTotals(
        store.current.snapshot.event('E')!,
        store.current.snapshot,
        mainCurrency: 'VND',
      );
      expect(totals().guestGiftTotal, vnd(500000));

      store.applyBatches([
        _batch('w1', _t2, [EventChange.delete(saved.copyWith(deletedAt: _t2))]),
      ]);
      // One document changed: the guest and the transaction are untouched.
      expect(store.current.snapshot.eventGuests.single, guest);
      expect(store.current.snapshot.transaction('t1'), spent);
      expect(totals().guestGiftTotal, vnd(0));
      expect(totals().spent, vnd(4000));

      store.applyBatches([
        _batch('w2', _t2.add(const Duration(seconds: 1)), [
          EventChange.restore(saved),
        ]),
      ]);
      expect(totals().guestGiftTotal, vnd(500000));
    });

    test('loaded waits for the events and guests channels too; they are '
        'shared', () async {
      for (final missing in [
        LedgerChannel.sharedEvents,
        LedgerChannel.sharedEventGuests,
      ]) {
        source.emit(
          LedgerSourceState(
            loadedChannels: {
              for (final channel in LedgerChannel.values)
                if (channel != missing) channel,
            },
          ),
        );
        await pumpEventQueue();
        expect(store.current.loaded, isFalse);
        expect(missing.isPrivate, isFalse);
      }
    });

    test('a transaction overlay keeps its event ID', () {
      final linked = expense('t1', amount: vnd(100), eventId: 'E');
      store.applyBatches([
        _batch('w1', _t2, [TransactionChange.create(linked)]),
      ]);
      expect(store.current.snapshot.transaction('t1'), linked);
    });
  });

  group('receipt photos (Story 11.4)', () {
    final waiting = attachment('P');

    test('an overlay shows at once and goes with its synced version', () async {
      store.applyBatches([
        _batch('w1', _t2, [AttachmentChange.create(waiting)]),
      ]);
      expect(store.current.snapshot.attachment('P'), waiting);
      expect(store.current.snapshot.attachmentsOf('T'), [waiting]);
      source.emit(
        LedgerSourceState(
          attachments: {'P': waiting},
          attachmentStamps: {'P': EntryStamp('w1', _t2)},
        ),
      );
      await pumpEventQueue();
      expect(store.current.snapshot.attachment('P'), waiting);
    });

    test('an upload shows over the synced photo; a removed photo leaves '
        'attachmentsOf; a refused write drops its overlay', () async {
      source.emit(
        LedgerSourceState(
          attachments: {'P': waiting},
          attachmentStamps: {'P': EntryStamp('w0', _t1)},
        ),
      );
      await pumpEventQueue();
      final uploaded = waiting.copyWith(status: AttachmentStatus.uploaded);
      store.applyBatches([
        _batch('w1', _t2, [
          AttachmentChange.update(before: waiting, after: uploaded),
        ]),
      ]);
      expect(
        store.current.snapshot.attachment('P')!.status,
        AttachmentStatus.uploaded,
      );
      final refused = Completer<Result<void, Failure>>();
      store.applyBatches([
        _batch('w2', _t2.add(const Duration(seconds: 1)), [
          AttachmentChange.delete(uploaded.copyWith(deletedAt: _t2)),
        ], confirmed: refused.future),
      ]);
      expect(store.current.snapshot.attachmentsOf('T'), isEmpty);
      expect(store.current.snapshot.attachment('P')!.isDeleted, isTrue);
      refused.complete(const Err(SyncRejectedFailure()));
      await pumpEventQueue();
      expect(store.current.snapshot.attachmentsOf('T'), hasLength(1));
    });

    test('photos of a transaction come oldest first', () {
      store.applyBatches([
        _batch('w1', _t2, [
          AttachmentChange.create(attachment('B')),
          AttachmentChange.create(attachment('A')),
          AttachmentChange.create(attachment('C', transactionId: 'other')),
        ]),
      ]);
      expect(
        [
          for (final photo in store.current.snapshot.attachmentsOf('T'))
            photo.id,
        ],
        ['A', 'B'],
      );
    });

    test('loaded waits for both photo channels', () async {
      for (final missing in [
        LedgerChannel.sharedAttachments,
        LedgerChannel.privateAttachments,
      ]) {
        source.emit(
          LedgerSourceState(
            loadedChannels: {
              for (final channel in LedgerChannel.values)
                if (channel != missing) channel,
            },
          ),
        );
        await pumpEventQueue();
        expect(store.current.loaded, isFalse);
      }
    });
  });
}
