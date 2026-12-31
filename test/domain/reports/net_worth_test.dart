import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/net_worth.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _today = CalendarDay(2026, 11, 30);

List<NetWorthPoint> _trend(LedgerSnapshot snapshot, {int maxPeriods = 12}) =>
    netWorthTrend(
      snapshot,
      'VND',
      startDay: 1,
      today: _today,
      maxPeriods: maxPeriods,
    );

void main() {
  group('netWorthTrend', () {
    test('one point per period, oldest first, the last as of today', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A', initialBalance: vnd(1000000))],
        transactions: [
          income(
            '1',
            amount: vnd(500000),
            occurredOn: CalendarDay(2026, 9, 10),
          ),
          expense(
            '2',
            amount: vnd(200000),
            occurredOn: CalendarDay(2026, 10, 5),
          ),
          income(
            '3',
            amount: vnd(50000),
            occurredOn: CalendarDay(2026, 11, 20),
          ),
          // After today: not in the current point.
          income(
            '4',
            amount: vnd(9000000),
            occurredOn: CalendarDay(2026, 12, 2),
          ),
        ],
      );
      final points = _trend(snapshot);
      expect(points.map((p) => p.net), [1500000, 1300000, 1350000]);
      expect(points.first.period.start, DateTime.utc(2026, 9));
      expect(points.last.period.start, DateTime.utc(2026, 11));
    });

    test('a loan is debt: assets 10.000.000, debt 50.000.000', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(10000000)),
          account('L', type: AccountType.loan, initialBalance: vnd(-50000000)),
        ],
      );
      final point = _trend(snapshot).single;
      expect(point.assets, 10000000);
      expect(point.debt, 50000000);
      expect(point.net, -40000000);
    });

    test('card debt counts as debt, a debit card counts nothing', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(5000000)),
          account('C', type: AccountType.creditCard),
          account('D', type: AccountType.debitCard, linkedAccountId: 'A'),
        ],
        transactions: [
          expense('1', amount: vnd(700000), account: owned('C')),
          expense('2', amount: vnd(100000), account: owned('D')),
        ],
      );
      final point = _trend(snapshot).single;
      expect(point.assets, 4900000);
      expect(point.debt, 700000);
    });

    test('left out: Tính vào tổng off and deleted accounts', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(100)),
          account('B', initialBalance: vnd(200), includeInTotal: false),
          account('C', initialBalance: vnd(400), deletedAt: DateTime.utc(2026)),
          account('H', initialBalance: vnd(800), hidden: true),
        ],
      );
      expect(_trend(snapshot).single.net, 900);
    });

    test('no history gives one point', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A', initialBalance: vnd(100))],
      );
      expect(_trend(snapshot), hasLength(1));
    });

    test('at most maxPeriods, the latest ones', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A')],
        transactions: [
          income('1', amount: vnd(10), occurredOn: CalendarDay(2024, 1, 5)),
        ],
      );
      final points = _trend(snapshot);
      expect(points, hasLength(12));
      expect(points.last.period.start, DateTime.utc(2026, 11));
      expect(points.first.period.start, DateTime.utc(2025, 12));
      expect(_trend(snapshot, maxPeriods: 3), hasLength(3));
    });

    test(
      'a sub-currency amount converts at the saved rate, or is left out',
      () {
        final snapshot = LedgerSnapshot(
          accounts: [
            account('A', initialBalance: vnd(1000000)),
            account('U', initialBalance: usd(5000)),
          ],
          transactions: [
            income(
              '1',
              amount: usd(1000),
              account: owned('U'),
              fxToMain: '25000',
            ),
            expense('2', amount: usd(500), account: owned('U')),
          ],
        );
        // 10 USD at 25.000 = 250.000; the opening 50 USD and the expense
        // with no rate are left out.
        expect(_trend(snapshot).single.net, 1250000);
      },
    );

    test('an opening balance converts at the rate kept at creation', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(1000000)),
          account('U', initialBalance: usd(5000), initialFxToMain: '25000'),
        ],
      );
      // 1.000.000 + 50 USD at 25.000 = 1.250.000.
      expect(_trend(snapshot).single.net, 2250000);
    });

    test('a transfer converts its destination at toFxToMain', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(1000000)),
          account('U'),
        ],
        transactions: [
          transfer(
            'T',
            amount: vnd(500000),
            from: owned('A'),
            to: owned('U'),
            toAmount: usd(2000),
            toFxToMain: '25000',
          ),
        ],
      );
      final point = _trend(snapshot).single;
      expect(point.net, 1000000);
    });
  });

  group('netWorthByDay', () {
    test('the net worth at the end of each day, debts taken off', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(1000000)),
          account('L', type: AccountType.loan, initialBalance: vnd(-300000)),
          account('X', initialBalance: vnd(9000000), includeInTotal: false),
        ],
        transactions: [
          income(
            '1',
            amount: vnd(500000),
            occurredOn: CalendarDay(2026, 9, 10),
          ),
          expense(
            '2',
            amount: vnd(200000),
            occurredOn: CalendarDay(2026, 9, 12),
          ),
          transfer(
            'T',
            amount: vnd(100000),
            from: owned('A'),
            to: owned('L'),
            occurredOn: CalendarDay(2026, 9, 13),
          ),
        ],
      );
      expect(
        netWorthByDay(
          snapshot,
          'VND',
          days: [
            CalendarDay(2026, 9, 13),
            CalendarDay(2026, 9, 12),
            CalendarDay(2026, 9, 9),
            CalendarDay(2026, 9, 10),
          ],
        ),
        {
          CalendarDay(2026, 9, 9): 700000,
          CalendarDay(2026, 9, 10): 1200000,
          CalendarDay(2026, 9, 12): 1000000,
          CalendarDay(2026, 9, 13): 1000000,
        },
      );
    });

    test('is the last point of the chart on its day', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(1000000)),
          account('U'),
        ],
        transactions: [
          transfer(
            'T',
            amount: vnd(500000),
            from: owned('A'),
            to: owned('U'),
            toAmount: usd(2000),
            toFxToMain: '25000',
          ),
        ],
      );
      expect(
        netWorthByDay(snapshot, 'VND', days: [_today])[_today],
        _trend(snapshot).last.net,
      );
    });
  });
}
