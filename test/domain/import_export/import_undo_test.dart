import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

Transaction _row(
  String id, {
  String? batch = 'b1',
  String account = 'wallet',
  String category = 'food',
  CalendarDay? day,
  DateTime? deletedAt,
}) => expense(
  id,
  amount: vnd(1000),
  account: owned(account),
  categoryId: category,
  occurredOn: day,
  origin: TransactionOrigin.import,
  deletedAt: deletedAt,
).copyWith(importBatchId: batch);

Transaction _eventRow(String id) => expense(
  id,
  amount: vnd(1000),
  account: owned('wallet'),
  eventId: 'E',
  origin: TransactionOrigin.import,
).copyWith(importBatchId: 'b1');

LedgerSnapshot _book(List<Transaction> transactions) => LedgerSnapshot(
  accounts: [
    account('wallet', name: 'Ví'),
    account('bank', name: 'Ngân hàng'),
  ],
  categories: [
    category('food', name: 'Ăn uống'),
    category('rice', name: 'Cơm', parentId: 'food'),
    category('pay', name: 'Lương', kind: CategoryKind.income),
  ],
  transactions: transactions,
);

void main() {
  group('importBatchesOf', () {
    test('lists each import with its live rows, the newest first', () {
      final snapshot = _book([
        _row('a', day: CalendarDay(2026, 1, 5)),
        _row('b', day: CalendarDay(2026, 3, 9)),
        _row('c', batch: 'b2'),
        _row('gone', deletedAt: fixedMoment),
        expense('plain', amount: vnd(5)),
      ]);

      final batches = importBatchesOf(snapshot);

      expect(batches.map((batch) => batch.batchId).toSet(), {'b1', 'b2'});
      final first = batches.firstWhere((batch) => batch.batchId == 'b1');
      expect(first.liveCount, 2);
      expect(first.firstDay, CalendarDay(2026, 1, 5));
      expect(first.lastDay, CalendarDay(2026, 3, 9));
    });

    test('leaves out an import with nothing live', () {
      final snapshot = _book([_row('a', deletedAt: fixedMoment)]);

      expect(importBatchesOf(snapshot), isEmpty);
      expect(undoneBatchesOf(snapshot), {'b1'});
    });
  });

  group('undoImportOperations', () {
    test('deletes every live row of the batch and nothing else', () {
      final snapshot = _book([
        _row('a'),
        _row('b'),
        _row('other', batch: 'b2'),
        _row('old', deletedAt: fixedMoment),
        expense('plain', amount: vnd(5)),
      ]);

      final operations = undoImportOperations(snapshot, 'b1');

      expect(operations.map((o) => o.primary.id).toSet(), {'a', 'b'});
      expect(operations.every((o) => o.primary.op == WriteOp.delete), isTrue);
    });

    test('deletes a transfer with its fee in one operation', () {
      final moved = transfer(
        't',
        amount: vnd(100),
        from: owned('wallet'),
        to: owned('bank'),
      ).copyWith(importBatchId: 'b1');
      final charged = fee(
        't-fee',
        transferId: 't',
        amount: vnd(1),
      ).copyWith(importBatchId: 'b1');
      final snapshot = _book([moved, charged]);

      final operations = undoImportOperations(snapshot, 'b1');

      expect(operations, hasLength(1));
      expect(operations.single.primary.id, 't');
      expect(operations.single.companions.single.id, 't-fee');
    });
  });

  group('importLeftoversOf', () {
    test('proposes what only the import used', () {
      final snapshot = _book([
        _row('a', account: 'bank', category: 'rice'),
        _row('b'),
        expense('plain', amount: vnd(5), account: owned('wallet')),
      ]);

      final leftovers = importLeftoversOf(snapshot, 'b1');

      expect(leftovers.accounts.map((a) => a.id), ['bank']);
      // The subcategory has no live row left, its parent still has one.
      expect(leftovers.categories.map((c) => c.id), ['rice']);
    });

    test('proposes a parent whose subcategories are all unused', () {
      final snapshot = _book([_row('a', category: 'rice')]);

      final leftovers = importLeftoversOf(snapshot, 'b1');

      expect(leftovers.categories.map((c) => c.id).toSet(), {'rice', 'food'});
      expect(leftovers.isEmpty, isFalse);
    });

    test('does not propose deleted or hidden ones', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('wallet', deletedAt: fixedMoment)],
        categories: [category('food', hidden: true)],
        transactions: [_row('a')],
      );

      expect(importLeftoversOf(snapshot, 'b1').isEmpty, isTrue);
    });
  });

  group('guests of an event (Story 15.6)', () {
    LedgerSnapshot withGuests(
      List<EventGuest> guests, [
      List<Transaction> txs = const [],
    ]) => LedgerSnapshot(
      accounts: [account('wallet')],
      categories: [category('food')],
      events: [event('E')],
      transactions: txs,
      eventGuests: guests,
    );

    test('lists an import of an event with its guests and costs counted '
        'together, apart from the ledger imports', () {
      final snapshot = withGuests(
        [
          eventGuest('g1', importBatchId: 'b1'),
          eventGuest('g2', importBatchId: 'b1'),
          eventGuest('g3', importBatchId: 'b1', deletedAt: fixedMoment),
        ],
        [_eventRow('c1'), _row('ledger', batch: 'b2')],
      );

      final forEvent = importBatchesOf(snapshot, eventId: 'E');
      expect(forEvent.map((b) => b.batchId), ['b1']);
      expect(forEvent.single.liveCount, 3);
      expect(forEvent.single.guestCount, 2);
      expect(forEvent.single.transactionCount, 1);
      expect(importBatchesOf(snapshot).map((b) => b.batchId), ['b2']);
      expect(importBatchesOf(snapshot, eventId: 'other'), isEmpty);
    });

    test('one record linked to an event later keeps a ledger import', () {
      final snapshot = _book([
        _row('t1'),
        _row('t2'),
        _eventRow('t3'),
      ]);
      expect(importBatchesOf(snapshot).map((b) => b.batchId), ['b1']);
      expect(importBatchesOf(snapshot, eventId: 'E'), isEmpty);
    });

    test('a batch of guests only still has days and a time', () {
      final snapshot = withGuests([eventGuest('g1', importBatchId: 'b1')]);
      final batch = importBatchesOf(snapshot, eventId: 'E').single;
      expect(batch.firstDay, batch.lastDay);
      expect(batch.importedAt, fixedMoment);
    });

    test('undoing deletes the live guests and transactions of the batch', () {
      final snapshot = withGuests(
        [
          eventGuest('g1', importBatchId: 'b1'),
          eventGuest('g2', importBatchId: 'b1', deletedAt: fixedMoment),
          eventGuest('g3', importBatchId: 'b9'),
        ],
        [_eventRow('c1')],
      );

      final operations = undoImportOperations(snapshot, 'b1');

      expect(
        operations.map((o) => o.primary.id),
        unorderedEquals(['c1', 'g1']),
      );
      expect(operations.every((o) => o.primary.op == WriteOp.delete), isTrue);
      expect(undoImportPlan(snapshot, 'b1').rowCount, 2);
    });

    test('a batch with deleted guests and nothing live was undone', () {
      final snapshot = withGuests([
        eventGuest('g1', importBatchId: 'b1', deletedAt: fixedMoment),
        eventGuest('g2', importBatchId: 'b2'),
        eventGuest('g3', importBatchId: 'b2', deletedAt: fixedMoment),
      ]);
      expect(undoneBatchesOf(snapshot), {'b1'});
    });
  });
}
