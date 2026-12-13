import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/budgets/budget_progress.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/reports/period_trend.dart';
import 'package:our_money/domain/reports/report_breakdowns.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _from = CalendarDay(2026, 11, 1);
final CalendarDay _to = CalendarDay(2026, 11, 30);
final CalendarDay _day = CalendarDay(2026, 11, 15);

List<Transaction> _transactions({required bool linked}) => [
  income('salary', amount: vnd(10000000), occurredOn: _day),
  expense('food', amount: vnd(400000), occurredOn: _day),
  income(
    'gift',
    amount: vnd(3000000),
    occurredOn: _day,
    eventId: linked ? 'E1' : null,
  ),
  expense(
    'hall',
    amount: vnd(5000000),
    occurredOn: _day,
    eventId: linked ? 'E1' : null,
  ),
  expense(
    'band',
    amount: vnd(700000),
    occurredOn: _day,
    eventId: linked ? 'E2' : null,
  ),
];

LedgerSnapshot _ledger({required bool linked}) => LedgerSnapshot(
  accounts: [
    account('A', initialBalance: vnd(1000000)),
    account('B'),
  ],
  categories: [
    category('food'),
    category('salary', kind: CategoryKind.income),
  ],
  events: [event('E1'), event('E2')],
  transactions: _transactions(linked: linked),
);

({int income, int expense}) _totals(
  LedgerSnapshot snapshot, [
  EventScope scope = EventScope.all,
]) => incomeExpenseTotals(
  snapshot,
  from: _from,
  to: _to,
  mainCurrency: 'VND',
  eventScope: scope,
);

