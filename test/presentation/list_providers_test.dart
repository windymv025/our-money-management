import 'package:flutter/widgets.dart' show Key, ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/budgets/budget_providers.dart';
import 'package:our_money/presentation/recurring/recurring_providers.dart';
import 'package:our_money/presentation/templates/templates_providers.dart';

import '../support/ledger_fixtures.dart';

/// The ledger the providers under test read, changed by the tests.
class _Ledger extends Notifier<LedgerSnapshot> {
  @override
  LedgerSnapshot build() => LedgerSnapshot();

  // ignore: use_setters_to_change_properties, a test helper
  void set(LedgerSnapshot snapshot) => state = snapshot;
}

final _ledgerProvider = NotifierProvider<_Ledger, LedgerSnapshot>(_Ledger.new);

ProviderContainer _container(LedgerSnapshot first) {
  final container = ProviderContainer(
    overrides: [
      bookSnapshotProvider.overrideWith((ref) => ref.watch(_ledgerProvider)),
      appTodayProvider.overrideWithValue(CalendarDay(2026, 11, 24)),
    ],
  );
  addTearDown(container.dispose);
  container.read(_ledgerProvider.notifier).set(first);
  return container;
}

void _set(ProviderContainer container, LedgerSnapshot snapshot) =>
    container.read(_ledgerProvider.notifier).set(snapshot);

void main() {
  group('recurringRulesProvider', () {
    test('lists the live rules in the order of S32', () {
      final container = _container(
        LedgerSnapshot(
          recurringRules: [
            recurringRule('b', startOn: CalendarDay(2026, 2, 1)),
            recurringRule('a', startOn: CalendarDay(2026, 1, 1)),
            recurringRule('gone', deletedAt: fixedMoment),
          ],
        ),
      );
      final ids = [
        for (final rule in container.read(recurringRulesProvider).items)
          rule.id,
      ];
      expect(ids, ['a', 'b']);
    });

    test('a change elsewhere in the ledger notifies nobody', () {
      final rules = [recurringRule('a')];
      final container = _container(LedgerSnapshot(recurringRules: rules));
      var rulesCalls = 0;
      var upcomingCalls = 0;
      container
        ..listen(recurringRulesProvider, (_, _) => rulesCalls++)
        ..listen(upcomingRecurringProvider, (_, _) => upcomingCalls++);

      // A transaction of another day than any occurrence, a new account name.
      _set(
        container,
        LedgerSnapshot(
          recurringRules: rules,
          accounts: [account('wallet')],
          transactions: [
            expense(
              'unrelated',
              amount: vnd(5000),
              occurredOn: CalendarDay(2026, 11, 20),
            ),
          ],
        ),
      );
      expect(container.read(recurringRulesProvider).items, hasLength(1));
      container.read(upcomingRecurringProvider);
      expect(rulesCalls, 0);
      expect(upcomingCalls, 0);

      // A new rule does notify both.
      _set(
        container,
        LedgerSnapshot(recurringRules: [...rules, recurringRule('b')]),
      );
      expect(container.read(recurringRulesProvider).items, hasLength(2));
      container.read(upcomingRecurringProvider);
      expect(rulesCalls, 1);
      expect(upcomingCalls, 1);
    });
  });

  group('upcomingRecurringProvider', () {
    test('lists the coming days of the live rules', () {
      final container = _container(
        LedgerSnapshot(recurringRules: [recurringRule('a')]),
      );
      final upcoming = container.read(upcomingRecurringProvider).items;
      expect(upcoming, hasLength(3));
      expect(upcoming.first.day, CalendarDay(2026, 12, 5));
    });
  });

  group('templateListProvider', () {
    test('lists the live templates and ignores other ledger changes', () {
      final templates = [
        template('a', sortOrder: 1),
        template('b'),
        template('gone', deletedAt: fixedMoment),
      ];
      final container = _container(LedgerSnapshot(templates: templates));
      expect(
        [
          for (final item in container.read(templateListProvider).items)
            item.id,
        ],
        ['b', 'a'],
      );
      var calls = 0;
      container.listen(templateListProvider, (_, _) => calls++);

      _set(
        container,
        LedgerSnapshot(
          templates: templates,
          transactions: [expense('t', amount: vnd(1000))],
        ),
      );
      container.read(templateListProvider);
      expect(calls, 0);

      _set(container, LedgerSnapshot(templates: [...templates, template('c')]));
      container.read(templateListProvider);
      expect(calls, 1);
    });
  });

  group('budgetCategoryNamesProvider', () {
    test('names the categories; only a rename notifies', () {
      final food = category('food', name: 'Ăn uống');
      final container = _container(LedgerSnapshot(categories: [food]));
      expect(
        container.read(budgetCategoryNamesProvider).nameOf('food'),
        'Ăn uống',
      );
      expect(container.read(budgetCategoryNamesProvider).nameOf('x'), '');
      var calls = 0;
      container.listen(budgetCategoryNamesProvider, (_, _) => calls++);

      _set(
        container,
        LedgerSnapshot(
          categories: [food],
          transactions: [expense('t', amount: vnd(1000))],
        ),
      );
      container.read(budgetCategoryNamesProvider);
      expect(calls, 0);

      _set(
        container,
        LedgerSnapshot(categories: [category('food', name: 'Chợ')]),
      );
      container.read(budgetCategoryNamesProvider);
      expect(calls, 1);
      expect(container.read(budgetCategoryNamesProvider).nameOf('food'), 'Chợ');
    });
  });

  group('ledgerNamesProvider', () {
    test('a transaction does not notify; a rename of an account or a '
        'category does', () {
      final wallet = account('wallet', name: 'Ví');
      final food = category('food', name: 'Ăn uống');
      final container = _container(
        LedgerSnapshot(accounts: [wallet], categories: [food]),
      );
      var calls = 0;
      container
        ..read(ledgerNamesProvider)
        ..listen(ledgerNamesProvider, (_, _) => calls++);

      _set(
        container,
        LedgerSnapshot(
          accounts: [wallet],
          categories: [food],
          transactions: [expense('t', amount: vnd(1000))],
        ),
      );
      container.read(ledgerNamesProvider);
      expect(calls, 0);

      _set(
        container,
        LedgerSnapshot(
          accounts: [account('wallet', name: 'Ví tiền')],
          categories: [food],
        ),
      );
      container.read(ledgerNamesProvider);
      expect(calls, 1);

      _set(
        container,
        LedgerSnapshot(
          accounts: [account('wallet', name: 'Ví tiền')],
          categories: [category('food', name: 'Chợ')],
        ),
      );
      container.read(ledgerNamesProvider);
      expect(calls, 2);
    });
  });

  group('bookRowIndexOfKey', () {
    test('finds the place of a key in one step and follows rows moving', () {
      const keyA = ValueKey<String>('a');
      const keyB = ValueKey<String>('b');
      final idByKey = <Key, String>{keyA: 'tx-a', keyB: 'tx-b'};

      expect(bookRowIndexOfKey(keyA, idByKey, {'tx-a': 0, 'tx-b': 1}), 0);
      // A row came in above: both moved down.
      expect(
        bookRowIndexOfKey(keyB, idByKey, {'tx-new': 0, 'tx-a': 1, 'tx-b': 2}),
        2,
      );
      // The row of "a" is gone; an unknown key is not a row's.
      expect(bookRowIndexOfKey(keyA, idByKey, {'tx-b': 0}), isNull);
      expect(
        bookRowIndexOfKey(const ValueKey('other'), idByKey, {'tx-a': 0}),
        isNull,
      );
    });
  });
}
