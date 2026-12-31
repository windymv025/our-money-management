import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/reports/net_worth.dart';

import '../../support/ledger_fixtures.dart';

const _code = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';

GoldType _type(String price) => GoldType(
  code: _code,
  label: 'SJC',
  unit: GoldUnit.chi,
  fxToMain: price,
  visibility: const GoldTypeVisibility.shared(),
);

Account _goldAccount({
  String id = 'G',
  int quantity = 1000,
  bool includeInTotal = true,
  AccountVisibility visibility = const AccountVisibility.shared(),
  AccountType type = AccountType.gold,
  DateTime? deletedAt,
}) => account(
  id,
  type: type,
  initialBalance: Money(quantity, _code),
  includeInTotal: includeInTotal,
  visibility: visibility,
  deletedAt: deletedAt,
);

void main() {
  group('accountLayout with gold', () {
    test('values gold at the price of the type', () {
      // 10 chi + 2.5 chi bought = 12.5 chi at 7,000,000 VND.
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(1000000)),
          _goldAccount(),
        ],
        transactions: [
          income('1', amount: const Money(250, _code), account: owned('G')),
        ],
      );
      final layout = accountLayout(
        snapshot,
        'VND',
        goldTypes: {_code: _type('7000000')},
      );
      expect(layout.total, vnd(1000000 + 87500000));
      expect(layout.unpricedGold, isEmpty);
    });

    test('a changed price changes the value, not the balance', () {
      final snapshot = LedgerSnapshot(accounts: [_goldAccount()]);
      final low = accountLayout(
        snapshot,
        'VND',
        goldTypes: {_code: _type('1000000')},
      );
      final high = accountLayout(
        snapshot,
        'VND',
        goldTypes: {_code: _type('2000000')},
      );
      expect(low.total, vnd(10000000));
      expect(high.total, vnd(20000000));
      expect(accountBalances(snapshot)['G'], const Money(1000, _code));
    });

    test('a gold account with no price is left out and reported', () {
      final snapshot = LedgerSnapshot(accounts: [_goldAccount()]);
      final layout = accountLayout(snapshot, 'VND');
      expect(layout.total, vnd(0));
      expect(layout.unpricedGold, [_code]);
    });

    test('"Tính vào tổng" off and a hidden account follow the usual rules', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          _goldAccount(id: 'off', includeInTotal: false),
          _goldAccount(id: 'on', quantity: 100),
        ],
      );
      final layout = accountLayout(
        snapshot,
        'VND',
        goldTypes: {_code: _type('1000000')},
      );
      expect(layout.total, vnd(1000000));
    });

    test('a private gold fund counts when the snapshot has it', () {
      final fund = _goldAccount(
        id: 'F',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('m1'),
      );
      final layout = accountLayout(
        LedgerSnapshot(accounts: [fund]),
        'VND',
        goldTypes: {_code: _type('1000000')},
      );
      expect(layout.total, vnd(10000000));
    });

    test('two viewers: the holder of a private gold fund counts it, the '
        'owner of the household has no such account in the snapshot', () {
      final fund = _goldAccount(
        id: 'F',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('lan'),
      );
      final shared = _goldAccount(id: 'S', quantity: 100);
      final types = {_code: _type('1000000')};
      // Lan's device reads her zone; the owner's snapshot has the shared
      // book only.
      final lan = accountLayout(
        LedgerSnapshot(accounts: [shared, fund]),
        'VND',
        goldTypes: types,
      );
      final owner = accountLayout(
        LedgerSnapshot(accounts: [shared]),
        'VND',
        goldTypes: types,
      );
      expect(lan.total, vnd(11000000));
      expect(owner.total, vnd(1000000));
      final ownerNames = [
        for (final section in owner.sections)
          for (final entry in section.entries) entry.account.id,
      ];
      expect(ownerNames, isNot(contains('F')));
    });

    test('ISO accounts in another currency stay out of the total', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('U', initialBalance: usd(100))],
      );
      expect(accountLayout(snapshot, 'VND').total, vnd(0));
    });
  });

  group('netWorthTrend with gold', () {
    final today = CalendarDay(2026, 11, 30);

    test('values the quantity at the price of today at every point', () {
      final snapshot = LedgerSnapshot(
        accounts: [_goldAccount()],
        transactions: [
          // Bought in October at a rate that is not used for the value.
          income(
            '1',
            amount: const Money(500, _code),
            account: owned('G'),
            occurredOn: CalendarDay(2026, 10, 5),
            fxToMain: '1',
          ),
        ],
      );
      final points = netWorthTrend(
        snapshot,
        'VND',
        startDay: 1,
        today: today,
        goldTypes: {_code: _type('1000000')},
      );
      // October: 15 chi; November the same, both at 1,000,000 per chi.
      expect(points.map((p) => p.net), [15000000, 15000000]);
    });

    test('a gold type with no price counts nothing', () {
      final snapshot = LedgerSnapshot(accounts: [_goldAccount()]);
      final points = netWorthTrend(snapshot, 'VND', startDay: 1, today: today);
      expect(points.single.net, 0);
    });

    test('the net worth by day counts gold at the price of today too', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A', initialBalance: vnd(1000000)),
          _goldAccount(),
        ],
        transactions: [
          income(
            '1',
            amount: const Money(500, _code),
            account: owned('G'),
            occurredOn: CalendarDay(2026, 11, 5),
            fxToMain: '1',
          ),
        ],
      );
      expect(
        netWorthByDay(
          snapshot,
          'VND',
          days: [CalendarDay(2026, 11, 5), CalendarDay(2026, 11, 4)],
          goldTypes: {_code: _type('1000000')},
        ),
        {
          CalendarDay(2026, 11, 4): 11000000,
          CalendarDay(2026, 11, 5): 16000000,
        },
      );
    });
  });
}
