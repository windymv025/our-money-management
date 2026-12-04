import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/reports/report_breakdowns.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _from = CalendarDay(2026, 11, 5);
final CalendarDay _to = CalendarDay(2026, 12, 4);
final CalendarDay _day = CalendarDay(2026, 11, 24);

/// The accounts of the matrix, in this order: "Ví", "Techcombank",
/// "MoMo".
final List<Account> _accounts = [
  account('wallet', name: 'Ví', type: AccountType.cash),
  account('bank', name: 'Techcombank', sortOrder: 1),
  account('momo', name: 'MoMo', type: AccountType.eWallet, sortOrder: 2),
];

/// The matrix day: 392.000 "Đi chợ" on "Ví" by Lan, 5.000.000 "Lương" on
/// "Techcombank" by Minh, a transfer of 2.000.000 Techcombank → MoMo and
/// its fee of 3.300 on Techcombank, by Minh.
List<Transaction> _matrix() => [
  expense(
    'chi',
    amount: vnd(392000),
    categoryId: 'market',
    account: owned('wallet'),
    occurredOn: _day,
    createdBy: 'uid-lan',
  ),
  income(
    'thu',
    amount: vnd(5000000),
    account: owned('bank'),
    occurredOn: _day,
    createdBy: 'uid-minh',
  ),
  transfer(
    'ck',
    amount: vnd(2000000),
    from: owned('bank'),
    to: owned('momo'),
    occurredOn: _day,
    createdBy: 'uid-minh',
  ),
  expense(
    'ck-fee',
    amount: vnd(3300),
    categoryId: 'fee',
    account: owned('bank'),
    origin: TransactionOrigin.fee,
    feeOf: 'ck',
    occurredOn: _day,
    createdBy: 'uid-minh',
  ),
];

LedgerSnapshot _ledger(
  List<Transaction> transactions, {
  List<Account> extraAccounts = const [],
}) => LedgerSnapshot(
  accounts: [..._accounts, ...extraAccounts],
  transactions: transactions,
);

ReportBreakdown _byAccount(
  LedgerSnapshot snapshot, {
  CategoryKind kind = CategoryKind.expense,
  bool excludeAdjustments = false,
}) => accountBreakdown(
  snapshot,
  from: _from,
  to: _to,
  mainCurrency: 'VND',
  kind: kind,
  excludeAdjustments: excludeAdjustments,
);

ReportBreakdown _byCreator(
  LedgerSnapshot snapshot, {
  CategoryKind kind = CategoryKind.expense,
  bool excludeAdjustments = false,
}) => creatorBreakdown(
  snapshot,
  from: _from,
  to: _to,
  mainCurrency: 'VND',
  kind: kind,
  excludeAdjustments: excludeAdjustments,
);

List<FundFlow> _funds(
  LedgerSnapshot snapshot, {
  bool excludeAdjustments = false,
}) => fundFlows(
  snapshot,
  from: _from,
  to: _to,
  mainCurrency: 'VND',
  excludeAdjustments: excludeAdjustments,
);

List<(String, int, int?)> _rows(ReportBreakdown breakdown) => [
  for (final row in breakdown.rows) (row.id, row.amount, row.percent),
];

/// An expense of [amount] ₫ on [accountId] on the matrix day, by
/// [createdBy].
Transaction _expenseOn(
  String id,
  String accountId,
  int amount, {
  String createdBy = 'uid-minh',
  TransactionOrigin origin = TransactionOrigin.normal,
}) => expense(
  id,
  amount: vnd(amount),
  account: owned(accountId),
  occurredOn: _day,
  createdBy: createdBy,
  origin: origin,
);

