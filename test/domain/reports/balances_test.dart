import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';

import '../../support/ledger_fixtures.dart';

final DateTime _deletedAt = DateTime.utc(2026, 11, 20);

void main() {
  group('accountBalances', () {
    test('initial balance plus income, minus expense, with refunds', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A', initialBalance: vnd(1000000))],
        transactions: [
          income('1', amount: vnd(500000)),
          expense('2', amount: vnd(200000)),
          expense('3', amount: vnd(-25000)),
        ],
      );
      expect(accountBalances(snapshot), {'A': vnd(1325000)});
    });

    test('a transfer with a fee', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(5000000)),
          account('B'),
        ],
        transactions: [
          transfer('T', amount: vnd(2000000)),
          fee('F', transferId: 'T', amount: vnd(3300)),
        ],
      );
      expect(accountBalances(snapshot), {
        'A': vnd(5000000 - 2003300),
        'B': vnd(2000000),
      });
    });

    test('deleting the transfer drops its fee too', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A'), account('B')],
        transactions: [
          transfer('T', amount: vnd(2000000), deletedAt: _deletedAt),
          fee('F', transferId: 'T', amount: vnd(3300)),
        ],
      );
      expect(accountBalances(snapshot), {'A': vnd(0), 'B': vnd(0)});
    });

    test('a transfer between currencies', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: usd(50000)),
          account('B', initialBalance: vnd(100000)),
        ],
        transactions: [
          transfer(
            'T',
            amount: usd(10000),
            toAmount: vnd(2500000),
            toFxToMain: '1',
          ),
        ],
      );
      expect(accountBalances(snapshot), {'A': usd(40000), 'B': vnd(2600000)});
    });

    test('a contribution in another currency is left out', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A', initialBalance: vnd(1000))],
        transactions: [
          income('1', amount: usd(500), fxToMain: '25000'),
          income('2', amount: vnd(10)),
        ],
      );
      expect(accountBalances(snapshot), {'A': vnd(1010)});
      expect(accountBalance(snapshot.account('A')!, snapshot), vnd(1010));
    });

    test('a debit card spends from its linked bank account', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('N', initialBalance: vnd(1000000)),
          account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
        ],
        transactions: [expense('1', amount: vnd(50000), account: owned('D'))],
      );
      expect(accountBalances(snapshot), {'N': vnd(950000), 'D': vnd(0)});
    });

    test('a deleted account: its own entries leave, transfers stay', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(100), deletedAt: _deletedAt),
          account('B', initialBalance: vnd(100)),
        ],
        transactions: [
          income('1', amount: vnd(1000)),
          transfer('T', amount: vnd(40)),
        ],
      );
      expect(accountBalances(snapshot), {'A': vnd(60), 'B': vnd(140)});
    });

    test('hidden and not-in-total accounts still have a balance', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', hidden: true),
          account('B', includeInTotal: false),
        ],
        transactions: [
          income('1', amount: vnd(70)),
          transfer('T', amount: vnd(20)),
        ],
      );
      expect(accountBalances(snapshot), {'A': vnd(50), 'B': vnd(20)});
    });

    test('a transfer to the private fund of another member', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A', initialBalance: vnd(500000))],
        transactions: [
          transfer(
            'T',
            amount: vnd(300000),
            to: const AccountRef.privateFundOf('m2'),
          ),
        ],
      );
      expect(accountBalances(snapshot), {'A': vnd(200000)});
    });
  });

  group('accountBalance', () {
    test('matches accountBalances for each account', () {
      final accounts = [
        account('A', initialBalance: vnd(5000000)),
        account('B'),
        account('N', initialBalance: vnd(1000000)),
        account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
      ];
      final snapshot = LedgerSnapshot(
        accounts: accounts,
        transactions: [
          transfer('T', amount: vnd(2000000)),
          fee('F', transferId: 'T', amount: vnd(3300)),
          expense('1', amount: vnd(50000), account: owned('D')),
          income('2', amount: vnd(-1000), account: owned('B')),
        ],
      );
      final all = accountBalances(snapshot);
      for (final account in accounts) {
        expect(
          accountBalance(account, snapshot),
          all[account.id],
          reason: account.id,
        );
      }
      expect(all['B'], vnd(1999000));
    });
  });
}
