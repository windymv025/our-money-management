// The Đám tiệc choice of the reports (Story 15.3): "Tất cả" (the default),
// "Không tính Đám tiệc" and one event, kept for the session, with the scope
// note.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/budgets/budget_providers.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/reports/trend_providers.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';

final Finder _summary = find.byKey(const ValueKey('reports-summary'));
final Finder _note = find.byKey(const ValueKey('reports-event-note'));
final Finder _menu = find.byKey(const ValueKey('reports-more'));
final Finder _eventsItem = find.byKey(const ValueKey('reports-events'));

/// The expense of the matrix (392.000 ₫) linked to the wedding.
final Transaction _linkedExpense = (bookExpense as Expense).copyWith(
  eventId: 'ev-wedding',
);

/// The income of the matrix (5.000.000 ₫) linked to the other event.
final Transaction _linkedIncome = (bookIncome as Income).copyWith(
  eventId: 'ev-house',
);

TestLedger _ledger() => TestLedger(
  LedgerSnapshot(
    accounts: bookAccounts,
    categories: bookCategories,
    events: [
      event('ev-wedding', name: 'Cưới Hà'),
      event('ev-house', name: 'Tân gia'),
      event('ev-dead', name: 'Đã xoá', deletedAt: DateTime.utc(2026, 11)),
    ],
    budgets: [budget(bookFoodId, '2026-11')],
    transactions: [_linkedExpense, _linkedIncome, bookTransfer, bookFee],
  ),
);

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('vi'),
}) async {
  await pumpBook(
    tester,
    location: '/reports',
    ledger: _ledger(),
    households: FakeHouseholdRepository.owner(testHousehold(periodStartDay: 5)),
    size: tallCompactSize,
    locale: locale,
  );
  return ProviderScope.containerOf(tester.element(_summary));
}

SummaryStrip _strip(WidgetTester tester) =>
    tester.widget<SummaryStrip>(_summary);

Future<void> _choose(WidgetTester tester, String key) async {
  await tester.tap(_menu);
  await tester.pumpAndSettle();
  await tester.tap(_eventsItem);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('by default everything counts and there is no note', (
    tester,
  ) async {
    final container = await _pump(tester);

    expect(container.read(reportsSelectionProvider).eventScope, EventScope.all);
    expect(_strip(tester).income, 5000000);
    expect(_note, findsNothing);
    await tester.tap(_menu);
    await tester.pumpAndSettle();
    expect(
      find.text(vi.reportsEventScopeMenu(vi.reportsEventScopeAll)),
      findsOneWidget,
    );
  });

  testWidgets('"Không tính Đám tiệc": the strip drops the linked transactions '
      'and the note says how many', (tester) async {
    final container = await _pump(tester);

    await _choose(tester, 'reports-event-excluded');

    expect(
      container.read(reportsSelectionProvider).eventScope,
      EventScope.excluded,
    );
    expect(_strip(tester).income, 0);
    // What is left is the fee of the transfer, linked to no event.
    expect(_strip(tester).expense, 3300);
    expect(find.text(vi.reportsEventsLeftOutNote(2)), findsOneWidget);
  });

  testWidgets('one event: only its transactions count, the note names it', (
    tester,
  ) async {
    final container = await _pump(tester);

    await _choose(tester, 'reports-event-ev-wedding');

    expect(
      container.read(reportsSelectionProvider).eventScope,
      const EventScope.only('ev-wedding'),
    );
    expect(_strip(tester).expense, 392000);
    expect(_strip(tester).income, 0);
    expect(find.text(vi.reportsEventOnlyNote('Cưới Hà')), findsOneWidget);
  });

  testWidgets('the sheet lists the live events, checks the one chosen and '
      'brings "Tất cả" back', (tester) async {
    final container = await _pump(tester);
    await _choose(tester, 'reports-event-ev-house');

    await tester.tap(_menu);
    await tester.pumpAndSettle();
    expect(find.text(vi.reportsEventScopeMenu('Tân gia')), findsOneWidget);
    await tester.tap(_eventsItem);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('reports-event-ev-wedding')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('reports-event-ev-dead')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('reports-event-all')));
    await tester.pumpAndSettle();

    expect(container.read(reportsSelectionProvider).eventScope, EventScope.all);
    expect(_strip(tester).income, 5000000);
    expect(_note, findsNothing);
  });

  testWidgets('the choice is kept while the user leaves and comes back', (
    tester,
  ) async {
    final container = await _pump(tester);
    await _choose(tester, 'reports-event-excluded');

    container
        .read(reportsPrimaryProvider.notifier)
        .select(ReportsPrimaryTab.trend);
    await tester.pumpAndSettle();
    // The scope note shows on the other tabs too.
    expect(_note, findsOneWidget);
    container
        .read(reportsPrimaryProvider.notifier)
        .select(ReportsPrimaryTab.budget);
    await tester.pumpAndSettle();
    expect(_note, findsOneWidget);
    container
        .read(reportsPrimaryProvider.notifier)
        .select(ReportsPrimaryTab.report);
    await tester.pumpAndSettle();

    expect(
      container.read(reportsSelectionProvider).eventScope,
      EventScope.excluded,
    );
  });

  testWidgets('the trend, the budgets and the account, creator and fund '
      'breakdowns all follow the scope', (tester) async {
    final container = await _pump(tester);
    final notifier = container.read(reportsSelectionProvider.notifier);
    container
      ..listen(reportsViewProvider, (_, _) {})
      ..listen(trendViewProvider, (_, _) {})
      ..listen(budgetViewProvider, (_, _) {})
      ..listen(bookBudgetProgressProvider, (_, _) {});

    ({
      Object? account,
      Object? creator,
      Object? funds,
      Object? trend,
      Object? budget,
      Object? bookBudget,
    })
    read() {
      final view = container.read(reportsViewProvider)!;
      return (
        account: view.accountExpenseBreakdown,
        creator: view.creatorExpenseBreakdown,
        funds: view.funds,
        trend: container.read(trendViewProvider),
        budget: container.read(budgetViewProvider),
        bookBudget: container.read(bookBudgetProgressProvider),
      );
    }

    final all = read();
    notifier.setEventScope(EventScope.excluded);
    await tester.pumpAndSettle();
    final excluded = read();
    notifier.setEventScope(const EventScope.only('ev-wedding'));
    await tester.pumpAndSettle();
    final only = read();

    for (final other in [excluded, only]) {
      expect(other.account, isNot(all.account));
      expect(other.creator, isNot(all.creator));
      expect(other.trend, isNot(all.trend));
    }
    // The linked expense is the only spend of the budget: "only" keeps it.
    expect(excluded.budget, isNot(all.budget));
    expect(excluded.bookBudget, isNot(all.bookBudget));
    // Funds: the matrix has none, so only the others can be told apart.
    expect(excluded.account, isNot(only.account));
  });

  test('the choice keeps the rest and has a readable toString', () {
    const choice = ReportsChoice(eventScope: EventScope.excluded);

    expect(choice, const ReportsChoice(eventScope: EventScope.excluded));
    expect(choice, isNot(const ReportsChoice()));
    expect(choice.toString(), contains('excluded'));
  });

  testWidgets('English labels', (tester) async {
    await _pump(tester, locale: const Locale('en'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));

    await _choose(tester, 'reports-event-excluded');

    expect(find.text(en.reportsEventsLeftOutNote(2)), findsOneWidget);
    expect(find.text('Not counting 2 event transactions'), findsOneWidget);
  });
}
