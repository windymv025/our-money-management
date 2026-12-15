// The Chi phí tab of S49 (Story 15.3): Thu and Chi of the event, the days of
// its transactions, the planned costs not recorded yet, the buttons that open
// S11 for those who may record, and the privacy of what the member cannot see.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/transaction_row.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/events/wedding';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

Finder _tab(String id) => find.byKey(ValueKey('event-tab-$id'));

/// The wedding "Cưới Hà" with the planned costs "Tiệc" (category "Tiệc",
/// 30.000.000 ₫), "Hoa" (category "Hoa", 2.000.000 ₫) and "Lì xì" (no
/// category, 1.000.000 ₫).
Event _wedding() => event(
  'wedding',
  name: 'Cưới Hà',
  budget: const Money(50000000, 'VND'),
  budgetItems: const [
    EventBudgetItem(
      id: 'b1',
      label: 'Tiệc',
      amount: Money(30000000, 'VND'),
      categoryId: 'hall',
    ),
    EventBudgetItem(
      id: 'b2',
      label: 'Hoa',
      amount: Money(2000000, 'VND'),
      categoryId: 'flowers',
    ),
    EventBudgetItem(id: 'b3', label: 'Lì xì', amount: Money(1000000, 'VND')),
  ],
);

MemoryLedgerServer _seeded({
  bool withTransactions = true,
  bool withBudget = true,
}) {
  final server = MemoryLedgerServer();
  seedAccount(server, account('A', name: 'Ví', type: AccountType.cash));
  seedAccount(
    server,
    account('gone', name: 'Cũ', deletedAt: DateTime.utc(2026, 11)),
  );
  seedCategory(server, category('hall', name: 'Tiệc'));
  seedCategory(server, category('flowers', name: 'Hoa'));
  seedCategory(server, category('food', name: 'Ăn uống'));
  seedCategory(
    server,
    category('gift', name: 'Mừng cưới', kind: CategoryKind.income),
  );
  seedEvent(
    server,
    withBudget ? _wedding() : event('wedding', name: 'Cưới Hà'),
  );
  seedEvent(server, event('other', name: 'Sinh nhật'));
  if (withTransactions) {
    seedTransaction(
      server,
      expense(
        'hall-paid',
        amount: vnd(28000000),
        categoryId: 'hall',
        eventId: 'wedding',
        note: 'Nhà hàng',
        occurredOn: CalendarDay(2026, 11, 20),
      ),
    );
    seedTransaction(
      server,
      income(
        'gift-in',
        amount: vnd(5000000),
        categoryId: 'gift',
        eventId: 'wedding',
        occurredOn: CalendarDay(2026, 11, 22),
      ),
    );
    seedTransaction(
      server,
      expense(
        'elsewhere',
        amount: vnd(100000),
        eventId: 'other',
        occurredOn: CalendarDay(2026, 11, 22),
      ),
    );
    seedTransaction(
      server,
      expense(
        'plain',
        amount: vnd(70000),
        occurredOn: CalendarDay(2026, 11, 22),
      ),
    );
    seedTransaction(
      server,
      expense(
        'on-gone',
        amount: vnd(900000),
        eventId: 'wedding',
        account: owned('gone'),
        occurredOn: CalendarDay(2026, 11, 21),
      ),
    );
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
}) async {
  final router = await pumpShell(
    tester,
    location: _path,
    size: size,
    textScale: textScale,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    ledger: MemoryLedgerBackend(server),
  );
  await tester.tap(_tab('costs'));
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('Thu, Chi and the days of the linked transactions only', (
    tester,
  ) async {
    await _pump(tester, _seeded());

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('event-costs-income')),
        matching: find.textContaining('5.000.000'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('event-costs-spent')),
        matching: find.textContaining('28.000.000'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('event-costs-row-hall-paid')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('event-costs-row-gift-in')),
      findsOneWidget,
    );
    // Another event's, an unlinked one and one on a deleted account stay out.
    for (final id in ['elsewhere', 'plain', 'on-gone']) {
      expect(find.byKey(ValueKey('event-costs-row-$id')), findsNothing);
    }
    expect(find.byType(TransactionRow), findsNWidgets(2));
    // Days, newest first.
    expect(
      tester
          .getTopLeft(
            find.byKey(const ValueKey('event-costs-group-2026-11-22')),
          )
          .dy,
      lessThan(
        tester
            .getTopLeft(
              find.byKey(const ValueKey('event-costs-group-2026-11-20')),
            )
            .dy,
      ),
    );
    // The row of the book, with its note.
    expect(find.text('Nhà hàng'), findsOneWidget);
  });

  testWidgets('the planned costs without an expense are dimmed rows with '
      '"Ghi vào sổ"; one with an expense of its category is not', (
    tester,
  ) async {
    await _pump(tester, _seeded());

    expect(find.text(_vi.eventsCostsPlannedHeading), findsOneWidget);
    // "Tiệc" has an expense (its category "Tiệc" holds 28.000.000).
    expect(find.byKey(const ValueKey('event-planned-b1')), findsNothing);
    expect(find.byKey(const ValueKey('event-planned-b2')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-planned-b3')), findsOneWidget);
    expect(find.text('Hoa'), findsOneWidget);
    expect(
      find.text(_vi.eventsCostsPlannedRow(_money(2000000))),
      findsOneWidget,
    );
    expect(
      find.text(_vi.eventsCostsPlannedRow(_money(1000000))),
      findsOneWidget,
    );
    expect(find.text(_vi.eventsCostsRecordPlanned), findsNWidgets(2));
  });

  testWidgets('"Ghi vào sổ" opens S11 on the expense tab with the name, the '
      'category, the amount and the event', (tester) async {
    final router = await _pump(tester, _seeded());

    await tester.ensureVisible(
      find.byKey(const ValueKey('event-planned-record-b2')),
    );
    await tester.tap(find.byKey(const ValueKey('event-planned-record-b2')));
    await tester.pumpAndSettle();

    final uri = router.state.uri;
    expect(uri.path, '/transaction/new/expense');
    expect(uri.queryParameters, {
      'event': 'wedding',
      'eventCategory': 'flowers',
      'eventNote': 'Hoa',
      'eventAmount': '2000000',
    });
    expect(find.text(_vi.recordEventNamed('Cưới Hà')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('record-form-note')))
          .controller!
          .text,
      'Hoa',
    );
  });

  testWidgets('"Ghi khoản chi" opens S11 with the event chosen', (
    tester,
  ) async {
    final router = await _pump(tester, _seeded());

    await tester.ensureVisible(find.byKey(const ValueKey('event-costs-add')));
    await tester.tap(find.byKey(const ValueKey('event-costs-add')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/transaction/new/expense');
    expect(router.state.uri.queryParameters, {'event': 'wedding'});
  });

  testWidgets('a viewer sees the costs but neither button', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.viewer);

    expect(find.byKey(const ValueKey('event-costs-add')), findsNothing);
    expect(find.text(_vi.eventsCostsRecordPlanned), findsNothing);
    expect(find.byType(TransactionRow), findsNWidgets(2));
    expect(find.byKey(const ValueKey('event-planned-b2')), findsOneWidget);
  });

  testWidgets('nothing at all is an empty state with "Ghi khoản chi"', (
    tester,
  ) async {
    await _pump(tester, _seeded(withTransactions: false, withBudget: false));

    expect(find.byKey(const ValueKey('event-costs-empty')), findsOneWidget);
    expect(find.text(_vi.eventsCostsEmptyTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('event-costs-add')), findsOneWidget);
  });

  testWidgets('an empty state for a viewer has no button', (tester) async {
    await _pump(
      tester,
      _seeded(withTransactions: false, withBudget: false),
      role: HouseholdRole.viewer,
    );

    expect(find.byKey(const ValueKey('event-costs-empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-costs-add')), findsNothing);
  });

  testWidgets('works on an expanded window', (tester) async {
    await _pump(tester, _seeded(), size: expandedSize);

    expect(find.byType(TransactionRow), findsNWidgets(2));
    expect(find.byKey(const ValueKey('event-planned-b2')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('works at 200% text', (tester) async {
    await _pump(tester, _seeded(), textScale: 2);
    expect(tester.takeException(), isNull);

    // The days are built lazily: scroll to the last one.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('event-costs-row-hall-paid')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the transaction row of the costs has the event chip', (
    tester,
  ) async {
    await _pump(tester, _seeded());

    expect(find.byKey(const ValueKey('event-chip-wedding')), findsNWidgets(2));
  });

  testWidgets('S49 Chi phí compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_costs_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S49 Chi phí expanded light golden', (tester) async {
    await _pump(tester, _seeded(), size: expandedSize);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_costs_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
