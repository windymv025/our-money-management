// The Overview tab of S49 (Story 15.5): event-summary with a signed Tổng, the
// strip that reconciles the guest list with the book, the three chart frames
// and Tổng on the event card of S48.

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
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_summary.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/events/event_overview.dart';
import 'package:our_money/presentation/events/events_providers.dart'
    show EventTotalsView;
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

const String _path = '/household/events/wedding';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);
final AppLocalizations _en = lookupAppLocalizations(const Locale('en'));

Event _wedding({Money? budget = const Money(50000000, 'VND')}) => event(
  'wedding',
  name: 'Cưới Hà',
  budget: budget,
  budgetItems: budget == null
      ? const []
      : const [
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
        ],
);

/// A wedding with Thu 250.000.000 ₫ (category "Mừng cưới"), Chi 38.000.000 ₫
/// ("Tiệc" 28.000.000, "Ăn uống" 10.000.000) and guests: [cash] by cash,
/// [transfer] by transfer, 20.000.000 without a way.
MemoryLedgerServer _seeded({
  int? cash = 100000000,
  int? transfer = 300000000,
  int incomeMinor = 250000000,
  bool transactions = true,
  Money? budget = const Money(50000000, 'VND'),
}) {
  final server = MemoryLedgerServer();
  seedAccount(server, account('A', name: 'Ví', type: AccountType.cash));
  seedCategory(server, category('hall', name: 'Tiệc'));
  seedCategory(server, category('flowers', name: 'Hoa'));
  seedCategory(server, category('food', name: 'Ăn uống'));
  seedCategory(
    server,
    category('gift', name: 'Mừng cưới', kind: CategoryKind.income),
  );
  seedCategory(
    server,
    category('red', name: 'Lì xì', kind: CategoryKind.income),
  );
  seedEvent(server, _wedding(budget: budget));
  if (transactions) {
    seedTransaction(
      server,
      expense(
        'hall-paid',
        amount: vnd(28000000),
        categoryId: 'hall',
        eventId: 'wedding',
      ),
    );
    seedTransaction(
      server,
      expense('food-paid', amount: vnd(10000000), eventId: 'wedding'),
    );
    seedTransaction(
      server,
      income(
        'gift-in',
        amount: vnd(incomeMinor),
        categoryId: 'gift',
        eventId: 'wedding',
      ),
    );
  }
  void guest(
    String id,
    String relation,
    int? gift, {
    GiftVia? via,
    GuestAttendance attendance = GuestAttendance.yes,
    int companions = 0,
  }) {
    if (gift == null) return;
    seedEventGuest(
      server,
      eventGuest(
        id,
        eventId: 'wedding',
        name: 'Khách $id',
        relation: relation,
        gift: vnd(gift),
        giftVia: via,
        attendance: attendance,
        companions: companions,
      ),
    );
  }

  guest('g1', 'Họ hàng', cash, via: GiftVia.cash, companions: 1);
  guest('g2', 'Bạn bè', transfer, via: GiftVia.transfer);
  guest('g3', 'Họ hàng', 20000000, attendance: GuestAttendance.unknown);
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  String location = _path,
  Brightness brightness = Brightness.light,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  brightness: brightness,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
);

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _show(WidgetTester tester, String key) async {
  await tester.scrollUntilVisible(
    _key(key),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  Scrollable.ensureVisible(tester.element(_key(key)), alignment: 0.5);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Thu, Chi, signed Tổng, budget, gift money, guests, attendees '
      'and the private-fund note', (tester) async {
    await _pump(tester, _seeded());

    expect(_key('event-summary'), findsOneWidget);
    expect(find.text('+250.000.000 ₫'), findsOneWidget);
    expect(find.text('−38.000.000 ₫'), findsOneWidget);
    expect(find.text('+212.000.000 ₫'), findsOneWidget);
    expect(find.text(_vi.eventsSummaryIncome), findsOneWidget);
    expect(find.text(_vi.eventsSummarySpent), findsOneWidget);
    expect(find.text(_vi.eventsSummaryNet), findsOneWidget);
    // Budget with its bar: 38 of 50 million spent, 12 million left.
    expect(find.byKey(const ValueKey('event-summary-budget')), findsOneWidget);
    expect(find.text('50.000.000 ₫'), findsOneWidget);
    expect(find.byKey(const ValueKey('event-budget-bar-bar')), findsOneWidget);
    expect(find.text(_vi.budgetLeft('12.000.000 ₫')), findsOneWidget);
    await _show(tester, 'event-summary-private-note');
    // 420 million of gift money, 3 guests, 3 people come (g1 and a companion
    // plus g2; g3 is not sure).
    expect(find.text('420.000.000 ₫'), findsOneWidget);
    expect(find.text('3'), findsNWidgets(2));
    expect(
      find.text('Không gồm Tài khoản riêng của người khác'),
      findsOneWidget,
    );
  });

  testWidgets('Tổng is income-text when positive, expense-text when negative, '
      'neutral at 0 and "—" without Thu and Chi', (tester) async {
    await _pump(tester, _seeded());
    final context = tester.element(_key('event-summary'));
    final colors = context.appColors;
    Color netColor() => tester
        .widget<Text>(
          find
              .descendant(
                of: _key('event-summary-net'),
                matching: find.byType(Text),
              )
              .last,
        )
        .style!
        .color!;
    expect(netColor(), colors.incomeText);

    // Chi above Thu.
    await _pump(tester, _seeded(incomeMinor: 10000000));
    expect(find.text('−28.000.000 ₫'), findsNWidgets(1));
    expect(netColor(), colors.expenseText);

    // Thu equals Chi.
    await _pump(tester, _seeded(incomeMinor: 38000000));
    expect(
      tester
          .widget<Text>(
            find
                .descendant(
                  of: _key('event-summary-net'),
                  matching: find.byType(Text),
                )
                .last,
          )
          .data,
      '0 ₫',
    );
    expect(netColor(), colors.onSurface);

    // Nothing recorded yet.
    await _pump(tester, _seeded(transactions: false));
    expect(
      tester
          .widget<Text>(
            find
                .descendant(
                  of: _key('event-summary-net'),
                  matching: find.byType(Text),
                )
                .last,
          )
          .data,
      _vi.eventsSummaryNetNone,
    );
  });

  testWidgets('no budget: no budget row, no budget bar', (tester) async {
    await _pump(tester, _seeded(budget: null));
    expect(_key('event-summary-budget'), findsNothing);
    expect(_key('event-budget-bar-bar'), findsNothing);
    expect(_key('event-chart-budget'), findsNothing);
    expect(_key('event-summary-private-note'), findsOneWidget);
  });

  testWidgets('the strip shows the list, the book and the difference', (
    tester,
  ) async {
    await _pump(tester, _seeded());
    await _show(tester, 'event-reconcile');
    expect(
      find.text(_vi.eventsReconcileLine('420.000.000 ₫', '250.000.000 ₫')),
      findsOneWidget,
    );
    expect(
      find.text(_vi.eventsReconcileDifference('170.000.000 ₫')),
      findsOneWidget,
    );
    expect(_key('event-reconcile-record'), findsOneWidget);
  });

  testWidgets('a split offered: the whole, cash or transfer open S11 Thu '
      'filled in, and nothing is saved', (tester) async {
    final router = await _pump(tester, _seeded());
    await _show(tester, 'event-reconcile-record');
    await tester.tap(_key('event-reconcile-record'));
    await tester.pumpAndSettle();

    expect(_key('event-reconcile-sheet'), findsOneWidget);
    expect(
      find.text(
        _vi.eventsReconcileOption(_vi.eventsReconcileWhole, '170.000.000 ₫'),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _vi.eventsReconcileOption(_vi.eventsReconcileCash, '100.000.000 ₫'),
      ),
      findsOneWidget,
    );
    // Transfers add up to more than the difference: capped at it, so the
    // same as the whole and not offered again.
    expect(_key('event-reconcile-option-transfer'), findsNothing);
    expect(find.text(_vi.eventsReconcileTransfer), findsNothing);
    await tester.tap(_key('event-reconcile-option-cash'));
    await tester.pumpAndSettle();

    final uri = router.state.uri;
    expect(uri.path, '/transaction/new/income');
    expect(uri.queryParameters, {
      'event': 'wedding',
      'eventCategory': 'gift',
      'eventNote': '',
      'eventAmount': '100000000',
    });
  });

  testWidgets('without both ways there is no sheet: S11 opens with the whole '
      'difference', (tester) async {
    final router = await _pump(
      tester,
      _seeded(cash: 268000000, transfer: null),
    );
    await _show(tester, 'event-reconcile-record');
    await tester.tap(_key('event-reconcile-record'));
    await tester.pumpAndSettle();

    expect(_key('event-reconcile-sheet'), findsNothing);
    expect(router.state.uri.path, '/transaction/new/income');
    // 268 + 20 million of guests against 250 million recorded.
    expect(router.state.uri.queryParameters['eventAmount'], '38000000');
  });

  testWidgets('a book with more than the list only says so', (tester) async {
    await _pump(tester, _seeded(transfer: null));
    await _show(tester, 'event-reconcile');
    expect(
      find.text(_vi.eventsReconcileBookedMore('130.000.000 ₫')),
      findsOneWidget,
    );
    expect(_key('event-reconcile-record'), findsNothing);
  });

  testWidgets('a viewer sees the strip without the button', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.viewer);
    await _show(tester, 'event-reconcile');
    expect(_key('event-reconcile-difference'), findsOneWidget);
    expect(_key('event-reconcile-record'), findsNothing);
  });

  testWidgets('three chart frames with a text summary and the data rows', (
    tester,
  ) async {
    await _pump(tester, _seeded());
    await _show(tester, 'event-chart-category');
    expect(
      tester.widget<Text>(_key('event-chart-category-summary')).data,
      _vi.eventsChartCategorySummary('Tiệc', '28.000.000 ₫', 74),
    );
    expect(_key('event-chart-category-donut'), findsOneWidget);
    expect(_key('event-chart-category-row-hall'), findsOneWidget);
    expect(_key('event-chart-category-row-food'), findsOneWidget);

    await _show(tester, 'event-chart-budget');
    expect(
      tester.widget<Text>(_key('event-chart-budget-summary')).data,
      _vi.eventsChartBudgetSummary(2, 0),
    );
    expect(_key('event-chart-budget-hall-bar'), findsOneWidget);
    expect(_key('event-chart-budget-flowers-bar'), findsOneWidget);

    await _show(tester, 'event-chart-relation');
    expect(
      tester.widget<Text>(_key('event-chart-relation-summary')).data,
      _vi.eventsChartRelationSummary('Bạn bè', '300.000.000 ₫'),
    );
    expect(
      find.text(_vi.eventsChartRelationLabel('Bạn bè', 1)),
      findsOneWidget,
    );
    expect(
      find.text(_vi.eventsChartRelationLabel('Họ hàng', 2)),
      findsOneWidget,
    );
  });

  testWidgets('the data rows are one item each for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _seeded());
    await _show(tester, 'event-chart-category');
    expect(
      find.bySemanticsLabel(
        _vi.eventsChartCategoryRow('Tiệc', '28.000.000 đồng', 74),
      ),
      findsOneWidget,
    );
    await _show(tester, 'event-chart-relation');
    expect(
      find.bySemanticsLabel(
        _vi.eventsChartRelationRow('Bạn bè', 1, '300.000.000 đồng'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(_vi.eventsChartTable(_vi.eventsChartCategoryTitle)),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('no Chi, no gifts and no planned costs: no chart frames', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedEvent(server, event('wedding'));
    await _pump(tester, server);
    expect(_key('event-chart-category'), findsNothing);
    expect(_key('event-chart-budget'), findsNothing);
    expect(_key('event-chart-relation'), findsNothing);
    expect(_key('event-reconcile'), findsNothing);
  });

  testWidgets('a cost over its plan shows "Vượt" on its budget bar', (
    tester,
  ) async {
    final server = _seeded();
    seedTransaction(
      server,
      expense(
        'hall-more',
        amount: vnd(5000000),
        categoryId: 'hall',
        eventId: 'wedding',
      ),
    );
    await _pump(tester, server);
    await _show(tester, 'event-chart-budget');
    expect(
      tester.widget<Text>(_key('event-chart-budget-summary')).data,
      _vi.eventsChartBudgetSummary(2, 1),
    );
    expect(
      tester.widget<Text>(_key('event-chart-budget-hall-status')).data,
      _vi.budgetOver('3.000.000 ₫'),
    );
  });

  testWidgets('English strings', (tester) async {
    await _pump(tester, _seeded(), locale: const Locale('en'));
    expect(find.text(_en.eventsSummaryIncome), findsOneWidget);
    await _show(tester, 'event-chart-relation');
    expect(
      find.text(_en.eventsChartRelationLabel('Bạn bè', 1)),
      findsOneWidget,
    );
  });

  testWidgets('works at 200% text and 360 px, and on an expanded window', (
    tester,
  ) async {
    await _pump(tester, _seeded(), textScale: 2);
    for (final key in [
      'event-summary-private-note',
      'event-reconcile-record',
      'event-chart-category-row-food',
      'event-chart-budget-flowers-bar',
      'event-chart-relation-row-1',
    ]) {
      await _show(tester, key);
      expect(tester.takeException(), isNull, reason: key);
    }
    await _pump(tester, _seeded(), size: expandedSize);
    expect(_key('event-summary'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S48 event-card: the signed Tổng, or "—" before any Thu or Chi', (
    tester,
  ) async {
    final server = _seeded();
    seedEvent(server, event('quiet', name: 'Sinh nhật'));
    await _pump(tester, server, location: '/household/events');

    expect(
      find.descendant(
        of: _key('events-row-wedding'),
        matching: find.text('+212.000.000 ₫'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('events-row-quiet'),
        matching: find.text(_vi.eventsSummaryNetNone),
      ),
      findsOneWidget,
    );
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(_key('events-row-wedding')).label,
      contains('Tổng'),
    );
    handle.dispose();
  });

  testWidgets('S48 shows a negative Tổng in expense-text', (tester) async {
    await _pump(
      tester,
      _seeded(incomeMinor: 10000000),
      location: '/household/events',
    );
    final text = tester.widget<Text>(
      find.descendant(
        of: _key('events-row-wedding'),
        matching: find.text('−28.000.000 ₫'),
      ),
    );
    final colors = tester.element(_key('events-row-wedding')).appColors;
    expect(text.style!.color, colors.expenseText);
  });

  testWidgets('parts equal to the whole are not offered; with none left there '
      'is no sheet', (tester) async {
    // Cash 100M and transfer 300M against a difference of 50M: both capped.
    final router = await _pump(tester, _seeded(incomeMinor: 370000000));
    await _show(tester, 'event-reconcile-record');
    await tester.tap(_key('event-reconcile-record'));
    await tester.pumpAndSettle();
    expect(_key('event-reconcile-sheet'), findsNothing);
    expect(router.state.uri.path, '/transaction/new/income');
    expect(router.state.uri.queryParameters['eventAmount'], '50000000');
  });

  testWidgets(
    'event-summary golden: Tổng positive, negative, zero, no budget',
    (tester) async {
      setUpTestView(tester, size: const Size(360, 1700));
      EventTotalsView view({
        required int income,
        required int spent,
        required SummaryNetState state,
        bool budget = true,
      }) => EventTotalsView(
        totals: EventTotals(
          income: vnd(income),
          spent: vnd(spent),
          net: vnd(income - spent),
          guestGiftTotal: vnd(420000000),
          giftDifference: vnd(170000000),
          guestCount: 3,
          attendeeCount: 3,
          spentByCategory: const {},
          giftByRelation: const {},
          budgetVsActual: const [],
          budgetRemaining: budget ? vnd(12000000) : null,
          budgetOver: budget ? vnd(0) : null,
        ),
        netState: state,
        categoryShares: const [],
        relationRows: const [],
        giftSplit: null,
        lastGiftCategoryId: null,
        categoryNames: const {},
      );
      Widget card(EventTotalsView v, {bool budget = true}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: EventSummaryCard(
          event: _wedding(budget: budget ? const Money(50000000, 'VND') : null),
          view: v,
          language: AppLanguage.vi,
        ),
      );
      await tester.pumpWidget(
        themedApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  card(
                    view(
                      income: 250000000,
                      spent: 38000000,
                      state: SummaryNetState.positive,
                    ),
                  ),
                  card(
                    view(
                      income: 10000000,
                      spent: 38000000,
                      state: SummaryNetState.negative,
                    ),
                  ),
                  card(
                    view(
                      income: 38000000,
                      spent: 38000000,
                      state: SummaryNetState.zero,
                    ),
                  ),
                  card(
                    view(
                      income: 250000000,
                      spent: 38000000,
                      state: SummaryNetState.positive,
                      budget: false,
                    ),
                    budget: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/event_summary_states.png',
        ),
      );
    },
    skip: !goldenPlatforms.contains(Platform.operatingSystem),
  );

  testWidgets('S49 Tổng quan compact dark golden', (tester) async {
    await _pump(tester, _seeded(), brightness: Brightness.dark);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_overview_compact_dark.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S49 Tổng quan compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_overview_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S49 Tổng quan expanded light golden', (tester) async {
    await _pump(tester, _seeded(), size: expandedSize);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_overview_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