void main() {
  group('accountBreakdown', () {
    test('Chi: Ví 392.000 (99%), Techcombank 3.300 (1%), the fee on the '
        'source; they add up to the expense; MoMo has no row', () {
      final snapshot = _ledger(_matrix());
      final breakdown = _byAccount(snapshot);

      expect(_rows(breakdown), [('wallet', 392000, 99), ('bank', 3300, 1)]);
      expect(breakdown.total, 395300);
      expect(
        breakdown.total,
        incomeExpenseTotals(
          snapshot,
          from: _from,
          to: _to,
          mainCurrency: 'VND',
        ).expense,
      );
      expect(breakdown.largest?.id, 'wallet');
      expect(breakdown.kind, CategoryKind.expense);
    });

    test('Thu: Techcombank 5.000.000, 100%', () {
      expect(_rows(_byAccount(_ledger(_matrix()), kind: CategoryKind.income)), [
        ('bank', 5000000, 100),
      ]);
    });

    test('an unknown account has a row; a deleted one none; one left out of '
        'the totals and a hidden one still count', () {
      final snapshot = _ledger(
        [
          ..._matrix(),
          _expenseOn('lost', 'acc-lost', 1000),
          _expenseOn('gone', 'acc-gone', 2000),
          _expenseOn('off', 'acc-off', 3000),
          _expenseOn('hidden', 'acc-hidden', 4000),
        ],
        extraAccounts: [
          account('acc-gone', deletedAt: fixedMoment),
          account('acc-off', includeInTotal: false),
          account('acc-hidden', hidden: true),
        ],
      );
      final ids = [for (final row in _byAccount(snapshot).rows) row.id];

      expect(ids, containsAll(['acc-lost', 'acc-off', 'acc-hidden']));
      expect(ids, isNot(contains('acc-gone')));
      expect(
        _byAccount(snapshot).total,
        incomeExpenseTotals(
          snapshot,
          from: _from,
          to: _to,
          mainCurrency: 'VND',
        ).expense,
      );
    });

    test('a row adding up to 0 or less stays, without a percent; ties go in '
        'the order of the accounts', () {
      final snapshot = _ledger([
        _expenseOn('a', 'momo', 1000),
        _expenseOn('b', 'wallet', 1000),
        _expenseOn('c', 'bank', 500),
        _expenseOn('d', 'bank', -500),
      ]);

      expect(_rows(_byAccount(snapshot)), [
        ('wallet', 1000, 50),
        ('momo', 1000, 50),
        ('bank', 0, null),
      ]);
    });

    test('colours by account, never by rank: the order of the accounts, '
        'then the deleted ones, then unknown IDs; from the 9th, hatched', () {
      final extra = [
        for (var i = 0; i < 7; i++) account('extra-$i', sortOrder: i + 10),
      ];
      final snapshot = _ledger(
        [
          for (final item in [..._accounts, ...extra])
            _expenseOn('on-${item.id}', item.id, 100),
          _expenseOn('lost', 'acc-lost', 100),
        ],
        extraAccounts: [
          ...extra,
          account('gone', deletedAt: fixedMoment),
        ],
      );
      final slots = accountChartSlots(snapshot, ['acc-lost']);

      expect(slots.keys.toList(), [
        'wallet',
        'bank',
        'momo',
        for (var i = 0; i < 7; i++) 'extra-$i',
        'gone',
        'acc-lost',
      ]);
      expect(slots['wallet'], const ChartSlot(0));
      expect(slots['extra-4'], const ChartSlot(7));
      expect(slots['extra-5'], const ChartSlot(0, hatched: true));
      expect(slots['acc-lost'], const ChartSlot(3, hatched: true));
      final breakdown = _byAccount(snapshot);
      for (final row in breakdown.rows) {
        expect(row.slot, slots[row.id], reason: row.id);
      }
      // Another range, other amounts: the same colours.
      final alone = _byAccount(_ledger([_expenseOn('x', 'momo', 9)]));
      expect(alone.rows.single.slot, const ChartSlot(2));
    });

    test('a private fund side (no valid ledger has one) is a row of its own, '
        'so nothing is left out', () {
      final snapshot = _ledger([
        Transaction.expense(
          id: 'pf',
          amount: vnd(700),
          occurredOn: _day,
          occurredAt: fixedMoment,
          account: const AccountRef.privateFundOf('m-2'),
          categoryId: 'food',
          createdBy: 'uid-minh',
          createdAt: fixedMoment,
          updatedBy: 'uid-minh',
          editedAt: fixedMoment,
        ),
      ]);

      expect(_rows(_byAccount(snapshot)), [('pf:m-2', 700, 100)]);
    });
  });

  group('creatorBreakdown', () {
    test('Chi: Lan 392.000 (99%), Minh 3.300 (1%); Thu: Minh 5.000.000', () {
      final snapshot = _ledger(_matrix());

      expect(_rows(_byCreator(snapshot)), [
        ('uid-lan', 392000, 99),
        ('uid-minh', 3300, 1),
      ]);
      expect(_rows(_byCreator(snapshot, kind: CategoryKind.income)), [
        ('uid-minh', 5000000, 100),
      ]);
    });

    test('a member who left, one whose account is gone and one without a '
        'name: a row each, by uid when the amounts tie', () {
      final snapshot = _ledger([
        _expenseOn('a', 'wallet', 100, createdBy: 'uid-viewer'),
        _expenseOn('b', 'wallet', 100, createdBy: 'uid-left'),
        _expenseOn('c', 'wallet', 100, createdBy: 'uid-gone'),
      ]);

      expect(
        [for (final row in _byCreator(snapshot).rows) row.id],
        ['uid-gone', 'uid-left', 'uid-viewer'],
      );
    });

    test('colours by uid over every income and expense of the snapshot', () {
      final snapshot = _ledger([
        ..._matrix(),
        // Outside the range, and deleted: still a colour of its own.
        expense(
          'old',
          amount: vnd(1),
          account: owned('wallet'),
          occurredOn: CalendarDay(2025, 1, 1),
          createdBy: 'uid-aa',
        ),
        _expenseOn(
          'del',
          'wallet',
          1,
          createdBy: 'uid-bb',
        ).copyWith(deletedAt: fixedMoment),
      ]);
      final slots = creatorChartSlots(snapshot, const []);

      expect(slots, {
        'uid-aa': const ChartSlot(0),
        'uid-bb': const ChartSlot(1),
        'uid-lan': const ChartSlot(2),
        'uid-minh': const ChartSlot(3),
      });
      expect(_byCreator(snapshot).rows.first.slot, const ChartSlot(2));
    });

    test('9 creators: the 9th hatched chart-1', () {
      final snapshot = _ledger([
        for (var i = 1; i <= 9; i++)
          _expenseOn('e$i', 'wallet', 100, createdBy: 'uid-$i'),
      ]);
      final slots = {
        for (final row in _byCreator(snapshot).rows) row.id: row.slot,
      };

      expect(slots['uid-8'], const ChartSlot(7));
      expect(slots['uid-9'], const ChartSlot(0, hatched: true));
    });
  });

  group('fundFlows', () {
    final house = account('house', name: 'Quỹ nhà', type: AccountType.fund);

    test('Quỹ nhà: Thu 0, Chi 200.000, Nạp vào 1.000.000, Rút ra 300.000; '
        'no other row; the card does not change with deposits', () {
      final snapshot = _ledger(
        [
          ..._matrix(),
          transfer(
            'in',
            amount: vnd(1000000),
            from: owned('bank'),
            to: owned('house'),
            occurredOn: _day,
          ),
          _expenseOn('spend', 'house', 200000),
          transfer(
            'out',
            amount: vnd(300000),
            from: owned('house'),
            to: owned('momo'),
            occurredOn: _day,
          ),
        ],
        extraAccounts: [house],
      );

      expect(_funds(snapshot), [
        const FundFlow(
          accountId: 'house',
          expense: 200000,
          deposit: 1000000,
          withdrawal: 300000,
        ),
      ]);
      expect(
        incomeExpenseTotals(
          snapshot,
          from: _from,
          to: _to,
          mainCurrency: 'VND',
        ),
        (income: 5000000, expense: 595300),
      );
    });

    test('a fund in USD: 250.000 ₫ in as 10 USD, 4 USD out at 25000; a '
        'transfer without a rate is left out', () {
      final usdFund = account(
        'usd-fund',
        name: 'Quỹ USD',
        type: AccountType.fund,
        initialBalance: usd(0),
      );
      final snapshot = _ledger(
        [
          transfer(
            'in',
            amount: vnd(250000),
            from: owned('bank'),
            to: owned('usd-fund'),
            toAmount: usd(1000),
            toFxToMain: '25000',
            occurredOn: _day,
          ),
          (transfer(
            'out',
            amount: usd(400),
            from: owned('usd-fund'),
            to: owned('wallet'),
            toAmount: vnd(100000),
            occurredOn: _day,
          ) as Transfer).copyWith(fxToMain: '25000'),
          transfer(
            'no-rate',
            amount: usd(500),
            from: owned('usd-fund'),
            to: owned('wallet'),
            occurredOn: _day,
          ),
        ],
        extraAccounts: [usdFund],
      );

      expect(_funds(snapshot), [
        const FundFlow(
          accountId: 'usd-fund',
          deposit: 250000,
          withdrawal: 100000,
        ),
      ]);
    });

    test('a transfer between two funds: withdrawal of the source, deposit '
        'of the destination; funds keep the order of the accounts', () {
      final other = account(
        'other',
        name: 'Quỹ du lịch',
        type: AccountType.fund,
        sortOrder: 5,
      );
      final snapshot = _ledger(
        [
          transfer(
            'move',
            amount: vnd(70000),
            from: owned('other'),
            to: owned('house'),
            occurredOn: _day,
          ),
        ],
        extraAccounts: [other, house],
      );

      expect(_funds(snapshot), [
        const FundFlow(accountId: 'house', deposit: 70000),
        const FundFlow(accountId: 'other', withdrawal: 70000),
      ]);
    });

    test('only funds: no row for other accounts, a deleted fund, a fund '
        'without transactions in the range; an archived fund and the '
        "reader's own private fund have theirs", () {
      final snapshot = _ledger(
        [
          ..._matrix(),
          _expenseOn('on-gone', 'gone-fund', 100),
          transfer(
            'to-gone',
            amount: vnd(100),
            from: owned('bank'),
            to: owned('gone-fund'),
            occurredOn: _day,
          ),
          _expenseOn('on-archived', 'archived', 100),
          income(
            'on-mine',
            amount: vnd(40),
            account: owned('mine'),
            occurredOn: _day,
          ),
          expense(
            'old',
            amount: vnd(9),
            account: owned('idle'),
            occurredOn: CalendarDay(2025, 1, 1),
          ),
        ],
        extraAccounts: [
          account('gone-fund', type: AccountType.fund, deletedAt: fixedMoment),
          account('archived', type: AccountType.fund, hidden: true),
          account(
            'mine',
            type: AccountType.fund,
            visibility: const AccountVisibility.private('m-1'),
          ),
          account('idle', type: AccountType.fund),
        ],
      );

      expect(
        [for (final flow in _funds(snapshot)) flow.accountId],
        ['archived', 'mine'],
      );
      expect(_funds(snapshot).last.income, 40);
    });

    test('a fund whose figures add up to 0 keeps its row; a deleted '
        'transfer adds nothing', () {
      final snapshot = _ledger(
        [
          _expenseOn('a', 'house', 500),
          _expenseOn('b', 'house', -500),
          transfer(
            'deleted',
            amount: vnd(900),
            from: owned('bank'),
            to: owned('house'),
            occurredOn: _day,
            deletedAt: fixedMoment,
          ),
        ],
        extraAccounts: [house],
      );

      expect(_funds(snapshot), [const FundFlow(accountId: 'house')]);
    });

    test('no funds: no rows', () {
      expect(_funds(_ledger(_matrix())), isEmpty);
    });
  });

  group('excludeAdjustments', () {
    final adjustment = income(
      'adjust',
      amount: vnd(50000),
      account: owned('wallet'),
      occurredOn: _day,
      createdBy: 'uid-minh',
      origin: TransactionOrigin.adjustment,
    );

    test('Thu 50.000 adjustment on Ví by Minh: counted by default, left '
        'out when asked; the rows always add up to the totals', () {
      final snapshot = _ledger([..._matrix(), adjustment]);

      expect(_rows(_byAccount(snapshot, kind: CategoryKind.income)), [
        ('bank', 5000000, 99),
        ('wallet', 50000, 1),
      ]);
      expect(
        _rows(
          _byAccount(
            snapshot,
            kind: CategoryKind.income,
            excludeAdjustments: true,
          ),
        ),
        [('bank', 5000000, 100)],
      );
      for (final exclude in [false, true]) {
        final totals = incomeExpenseTotals(
          snapshot,
          from: _from,
          to: _to,
          mainCurrency: 'VND',
          excludeAdjustments: exclude,
        );
        for (final kind in CategoryKind.values) {
          final expected = kind == CategoryKind.income
              ? totals.income
              : totals.expense;
          expect(
            _byAccount(snapshot, kind: kind, excludeAdjustments: exclude).total,
            expected,
            reason: 'account, $kind, $exclude',
          );
          expect(
            _byCreator(snapshot, kind: kind, excludeAdjustments: exclude).total,
            expected,
            reason: 'creator, $kind, $exclude',
          );
        }
      }
      expect(
        _byCreator(
          snapshot,
          kind: CategoryKind.income,
          excludeAdjustments: true,
        ).total,
        5000000,
      );
    });

    test('a fund: its adjustments leave Thu/Chi, never Nạp vào/Rút ra', () {
      final house = account('house', type: AccountType.fund);
      final snapshot = _ledger(
        [
          _expenseOn(
            'fix',
            'house',
            30000,
            origin: TransactionOrigin.adjustment,
          ),
          transfer(
            'in',
            amount: vnd(1000),
            from: owned('bank'),
            to: owned('house'),
            occurredOn: _day,
            origin: TransactionOrigin.adjustment,
          ),
        ],
        extraAccounts: [house],
      );

      expect(_funds(snapshot), [
        const FundFlow(accountId: 'house', expense: 30000, deposit: 1000),
      ]);
      expect(_funds(snapshot, excludeAdjustments: true), [
        const FundFlow(accountId: 'house', deposit: 1000),
      ]);
    });
  });

  test('no amount or name in toString; equal values are equal', () {
    final snapshot = _ledger(_matrix());
    final breakdown = _byAccount(snapshot);
    const flow = FundFlow(accountId: 'house', deposit: 1234567);

    expect(breakdown.toString(), isNot(contains('392')));
    expect(breakdown.rows.first.toString(), isNot(contains('392')));
    expect(flow.toString(), isNot(contains('1234567')));
    expect(_byAccount(snapshot), _byAccount(_ledger(_matrix())));
    expect(
      _byAccount(snapshot).hashCode,
      _byAccount(_ledger(_matrix())).hashCode,
    );
    expect(_byAccount(snapshot), isNot(_byCreator(snapshot)));
    expect(flow, const FundFlow(accountId: 'house', deposit: 1234567));
    expect(flow, isNot(const FundFlow(accountId: 'house', deposit: 1)));
  });
}
