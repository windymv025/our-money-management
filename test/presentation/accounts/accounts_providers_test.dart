import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account_layout.dart' as layout;
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/balances.dart' as pure;
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/reports/net_worth.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';

/// A container over [ledger] with a household whose clock is [testNow].
ProviderContainer _container(TestLedger ledger) {
  final container = ProviderContainer(
    overrides: [
      ledger.override,
      currentHouseholdProvider.overrideWith(
        (_) => Stream.value(testHousehold()),
      ),
      appClockProvider.overrideWithValue(() => testNow),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Reads [provider] once, after the streams it depends on delivered.
Future<T> _settled<T>(
  ProviderContainer container,
  ProviderListenable<T> provider,
) async {
  final subscription = container.listen(provider, (_, _) {});
  addTearDown(subscription.close);
  await pumpEventQueue();
  return subscription.read();
}

/// How many times [provider] told its listeners, counting from now.
({List<T> values, void Function() close}) _count<T>(
  ProviderContainer container,
  ProviderListenable<T> provider,
) {
  final values = <T>[];
  final subscription = container.listen(
    provider,
    (_, next) => values.add(next),
  );
  addTearDown(subscription.close);
  return (values: values, close: subscription.close);
}

LedgerSnapshot _with(Transaction replaced) => bookLedger([
  for (final item in [bookExpense, bookIncome, bookTransfer, bookFee])
    if (item.id == replaced.id) replaced else item,
]);

Transaction _note(Transaction transaction, String note) =>
    transaction.copyWith(note: note);

Transaction _amount(Transaction transaction, int minor) =>
    transaction.copyWith(amount: Money(minor, transaction.amount.currency));

void main() {
  test('AccountBalanceTable hashes equal tables alike in any key order', () {
    final a = AccountBalanceTable(const {
      'a': Money(1, 'VND'),
      'b': Money(2, 'VND'),
    });
    final b = AccountBalanceTable(const {
      'b': Money(2, 'VND'),
      'a': Money(1, 'VND'),
    });
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });
  group('accountLayoutProvider', () {
    test('is the layout of the pure function', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      final value = await _settled(container, accountLayoutProvider);
      expect(value, layout.accountLayout(ledger.current!.snapshot, 'VND'));
    });

    test('an edited note tells nobody; an edited amount tells once', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      await _settled(container, accountLayoutProvider);
      final told = _count(container, accountLayoutProvider);

      ledger.emit(_with(_note(bookExpense, 'Chợ Tết')));
      await pumpEventQueue();
      expect(told.values, isEmpty);

      ledger.emit(_with(_amount(bookExpense, 400000)));
      await pumpEventQueue();
      expect(told.values, hasLength(1));
    });
  });

  group('accountBalancesProvider', () {
    test('has the balance of every account', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      final value = await _settled(container, accountBalancesProvider);
      expect(value.byAccountId, pure.accountBalances(ledger.current!.snapshot));
    });

    test('an edited note tells nobody; an edited amount tells once', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      await _settled(container, accountBalancesProvider);
      final told = _count(container, accountBalancesProvider);

      ledger.emit(_with(_note(bookExpense, 'Chợ Tết')));
      await pumpEventQueue();
      expect(told.values, isEmpty);

      ledger.emit(_with(_amount(bookExpense, 400000)));
      await pumpEventQueue();
      expect(told.values, hasLength(1));
    });
  });

  group('homePeriodTotalsProvider', () {
    test('is the income and expense of the current period', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      final value = await _settled(container, homePeriodTotalsProvider);
      final period = currentPeriod(startDay: 1, today: testNow);
      expect(
        value,
        incomeExpenseTotals(
          ledger.current!.snapshot,
          from: CalendarDay(
            period.start.year,
            period.start.month,
            period.start.day,
          ),
          to: CalendarDay(period.end.year, period.end.month, period.end.day),
          mainCurrency: 'VND',
        ),
      );
      expect(value.income, 5000000);
    });

    test('a note tells nobody, an amount once, a transaction outside the '
        'period nobody', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      await _settled(container, homePeriodTotalsProvider);
      final told = _count(container, homePeriodTotalsProvider);

      ledger.emit(_with(_note(bookExpense, 'Chợ Tết')));
      await pumpEventQueue();
      expect(told.values, isEmpty);

      ledger.emit(_with(_amount(bookExpense, 400000)));
      await pumpEventQueue();
      expect(told.values, hasLength(1));

      final old = bookExpenseAt('tx-old', CalendarDay(2026, 9, 3), 10);
      ledger.emit(
        bookLedger([
          bookIncome,
          bookTransfer,
          bookFee,
          _amount(bookExpense, 400000),
          old,
        ]),
      );
      await pumpEventQueue();
      expect(told.values, hasLength(1));
    });
  });

  group('netWorthSeriesProvider', () {
    test('is the trend of the pure function', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      final value = await _settled(container, netWorthSeriesProvider);
      expect(
        value!.points,
        netWorthTrend(
          ledger.current!.snapshot,
          'VND',
          startDay: 1,
          today: CalendarDay.localDateOf(testNow),
        ),
      );
    });

    test('a note tells nobody; an amount tells once', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      await _settled(container, netWorthSeriesProvider);
      final told = _count(container, netWorthSeriesProvider);

      ledger.emit(_with(_note(bookExpense, 'Chợ Tết')));
      await pumpEventQueue();
      expect(told.values, isEmpty);

      ledger.emit(_with(_amount(bookExpense, 400000)));
      await pumpEventQueue();
      expect(told.values, hasLength(1));
    });
  });

  group('the table of groups in use and the deleted count', () {
    test('a note tells nobody', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      expect(
        (await _settled(container, accountGroupsInUseProvider)).ids,
        isEmpty,
      );
      expect(await _settled(container, deletedAccountCountProvider), 0);
      final groups = _count(container, accountGroupsInUseProvider);
      final deleted = _count(container, deletedAccountCountProvider);

      ledger.emit(_with(_note(bookExpense, 'Chợ Tết')));
      await pumpEventQueue();
      expect(groups.values, isEmpty);
      expect(deleted.values, isEmpty);
    });
  });

  group('the account detail views (S26)', () {
    final range = DayRange(CalendarDay(2026, 11, 1), CalendarDay(2026, 11, 30));

    test('are the views of the pure functions', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      final snapshot = ledger.current!.snapshot;
      final wallet = snapshot.account(bookWalletId)!;
      final today = CalendarDay.localDateOf(testNow);

      expect(
        await _settled(container, accountDaysViewProvider(bookWalletId, range)),
        accountDays(snapshot, wallet, range: range),
      );
      expect(
        await _settled(
          container,
          accountMonthsViewProvider(bookWalletId, 2026, 1, today),
        ),
        accountMonths(snapshot, wallet, year: 2026, startDay: 1, today: today),
      );
      expect(
        await _settled(
          container,
          accountYearsViewProvider(bookWalletId, 1, today),
        ),
        accountYears(snapshot, wallet, startDay: 1, today: today),
      );
    });

    test('are null for an account that is not there', () async {
      final container = _container(TestLedger(bookLedger()));
      expect(
        await _settled(container, accountDaysViewProvider('nope', range)),
        isNull,
      );
    });

    test('a transaction of another account tells nobody', () async {
      final ledger = TestLedger(bookLedger());
      final container = _container(ledger);
      await _settled(container, accountDaysViewProvider(bookWalletId, range));
      final told = _count(
        container,
        accountDaysViewProvider(bookWalletId, range),
      );

      // The income lands on "Techcombank", not on "Ví".
      ledger.emit(_with(_amount(bookIncome, 6000000)));
      await pumpEventQueue();
      expect(told.values, isEmpty);

      ledger.emit(_with(_amount(bookExpense, 400000)));
      await pumpEventQueue();
      expect(told.values, hasLength(1));
    });
  });
}
