import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

HistoryEntry _entry(
  String id, {
  required Transaction after,
  Transaction? before,
  WriteOp op = WriteOp.update,
  String editedBy = 'u1',
  DateTime? editedAt,
  bool rejectedVersion = false,
}) => HistoryEntry(
  id: id,
  transactionId: after.id,
  op: op,
  before: before,
  after: after,
  editedBy: editedBy,
  editedAt: editedAt ?? fixedMoment,
  rejectedVersion: rejectedVersion,
);

void main() {
  group('transactionHistory', () {
    test('its own entries and those of its fee, latest first, then by ID '
        'descending; other transactions left out', () {
      final spent = expense('t1', amount: vnd(392000));
      final transferred = transfer('tr', amount: vnd(1000000));
      final paid = fee('fee', transferId: 'tr', amount: vnd(3300));
      final snapshot = LedgerSnapshot(
        transactions: [spent, transferred, paid],
        history: [
          _entry(
            'a',
            after: spent,
            editedAt: fixedMoment.add(const Duration(minutes: 1)),
          ),
          _entry(
            'b',
            after: transferred,
            editedAt: fixedMoment.add(const Duration(minutes: 2)),
          ),
          _entry(
            'c',
            after: paid,
            before: paid,
            editedAt: fixedMoment.add(const Duration(minutes: 2)),
          ),
          _entry(
            'd',
            after: transferred,
            editedAt: fixedMoment.add(const Duration(minutes: 5)),
          ),
        ],
      );

      expect(transactionHistory(snapshot, 'tr').map((e) => e.id), [
        'd',
        'c',
        'b',
      ]);
      expect(transactionHistory(snapshot, 't1').map((e) => e.id), ['a']);
      expect(snapshot.historyOf('tr').map((e) => e.id).toSet(), {'b', 'd'});
      expect(snapshot.historyOf('fee').map((e) => e.id), ['c']);
    });

    test('a new transaction has no entry', () {
      final spent = expense('t1', amount: vnd(392000));
      final snapshot = LedgerSnapshot(transactions: [spent]);

      expect(transactionHistory(snapshot, 't1'), isEmpty);
      expect(snapshot.historyOf('t1'), isEmpty);
    });
  });

  group('historyChanges', () {
    final before = expense(
      't1',
      amount: vnd(392000),
      note: 'Đi chợ',
      tags: const ['nhà'],
    );

    test('amount and note: one line each, in field order', () {
      final after = before.copyWith(amount: vnd(400000), note: 'Chợ sáng');
      final changes = historyChanges(_entry('h', before: before, after: after));

      expect(changes.map((c) => c.field), [
        HistoryField.amount,
        HistoryField.note,
      ]);
      expect(changes.first.before, before);
      expect(changes.first.after, after);
    });

    test('a field that did not change is left out', () {
      expect(
        historyChanges(_entry('h', before: before, after: before)),
        isEmpty,
      );
      final trimmed = before.copyWith(note: ' Đi chợ ');
      expect(
        historyChanges(_entry('h', before: before, after: trimmed)),
        isEmpty,
      );
    });

    test('the currency counts as a change of amount', () {
      final after = before.copyWith(amount: usd(392000));
      expect(
        historyChanges(_entry('h', before: before, after: after))
            .map((c) => c.field),
        [HistoryField.amount],
      );
    });

    test('category, account, day, time, tags', () {
      final income = expense('t2', amount: vnd(1000));
      final changed = (income as Expense).copyWith(
        categoryId: 'other',
        account: owned('B'),
        tags: ['x'],
      );
      expect(
        historyChanges(_entry('h', before: income, after: changed))
            .map((c) => c.field),
        [HistoryField.category, HistoryField.account, HistoryField.tags],
      );
      final otherDay = income.copyWith(occurredOn: CalendarDay(2026, 11, 29));
      expect(
        historyChanges(_entry('h', before: income, after: otherDay))
            .map((c) => c.field),
        [HistoryField.date],
      );
      final otherTime = income.copyWith(
        occurredAt: fixedMoment.add(const Duration(minutes: 30)),
      );
      expect(
        historyChanges(_entry('h', before: income, after: otherTime))
            .map((c) => c.field),
        [HistoryField.date],
      );
    });

    test('a transfer: source, destination and the amount received', () {
      final moved = transfer('tr', amount: vnd(1000000)) as Transfer;
      final changed = moved.copyWith(
        from: owned('C'),
        to: owned('D'),
        toAmount: usd(4000),
        toFxToMain: '25000',
      );
      expect(
        historyChanges(_entry('h', before: moved, after: changed))
            .map((c) => c.field),
        [HistoryField.toAmount, HistoryField.account, HistoryField.destination],
      );
    });

    test('a fee edited: its amount', () {
      final paid = fee('fee', transferId: 'tr', amount: vnd(3300));
      final changed = paid.copyWith(amount: vnd(5000));
      expect(
        historyChanges(_entry('h', before: paid, after: changed))
            .map((c) => c.field),
        [HistoryField.amount],
      );
    });

    test('a losing version is compared like an update', () {
      final after = before.copyWith(note: 'mine');
      expect(
        historyChanges(
          _entry('h', before: before, after: after, rejectedVersion: true),
        ).map((c) => c.field),
        [HistoryField.note],
      );
    });

    test('delete, restore and an update without before: no line', () {
      final deleted = before.copyWith(deletedAt: fixedMoment);
      expect(
        historyChanges(
          _entry('h', before: before, after: deleted, op: WriteOp.delete),
        ),
        isEmpty,
      );
      expect(
        historyChanges(
          _entry('h', before: deleted, after: before, op: WriteOp.restore),
        ),
        isEmpty,
      );
      expect(
        historyChanges(_entry('h', after: before.copyWith(note: 'x'))),
        isEmpty,
      );
    });
  });
}