void main() {
  group('a transaction linked to an event counts like any other', () {
    test('balances, totals and the book days are the same with and without '
        'the link', () {
      final withLink = _ledger(linked: true);
      final without = _ledger(linked: false);

      expect(accountBalances(withLink), accountBalances(without));
      expect(_totals(withLink), _totals(without));
      expect(_totals(withLink), (income: 13000000, expense: 6100000));
      final days = bookDays(
        withLink,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
      );
      final plainDays = bookDays(
        without,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
      );
      expect(days.single.income, plainDays.single.income);
      expect(days.single.expense, plainDays.single.expense);
    });
  });

  group('EventScope', () {
    test("all keeps everything, excluded the unlinked, only one event's", () {
      final linked = expense('x', amount: vnd(1), eventId: 'E1');
      final other = expense('y', amount: vnd(1), eventId: 'E2');
      final plain = expense('z', amount: vnd(1));
      final move = transfer('t', amount: vnd(1));

      expect([linked, other, plain, move].map(EventScope.all.keeps), [
        true,
        true,
        true,
        true,
      ]);
      expect([linked, other, plain, move].map(EventScope.excluded.keeps), [
        false,
        false,
        true,
        true,
      ]);
      expect(
        [linked, other, plain, move].map(const EventScope.only('E1').keeps),
        [true, false, false, false],
      );
    });

    test('equality, flags and toString without a name', () {
      expect(EventScope.all.isAll, isTrue);
      expect(EventScope.excluded.isExcluded, isTrue);
      expect(const EventScope.only('E1').eventId, 'E1');
      expect(const EventScope.only('E1'), const EventScope.only('E1'));
      expect(const EventScope.only('E1'), isNot(const EventScope.only('E2')));
      expect(EventScope.all, isNot(EventScope.excluded));
      expect(const EventScope.only('E1').isAll, isFalse);
    });
  });

  group('the reports follow the scope', () {
    final snapshot = _ledger(linked: true);

    test('"Không tính Đám tiệc" drops every linked transaction', () {
      expect(_totals(snapshot, EventScope.excluded), (
        income: 10000000,
        expense: 400000,
      ));
    });

    test('one event keeps only its own', () {
      expect(_totals(snapshot, const EventScope.only('E1')), (
        income: 3000000,
        expense: 5000000,
      ));
      expect(_totals(snapshot, const EventScope.only('E2')), (
        income: 0,
        expense: 700000,
      ));
    });

    test('the category breakdown, the account and creator breakdowns and '
        'the fund flows follow it', () {
      final byCategory = categoryBreakdown(
        snapshot,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        kind: CategoryKind.expense,
        subcategories: false,
        eventScope: EventScope.excluded,
      );
      expect(byCategory.total, 400000);

      final byAccount = accountBreakdown(
        snapshot,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        kind: CategoryKind.expense,
        eventScope: const EventScope.only('E1'),
      );
      expect(byAccount.total, 5000000);

      final byCreator = creatorBreakdown(
        snapshot,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        kind: CategoryKind.income,
        eventScope: EventScope.excluded,
      );
      expect(byCreator.total, 10000000);
    });

    test('the trend and the budget spend follow it too', () {
      final points = periodTrend(
        snapshot,
        anchor: _day,
        startDay: 1,
        mainCurrency: 'VND',
        eventScope: EventScope.excluded,
        count: 1,
      );
      expect(points.single.expense, 400000);
      expect(points.single.income, 10000000);

      final progress = budgetProgress(
        snapshot,
        periodLabel: '2026-11',
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        eventScope: EventScope.excluded,
      );
      expect(progress.isEmpty, isTrue);
    });

    test('a transfer between funds stays under "Không tính Đám tiệc" and goes '
        'under one event', () {
      final withFund = LedgerSnapshot(
        accounts: [
          account('A'),
          account('F', type: AccountType.fund),
        ],
        transactions: [
          transfer(
            't',
            amount: vnd(100),
            from: owned('A'),
            to: owned('F'),
            occurredOn: _day,
          ),
        ],
      );

      List<FundFlow> flows(EventScope scope) => fundFlows(
        withFund,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        eventScope: scope,
      );

      expect(flows(EventScope.excluded).single.deposit, 100);
      expect(flows(const EventScope.only('E1')), isEmpty);
    });
  });

  group('eventTransactionCount', () {
    test('counts the linked transactions of the range that show', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A'),
          account('gone', deletedAt: DateTime.utc(2026, 11, 20)),
        ],
        events: [event('E1')],
        transactions: [
          income('a', amount: vnd(1), occurredOn: _day, eventId: 'E1'),
          expense('b', amount: vnd(1), occurredOn: _day, eventId: 'E1'),
          expense('plain', amount: vnd(1), occurredOn: _day),
          expense(
            'deleted',
            amount: vnd(1),
            occurredOn: _day,
            eventId: 'E1',
            deletedAt: DateTime.utc(2026, 11, 16),
          ),
          expense(
            'on-gone',
            amount: vnd(1),
            occurredOn: _day,
            eventId: 'E1',
            account: owned('gone'),
          ),
          expense(
            'outside',
            amount: vnd(1),
            occurredOn: CalendarDay(2026, 12, 1),
            eventId: 'E1',
          ),
        ],
      );

      expect(eventTransactionCount(snapshot, from: _from, to: _to), 2);
    });
  });

  group('BookFilter.eventIds', () {
    final snapshot = _ledger(linked: true);
    List<String> kept(BookFilter filter) => [
      for (final tx in snapshot.transactions)
        if (filter.matcher(snapshot)(tx)) tx.id,
    ];

    test('keeps the transactions of the events chosen', () {
      expect(kept(BookFilter(eventIds: const {'E1'})), ['gift', 'hall']);
      expect(kept(BookFilter(eventIds: const {'E1', 'E2'})), [
        'gift',
        'hall',
        'band',
      ]);
    });

    test('is "and" with another condition', () {
      final filter = BookFilter(
        eventIds: const {'E1'},
        kinds: const {TransactionKind.expense},
      );

      expect(kept(filter), ['hall']);
    });

    test('a transfer never matches', () {
      final withTransfer = LedgerSnapshot(
        accounts: [account('A'), account('B')],
        transactions: [transfer('t', amount: vnd(1))],
      );

      expect(
        BookFilter(eventIds: const {'E1'})
            .matcher(withTransfer)(withTransfer.transaction('t')!),
        isFalse,
      );
    });

    test('is a filter field: set, cleared, copied, compared', () {
      final filter = BookFilter(eventIds: const {'E1'});

      expect(filter.isSet(BookFilterField.events), isTrue);
      expect(filter.isActive, isTrue);
      expect(filter.hidesDayNotes, isTrue);
      expect(filter.without(BookFilterField.events).isActive, isFalse);
      expect(filter.copyWith(eventIds: {'E2'}).eventIds, {'E2'});
      expect(filter, BookFilter(eventIds: const {'E1'}));
      expect(filter, isNot(BookFilter(eventIds: const {'E2'})));
      expect(filter.toString(), contains('events: 1'));
      expect(filter.toString(), isNot(contains('E1')));
      expect(
        BookFilterField.values.indexOf(BookFilterField.events),
        BookFilterField.values.indexOf(BookFilterField.tags) + 1,
      );
    });
  });
}
