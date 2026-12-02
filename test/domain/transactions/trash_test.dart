import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/trash.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1, 10);

  group('canRestore and restoreDaysLeft', () {
    test('right after the delete: 30 days', () {
      final tx = expense('a', amount: vnd(1), deletedAt: now);
      expect(canRestore(tx, now), isTrue);
      expect(restoreDaysLeft(tx, now), 30);
    });

    test('29 days 23 hours later: 1 day; an hour left: 1 day', () {
      final tx = expense('a', amount: vnd(1), deletedAt: now);
      final late = now.add(const Duration(days: 29, hours: 23));
      expect(canRestore(tx, late), isTrue);
      expect(restoreDaysLeft(tx, late), 1);
      final day = now.add(const Duration(days: 1));
      expect(restoreDaysLeft(tx, day), 29);
      expect(restoreDaysLeft(tx, day.add(const Duration(microseconds: 1))), 29);
    });

    test('deleted by a device whose clock is a few minutes ahead: still 30 '
        'days, never 31', () {
      final tx = expense(
        'a',
        amount: vnd(1),
        deletedAt: now.add(const Duration(minutes: 3)),
      );
      expect(canRestore(tx, now), isTrue);
      expect(restoreDaysLeft(tx, now), 30);
    });

    test('exactly 30 days later: over', () {
      final tx = expense('a', amount: vnd(1), deletedAt: now);
      final over = now.add(restoreWindow);
      expect(canRestore(tx, over), isFalse);
      expect(restoreDaysLeft(tx, over), 0);
      expect(
        canRestore(tx, over.subtract(const Duration(microseconds: 1))),
        isTrue,
      );
    });

    test('a live transaction: not restorable, 0 days', () {
      final tx = expense('a', amount: vnd(1));
      expect(canRestore(tx, now), isFalse);
      expect(restoreDaysLeft(tx, now), 0);
    });
  });

  group('trashEntries', () {
    test('deleted and restorable only, latest delete first, then by ID; '
        'each with its days left', () {
      final today = now.subtract(const Duration(hours: 2));
      final old = now.subtract(const Duration(days: 29, hours: 1));
      final snapshot = LedgerSnapshot(
        transactions: [
          expense('live', amount: vnd(1)),
          expense('b', amount: vnd(1), deletedAt: today),
          expense('a', amount: vnd(1), deletedAt: today),
          income('d', amount: vnd(1), deletedAt: old),
          expense(
            'e',
            amount: vnd(1),
            deletedAt: now.subtract(const Duration(days: 31)),
          ),
        ],
      );
      final entries = trashEntries(snapshot, now: now);
      expect(entries.map((entry) => entry.transaction.id), ['b', 'a', 'd']);
      expect(entries.map((entry) => entry.daysLeft), [30, 30, 1]);
    });

    test('a transfer carries the fee deleted with it; a fee dropped by an '
        'earlier edit is not listed; an orphan fee is its own row', () {
      final deleted = now.subtract(const Duration(days: 1));
      final dropped = now.subtract(const Duration(days: 3));
      final snapshot = LedgerSnapshot(
        transactions: [
          transfer('t1', amount: vnd(2000000), deletedAt: deleted),
          fee('f1', transferId: 't1', amount: vnd(3300), deletedAt: deleted),
          transfer('t2', amount: vnd(100000)),
          fee('f2', transferId: 't2', amount: vnd(1100), deletedAt: dropped),
          transfer('t3', amount: vnd(500000), deletedAt: deleted),
          fee('f3', transferId: 't3', amount: vnd(2200), deletedAt: dropped),
          fee('f4', transferId: 'lost', amount: vnd(5000), deletedAt: dropped),
        ],
      );
      final entries = trashEntries(snapshot, now: now);
      expect(entries.map((entry) => entry.transaction.id), ['t3', 't1', 'f4']);
      expect(entries[0].fee, isNull);
      expect(entries[1].fee?.id, 'f1');
      expect(entries[2].fee, isNull);
    });

    test('empty when nothing is deleted', () {
      final snapshot = LedgerSnapshot(
        transactions: [expense('a', amount: vnd(1))],
      );
      expect(trashEntries(snapshot, now: now), isEmpty);
    });
  });
}
