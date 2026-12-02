import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final DateTime _deletedAt = DateTime.utc(2026, 11, 20);

Map<AccountRef, Money> _contribution(
  Transaction transaction, {
  List<Account> accounts = const [],
  List<Transaction> others = const [],
}) => balanceContribution(
  transaction,
  LedgerSnapshot(accounts: accounts, transactions: [transaction, ...others]),
);

LedgerVisibility _visibility(
  Transaction transaction, {
  List<Account> accounts = const [],
  List<Transaction> others = const [],
}) => ledgerVisibility(
  transaction,
  LedgerSnapshot(accounts: accounts, transactions: [transaction, ...others]),
);

void main() {
  group('LedgerSnapshot', () {
    test('looks up accounts and transactions by ID', () {
      final a = account('A');
      final t = income('1', amount: vnd(1));
      final snapshot = LedgerSnapshot(accounts: [a], transactions: [t]);
      expect(snapshot.account('A'), a);
      expect(snapshot.account('B'), isNull);
      expect(snapshot.transaction('1'), t);
      expect(snapshot.transaction('2'), isNull);
      expect(snapshot.accounts, [a]);
      expect(snapshot.transactions, [t]);
    });

    test('keeps the last entry of an ID', () {
      final first = income('1', amount: vnd(1));
      final second = income('1', amount: vnd(2));
      final snapshot = LedgerSnapshot(transactions: [first, second]);
      expect(snapshot.transactions, [second]);
    });

    test('looks up account groups by ID, deleted ones too (Story 3.4)', () {
      final g = accountGroup('G');
      final deleted = accountGroup('D', deletedAt: fixedMoment);
      final snapshot = LedgerSnapshot(accountGroups: [g, deleted]);
      expect(snapshot.accountGroup('G'), g);
      expect(snapshot.accountGroup('D'), deleted);
      expect(snapshot.accountGroup('X'), isNull);
      expect(snapshot.accountGroups, [g, deleted]);
    });
  });

  test('an expense paid with a debit card lowers the balance of its linked '
      'bank account and keeps the card as its account (Story 3.4)', () {
    final spent = expense('1', amount: vnd(200000), account: owned('D'));
    final snapshot = LedgerSnapshot(
      accounts: [
        account('N', name: 'Techcombank', initialBalance: vnd(1000000)),
        account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
      ],
      transactions: [spent],
    );
    expect(ledgerVisibility(spent, snapshot), LedgerVisibility.shown);
    expect((snapshot.transaction('1')! as Expense).account, owned('D'));
    expect(balanceContribution(spent, snapshot), {owned('N'): vnd(-200000)});
    expect(accountBalances(snapshot), {'N': vnd(800000), 'D': vnd(0)});
  });

  group('ledgerVisibility', () {
    test('a live transaction on live accounts is shown', () {
      expect(_visibility(income('1', amount: vnd(1))), LedgerVisibility.shown);
      expect(LedgerVisibility.shown.isShown, isTrue);
      expect(LedgerVisibility.deleted.isShown, isFalse);
      expect(LedgerVisibility.accountDeleted.isShown, isFalse);
    });

    test('a deleted transaction is deleted', () {
      for (final transaction in [
        income('1', amount: vnd(1), deletedAt: _deletedAt),
        expense('2', amount: vnd(1), deletedAt: _deletedAt),
        transfer('3', amount: vnd(1), deletedAt: _deletedAt),
      ]) {
        expect(
          _visibility(
            transaction,
            accounts: [account('A', deletedAt: _deletedAt)],
          ),
          LedgerVisibility.deleted,
          reason: transaction.id,
        );
      }
    });

    test('income and expense of a deleted account are hidden', () {
      final accounts = [account('A', deletedAt: _deletedAt)];
      expect(
        _visibility(income('1', amount: vnd(1)), accounts: accounts),
        LedgerVisibility.accountDeleted,
      );
      expect(
        _visibility(expense('2', amount: vnd(1)), accounts: accounts),
        LedgerVisibility.accountDeleted,
      );
    });

    test('a transfer with one live side is shown', () {
      final deletedSource = [account('A', deletedAt: _deletedAt), account('B')];
      final deletedDestination = [
        account('A'),
        account('B', deletedAt: _deletedAt),
      ];
      expect(
        _visibility(transfer('1', amount: vnd(1)), accounts: deletedSource),
        LedgerVisibility.shown,
      );
      expect(
        _visibility(
          transfer('1', amount: vnd(1)),
          accounts: deletedDestination,
        ),
        LedgerVisibility.shown,
      );
    });

    test('a transfer between two deleted accounts is hidden', () {
      expect(
        _visibility(
          transfer('1', amount: vnd(1)),
          accounts: [
            account('A', deletedAt: _deletedAt),
            account('B', deletedAt: _deletedAt),
          ],
        ),
        LedgerVisibility.accountDeleted,
      );
    });

    test('the fee of a deleted transfer is deleted', () {
      final parent = transfer('T', amount: vnd(2000000), deletedAt: _deletedAt);
      expect(
        _visibility(
          fee('F', transferId: 'T', amount: vnd(3300)),
          others: [parent],
        ),
        LedgerVisibility.deleted,
      );
    });

    test('the fee of a live or unknown transfer is shown', () {
      final parent = transfer('T', amount: vnd(2000000));
      final feeOfT = fee('F', transferId: 'T', amount: vnd(3300));
      expect(_visibility(feeOfT, others: [parent]), LedgerVisibility.shown);
      expect(_visibility(feeOfT), LedgerVisibility.shown);
    });

    test('an account the snapshot does not have counts as in use', () {
      expect(
        _visibility(income('1', amount: vnd(1), account: owned('missing'))),
        LedgerVisibility.shown,
      );
    });

    test('hidden and not-in-total accounts change nothing', () {
      final accounts = [
        account('A', hidden: true, includeInTotal: false),
        account('B'),
      ];
      expect(
        _visibility(income('1', amount: vnd(1)), accounts: accounts),
        LedgerVisibility.shown,
      );
    });

    test('a private fund side counts as in use', () {
      expect(
        _visibility(
          transfer(
            '1',
            amount: vnd(1),
            to: const AccountRef.privateFundOf('m2'),
          ),
          accounts: [account('A', deletedAt: _deletedAt)],
        ),
        LedgerVisibility.shown,
      );
    });
  });

  group('balanceContribution', () {
    test('income adds and expense subtracts', () {
      expect(_contribution(income('1', amount: vnd(5000))), {
        owned('A'): vnd(5000),
      });
      expect(_contribution(expense('2', amount: vnd(5000))), {
        owned('A'): vnd(-5000),
      });
    });

    test('a negative expense adds to the account', () {
      expect(_contribution(expense('1', amount: vnd(-25000))), {
        owned('A'): vnd(25000),
      });
      expect(_contribution(income('2', amount: vnd(-25000))), {
        owned('A'): vnd(-25000),
      });
    });

    test('a transfer moves money from the source to the destination', () {
      expect(_contribution(transfer('T', amount: vnd(2000000))), {
        owned('A'): vnd(-2000000),
        owned('B'): vnd(2000000),
      });
    });

    test('a transfer fee is a separate expense of the source', () {
      final parent = transfer('T', amount: vnd(2000000));
      expect(
        _contribution(
          fee('F', transferId: 'T', amount: vnd(3300)),
          others: [parent],
        ),
        {owned('A'): vnd(-3300)},
      );
    });

    test('a transfer to another currency gives the destination amount', () {
      expect(
        _contribution(
          transfer(
            'T',
            amount: usd(10000),
            from: owned('A'),
            to: owned('B'),
            toAmount: vnd(2500000),
            toFxToMain: '1',
          ),
        ),
        {owned('A'): usd(-10000), owned('B'): vnd(2500000)},
      );
    });

    test('a hidden transaction contributes nothing', () {
      final deleted = [account('A', deletedAt: _deletedAt)];
      expect(
        _contribution(income('1', amount: vnd(1)), accounts: deleted),
        isEmpty,
      );
      expect(
        _contribution(income('2', amount: vnd(1), deletedAt: _deletedAt)),
        isEmpty,
      );
      expect(
        _contribution(
          transfer('3', amount: vnd(1)),
          accounts: [
            account('A', deletedAt: _deletedAt),
            account('B', deletedAt: _deletedAt),
          ],
        ),
        isEmpty,
      );
      expect(
        _contribution(
          fee('F', transferId: 'T', amount: vnd(3300)),
          others: [transfer('T', amount: vnd(1), deletedAt: _deletedAt)],
        ),
        isEmpty,
      );
    });

    test('a transfer from a deleted account still credits the live side', () {
      expect(
        _contribution(
          transfer('T', amount: vnd(500)),
          accounts: [
            account('A', deletedAt: _deletedAt),
            account('B'),
          ],
        ),
        {owned('A'): vnd(-500), owned('B'): vnd(500)},
      );
    });

    test('a debit card counts on its linked account', () {
      final accounts = [
        account('N'),
        account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
      ];
      expect(
        _contribution(
          expense('1', amount: vnd(50000), account: owned('D')),
          accounts: accounts,
        ),
        {owned('N'): vnd(-50000)},
      );
      expect(
        _contribution(
          income('2', amount: vnd(10000), account: owned('D')),
          accounts: accounts,
        ),
        {owned('N'): vnd(10000)},
      );
    });

    test('only a debit card is redirected to its linked account', () {
      expect(
        _contribution(
          expense('1', amount: vnd(50000), account: owned('X')),
          accounts: [
            account('N'),
            account('X', linkedAccountId: 'N'),
          ],
        ),
        {owned('X'): vnd(-50000)},
      );
    });

    test('two sides on the same key add up', () {
      expect(
        _contribution(
          transfer('T', amount: vnd(700), from: owned('D'), to: owned('N')),
          accounts: [
            account('N'),
            account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
          ],
        ),
        {owned('N'): vnd(0)},
      );
    });

    test('two sides on the same key keep the account currency', () {
      expect(
        _contribution(
          transfer(
            'T',
            amount: usd(100),
            from: owned('D'),
            to: owned('N'),
            toAmount: vnd(2500000),
            toFxToMain: '1',
          ),
          accounts: [
            account('N'),
            account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
          ],
        ),
        {owned('N'): vnd(2500000)},
      );
    });

    test('a hidden account still counts', () {
      expect(
        _contribution(
          income('1', amount: vnd(100)),
          accounts: [account('A', hidden: true)],
        ),
        {owned('A'): vnd(100)},
      );
    });

    test('a transfer to the private fund of another member', () {
      const fund = AccountRef.privateFundOf('m2');
      expect(_contribution(transfer('T', amount: vnd(300000), to: fund)), {
        owned('A'): vnd(-300000),
        fund: vnd(300000),
      });
    });
  });
}
