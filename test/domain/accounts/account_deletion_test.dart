import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final DateTime _earlier = DateTime.utc(2026, 10);
final DateTime _later = DateTime.utc(2026, 11, 20);

/// Cash C with 3 expenses, 1 income and a transfer C → bank B with a fee
/// paid from C (the first row of the spec's matrix).
LedgerSnapshot _cashWithTransfer({Iterable<Transaction> extra = const []}) =>
    LedgerSnapshot(
      accounts: [
        account('C', name: 'Tiền mặt', type: AccountType.cash),
        account('B', name: 'Ngân hàng B', sortOrder: 1),
      ],
      transactions: [
        for (var i = 0; i < 3; i++)
          expense('e$i', amount: vnd(10000), account: owned('C')),
        income('i1', amount: vnd(50000), account: owned('C')),
        transfer('t1', amount: vnd(1000000), from: owned('C'), to: owned('B')),
        fee('t1-fee', transferId: 't1', amount: vnd(3300), account: owned('C')),
        ...extra,
      ],
    );

void main() {
  group('accountDeletionImpact', () {
    test('counts every shown transaction of the account, fees included, '
        'and names the other side of its transfers', () {
      final impact = accountDeletionImpact(_cashWithTransfer(), 'C');
      expect(impact.transactionCount, 6);
      expect(impact.transferSides, [owned('B')]);
      expect(impact.linkedCards, isEmpty);
      // From B's side: only the transfer, and C is the other side.
      final fromB = accountDeletionImpact(_cashWithTransfer(), 'B');
      expect(fromB.transactionCount, 1);
      expect(fromB.transferSides, [owned('C')]);
    });

    test('a new account: no transaction, nothing else', () {
      final snapshot = LedgerSnapshot(accounts: [account('N')]);
      expect(
        accountDeletionImpact(snapshot, 'N'),
        AccountDeletionImpact(
          transactionCount: 0,
          transferSides: const [],
          linkedCards: const [],
        ),
      );
    });

    test('soft-deleted transactions and the fee of a deleted transfer do '
        'not count; a hidden account counts as usual', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('C', hidden: true), account('B')],
        transactions: [
          expense('e1', amount: vnd(5), account: owned('C')),
          expense(
            'gone',
            amount: vnd(5),
            account: owned('C'),
            deletedAt: _earlier,
          ),
          transfer(
            't1',
            amount: vnd(5),
            from: owned('C'),
            to: owned('B'),
            deletedAt: _earlier,
          ),
          fee('t1-fee', transferId: 't1', amount: vnd(1), account: owned('C')),
        ],
      );
      final impact = accountDeletionImpact(snapshot, 'C');
      expect(impact.transactionCount, 1);
      expect(impact.transferSides, isEmpty);
    });

    test('transfer sides: each live account once in display order, then '
        "other members' private funds; deleted or unknown sides left out", () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('C'),
          account('Z', name: 'Z', sortOrder: 2),
          account('A', name: 'A', sortOrder: 1),
          account('X', deletedAt: _earlier),
        ],
        transactions: [
          transfer('t1', amount: vnd(5), from: owned('C'), to: owned('Z')),
          transfer('t2', amount: vnd(5), from: owned('Z'), to: owned('C')),
          transfer('t3', amount: vnd(5), from: owned('C'), to: owned('A')),
          transfer('t4', amount: vnd(5), from: owned('C'), to: owned('X')),
          transfer('t5', amount: vnd(5), from: owned('C'), to: owned('gone')),
          transfer(
            't6',
            amount: vnd(5),
            from: owned('C'),
            to: const AccountRef.privateFundOf('m3'),
          ),
          transfer(
            't7',
            amount: vnd(5),
            from: owned('C'),
            to: const AccountRef.privateFundOf('m2'),
          ),
          transfer(
            't8',
            amount: vnd(5),
            from: const AccountRef.privateFundOf('m2'),
            to: owned('C'),
          ),
          // Not C's: left alone.
          transfer('t9', amount: vnd(5), from: owned('A'), to: owned('Z')),
        ],
      );
      final impact = accountDeletionImpact(snapshot, 'C');
      expect(impact.transactionCount, 8);
      expect(impact.transferSides, [
        owned('A'),
        owned('Z'),
        const AccountRef.privateFundOf('m2'),
        const AccountRef.privateFundOf('m3'),
      ]);
    });

    test(
      'a transfer to the private fund of another member lists that fund',
      () {
        final impact = accountDeletionImpact(
          _cashWithTransfer(
            extra: [
              transfer(
                't2',
                amount: vnd(5),
                from: owned('C'),
                to: const AccountRef.privateFundOf('m2'),
              ),
            ],
          ),
          'C',
        );
        expect(impact.transferSides, [
          owned('B'),
          const AccountRef.privateFundOf('m2'),
        ]);
      },
    );

    test('a hidden debit card goes with its bank too', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('N', name: 'Ngân hàng N'),
          account(
            'H',
            name: 'Thẻ H',
            type: AccountType.debitCard,
            linkedAccountId: 'N',
            hidden: true,
          ),
        ],
      );
      expect(deletionGroupOf(snapshot, 'N').map((account) => account.id), [
        'N',
        'H',
      ]);
      expect(
        accountDeletionImpact(
          snapshot,
          'N',
        ).linkedCards.map((account) => account.id),
        ['H'],
      );
    });

    test('a bank account goes with its live debit cards: their expenses '
        'count, a transfer between them does not list a side', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('N', name: 'Ngân hàng N'),
          account(
            'D',
            name: 'Thẻ D',
            type: AccountType.debitCard,
            linkedAccountId: 'N',
          ),
          account(
            'D2',
            type: AccountType.debitCard,
            linkedAccountId: 'N',
            deletedAt: _earlier,
          ),
          account('W', type: AccountType.cash),
        ],
        transactions: [
          expense('d1', amount: vnd(200000), account: owned('D')),
          expense('d2', amount: vnd(1), account: owned('D2')),
          transfer('t1', amount: vnd(5), from: owned('N'), to: owned('D')),
          transfer('t2', amount: vnd(5), from: owned('W'), to: owned('D')),
        ],
      );
      expect(deletionGroupOf(snapshot, 'N').map((account) => account.id), [
        'N',
        'D',
      ]);
      final impact = accountDeletionImpact(snapshot, 'N');
      // d1, t1 and t2; d2 does not show (D2 is deleted).
      expect(impact.transactionCount, 3);
      expect(impact.transferSides, [owned('W')]);
      expect(impact.linkedCards.map((card) => card.id), ['D']);
    });

    test('a debit card alone goes alone', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('N'),
          account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
        ],
        transactions: [expense('d1', amount: vnd(5), account: owned('D'))],
      );
      expect(deletionGroupOf(snapshot, 'D').map((a) => a.id), ['D']);
      final impact = accountDeletionImpact(snapshot, 'D');
      expect(impact.transactionCount, 1);
      expect(impact.linkedCards, isEmpty);
      expect(deletionGroupOf(snapshot, 'missing'), isEmpty);
    });

    test('toString has no name and no amount', () {
      final impact = accountDeletionImpact(_cashWithTransfer(), 'C');
      expect(impact.toString(), isNot(contains('Tiền mặt')));
      expect(impact.toString(), isNot(contains('Ngân hàng')));
      expect(impact.toString(), isNot(contains('1000000')));
      expect(impact.toString(), contains('6 transactions'));
    });
  });

  group('after a delete (ledgerVisibility, unchanged)', () {
    test('a transfer shows while one side is live and hides when both are '
        'deleted', () {
      final oneDeleted = _cashWithTransfer().withDeleted({'C'});
      expect(
        ledgerVisibility(oneDeleted.transaction('t1')!, oneDeleted),
        LedgerVisibility.shown,
      );
      expect(
        ledgerVisibility(oneDeleted.transaction('e0')!, oneDeleted),
        LedgerVisibility.accountDeleted,
      );
      final bothDeleted = _cashWithTransfer().withDeleted({'C', 'B'});
      expect(
        ledgerVisibility(bothDeleted.transaction('t1')!, bothDeleted),
        LedgerVisibility.accountDeleted,
      );
    });
  });

  group('deletedAccounts', () {
    test("deleted shared accounts and the user's own private funds (Story "
        '6.1), the latest deleted first, then in display order', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('live'),
          account('old', deletedAt: _earlier),
          account('b', name: 'B', sortOrder: 1, deletedAt: _later),
          account('a', name: 'A', sortOrder: 1, deletedAt: _later),
          account('first', deletedAt: _later),
          account(
            'private',
            type: AccountType.fund,
            visibility: const AccountVisibility.private('m1'),
            deletedAt: _later,
          ),
        ],
      );
      expect(deletedAccounts(snapshot).map((account) => account.id), [
        'first',
        'private',
        'a',
        'b',
        'old',
      ]);
      expect(deletedAccounts(LedgerSnapshot()), isEmpty);
    });
  });

  group('restoreBlockerOf', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('N', deletedAt: _later),
        account('L'),
        account(
          'D',
          type: AccountType.debitCard,
          linkedAccountId: 'N',
          deletedAt: _earlier,
        ),
        account(
          'E',
          type: AccountType.debitCard,
          linkedAccountId: 'L',
          deletedAt: _earlier,
        ),
        account(
          'F',
          type: AccountType.debitCard,
          linkedAccountId: 'missing',
          deletedAt: _earlier,
        ),
      ],
    );

    test('a debit card whose bank is deleted waits for that bank', () {
      expect(restoreBlockerOf(snapshot, snapshot.account('D')!)?.id, 'N');
    });

    test('nothing blocks a card with a live or unknown bank, or a bank', () {
      expect(restoreBlockerOf(snapshot, snapshot.account('E')!), isNull);
      expect(restoreBlockerOf(snapshot, snapshot.account('F')!), isNull);
      expect(restoreBlockerOf(snapshot, snapshot.account('N')!), isNull);
    });
  });
}

extension on LedgerSnapshot {
  /// This snapshot with accounts [ids] deleted.
  LedgerSnapshot withDeleted(Set<String> ids) => LedgerSnapshot(
    accounts: [
      for (final account in accounts)
        account.copyWith(
          deletedAt: ids.contains(account.id) ? _later : account.deletedAt,
        ),
    ],
    transactions: transactions,
  );
}
