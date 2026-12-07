import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/carry_over.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _december = CalendarDay(2026, 12, 1);

int? _into(LedgerSnapshot snapshot, [CalendarDay? start]) => carryOverInto(
  snapshot,
  periodStart: start ?? _december,
  mainCurrency: 'VND',
);

void main() {
  test('no transaction before the period: nothing to carry, no row', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense('now', amount: vnd(1000), occurredOn: CalendarDay(2026, 12, 3)),
      ],
    );
    expect(_into(snapshot), isNull);
    expect(_into(LedgerSnapshot()), isNull);
  });

  test('adds up every earlier period, so it holds what they carried', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        income(
          'a',
          amount: vnd(10000000),
          occurredOn: CalendarDay(2026, 10, 5),
        ),
        expense(
          'b',
          amount: vnd(4000000),
          occurredOn: CalendarDay(2026, 10, 9),
        ),
        expense(
          'c',
          amount: vnd(1500000),
          occurredOn: CalendarDay(2026, 11, 2),
        ),
        income('d', amount: vnd(500000), occurredOn: CalendarDay(2026, 11, 30)),
        expense('e', amount: vnd(999), occurredOn: _december),
      ],
    );
    expect(_into(snapshot), 5000000);
    expect(_into(snapshot, CalendarDay(2026, 11, 1)), 6000000);
    expect(_into(snapshot, CalendarDay(2026, 10, 1)), isNull);
  });

  test('can be negative, and is 0 once the chain started', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense('a', amount: vnd(300000), occurredOn: CalendarDay(2026, 11, 2)),
        expense(
          'zero-start',
          amount: vnd(0),
          occurredOn: CalendarDay(2026, 5, 2),
        ),
      ],
    );
    expect(_into(snapshot), -300000);
    expect(_into(snapshot, CalendarDay(2026, 6, 1)), 0);
  });

  test('follows the totals: transfers out, fee in, deleted ones out', () {
    final day = CalendarDay(2026, 11, 15);
    final snapshot = LedgerSnapshot(
      accounts: [account('A'), account('B')],
      transactions: [
        income('salary', amount: vnd(1000000), occurredOn: day),
        transfer('t', amount: vnd(200000), occurredOn: day),
        fee('t-fee', transferId: 't', amount: vnd(3000)),
        expense(
          'deleted',
          amount: vnd(50000),
          occurredOn: day,
          deletedAt: DateTime.utc(2026, 11, 16),
        ),
      ],
    );
    expect(_into(snapshot), 997000);
  });
}
