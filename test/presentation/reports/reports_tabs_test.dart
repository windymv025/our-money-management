import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/transactions/balance_adjustment.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/reports/category_breakdown_list.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/reports_menu.dart';
import '../../support/shell_harness.dart';

// Story 4.7: the tabs Tài khoản tiền, Quỹ and Người tạo of the reports, and
// the switch "Loại Giao dịch điều chỉnh khỏi Thu/Chi".

/// The space between an amount and its symbol.
const String _nbsp = ' ';

/// The fund "Quỹ nhà".
const String _houseId = 'acc-house';

final Finder _body = find.byType(ReportsBody);
final Finder _summary = find.byKey(const ValueKey('reports-summary'));
final Finder _chart = find.byKey(const ValueKey('reports-chart'));
final Finder _donut = find.byKey(const ValueKey('reports-chart-donut'));
final Finder _table = find.byKey(const ValueKey('reports-chart-table'));
final Finder _toggle = find.byKey(const ValueKey('reports-chart-toggle'));
final Finder _chartSummary = find.byKey(
  const ValueKey('reports-chart-summary'),
);
final Finder _kindSwitch = find.byKey(const ValueKey('reports-kind'));
final Finder _kindEmpty = find.byKey(const ValueKey('reports-kind-empty'));
final Finder _empty = find.byKey(const ValueKey('reports-empty'));
final Finder _income = find.byKey(const ValueKey('reports-kind-income'));
final Finder _note = find.byKey(const ValueKey('period-card-note'));
final Finder _fundEmpty = find.byKey(const ValueKey('reports-fund-empty'));

/// The segment of the breakdown [tab].
Finder _tab(ReportsTab tab) =>
    find.byKey(ValueKey('reports-breakdown-${tab.name}'));

/// The row of account [id].
Finder _account(String id) => find.byKey(ValueKey('reports-account-$id'));

/// The row of creator [uid].
Finder _creator(String uid) => find.byKey(ValueKey('reports-creator-$uid'));

/// The row of fund [id].
Finder _fund(String id) => find.byKey(ValueKey('reports-fund-$id'));

/// The cell [cell] of the row of fund [id].
Finder _fundCell(String id, String cell) =>
    find.byKey(ValueKey('reports-fund-$id-$cell'));

Finder _inside(Finder parent, Finder matching) =>
    find.descendant(of: parent, matching: matching);

/// The fund "Quỹ nhà", after the matrix accounts.
final Account _house = account(
  _houseId,
  name: 'Quỹ nhà',
  type: AccountType.fund,
  sortOrder: 9,
);

/// 1.000.000 ₫ Techcombank → Quỹ nhà, 200.000 ₫ spent from Quỹ nhà and
/// 300.000 ₫ Quỹ nhà → MoMo, today.
final List<Transaction> _fundMoves = [
  transfer(
    'tx-fund-in',
    amount: vnd(1000000),
    from: owned(bookBankId),
    to: owned(_houseId),
    occurredOn: bookToday,
    occurredAt: localAt(bookToday, 7),
  ),
  expense(
    'tx-fund-spend',
    amount: vnd(200000),
    categoryId: bookFoodId,
    account: owned(_houseId),
    occurredOn: bookToday,
    occurredAt: localAt(bookToday, 8),
  ),
  transfer(
    'tx-fund-out',
    amount: vnd(300000),
    from: owned(_houseId),
    to: owned(bookMomoId),
    occurredOn: bookToday,
    occurredAt: localAt(bookToday, 9),
  ),
];

/// A balance adjustment: +50.000 ₫ on Ví today, by Minh.
final Transaction _adjustment = income(
  'tx-adjust',
  amount: vnd(50000),
  categoryId: bookSalaryId,
  account: owned(bookWalletId),
  occurredOn: bookToday,
  occurredAt: localAt(bookToday, 10),
  createdBy: 'test-uid',
  origin: TransactionOrigin.adjustment,
);

/// The reports of a household with periods from day 5 (the matrix period
/// 05/11–04/12/2026) and [ledger] (by default the matrix day).
Future<
  ({
    FakeHouseholdRepository households,
    ProviderContainer container,
    GoRouter router,
  })
>
_pump(
  WidgetTester tester, {
  TestLedger? ledger,
  Locale locale = const Locale('vi'),
  Size size = tallCompactSize,
  double textScale = 1,
  HouseholdMembersRepository? members,
}) async {
  final households = FakeHouseholdRepository.owner(
    testHousehold(periodStartDay: 5),
  );
  final router = await pumpBook(
    tester,
    location: '/reports',
    ledger: ledger,
    households: households,
    locale: locale,
    size: size,
    textScale: textScale,
    members: members,
  );
  return (
    households: households,
    container: ProviderScope.containerOf(tester.element(_body)),
    router: router,
  );
}

/// Scrolls [finder] into the middle of the view, taps it and lets the app
/// settle.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _show(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into the middle of the view.
Future<void> _show(WidgetTester tester, Finder finder) async {
  // The rows of the lists are built lazily: scroll until the row exists.
  if (finder.evaluate().isEmpty) {
    final scrollable = find
        .descendant(
          of: find.byKey(const ValueKey('reports-body')),
          matching: find.byType(Scrollable),
        )
        .first;
    // From the top: a widget above the window is not built either.
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(finder, 300, scrollable: scrollable);
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  group('Tài khoản tiền', () {
    testWidgets('Chi: Ví 392.000 (99%), Techcombank 3.300 (1%), adding up '
        'to the card; MoMo has no row; the chart, its line and its table', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      await _tap(tester, _tab(ReportsTab.account));

      expect(
        tester.getSemantics(_tab(ReportsTab.account)),
        isSemantics(
          label: vi.segmentedControlSelectedSpoken(
            vi.reportsBreakdownAccount,
            2,
            4,
          ),
          isSelected: true,
        ),
      );
      // Only figures on this tab (Story 4.16).
      expect(_kindSwitch, findsNothing);
      expect(find.text('Chi tiết theo Tài khoản tiền'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Chi tiết theo Tài khoản tiền')),
        isSemantics(isHeader: true),
      );
      expect(find.bySemanticsLabel(vi.reportsChartHeading), findsOneWidget);
      expect(_inside(_chart, find.text('Chi theo Tài khoản tiền')), findsOne);
      expect(_inside(_chart, find.text('−395.300$_nbsp₫')), findsOneWidget);
      expect(
        tester.widget<Text>(_chartSummary).data,
        'Chi lớn nhất: Ví 392.000$_nbsp₫, 99%',
      );

      final wallet = _account(bookWalletId);
      final bank = _account(bookBankId);
      expect(_inside(wallet, find.text('Ví')), findsOneWidget);
      expect(_inside(wallet, find.text('−392.000$_nbsp₫')), findsOneWidget);
      expect(_inside(wallet, find.text('99%')), findsOneWidget);
      expect(_inside(bank, find.text('Techcombank')), findsOneWidget);
      expect(_inside(bank, find.text('−3.300$_nbsp₫')), findsOneWidget);
      expect(_inside(bank, find.text('1%')), findsOneWidget);
      expect(_account(bookMomoId), findsNothing);
      expect(
        tester.getTopLeft(wallet).dy,
        lessThan(tester.getTopLeft(bank).dy),
      );
      expect(tester.getSize(wallet).height, greaterThanOrEqualTo(64));
      expect(
        tester.getSemantics(wallet),
        isSemantics(
          label: 'Ví, Chi 392.000 đồng, 99%',
          isButton: false,
          hasTapAction: false,
        ),
      );
      // The card does not change.
      final card = tester.widget<SummaryStrip>(_summary);
      expect(card.expense, 395300);
      expect(card.income, 5000000);

      await _tap(tester, _toggle);
      expect(_table, findsOneWidget);
      for (final heading in [
        vi.reportsBreakdownAccount,
        vi.reportsTableAmount,
        vi.reportsTableShare,
      ]) {
        expect(_inside(_table, find.text(heading)), findsOneWidget);
      }
      expect(
        tester
            .getSemantics(
              find.byKey(const ValueKey('reports-chart-row-$bookBankId')),
            )
            .label,
        'Techcombank, Chi 3.300 đồng, 1%',
      );
      semantics.dispose();
    });

    testWidgets('Thu: Techcombank 5.000.000, 100%', (tester) async {
      await _pump(tester);
      await _tap(tester, _income);
      await _tap(tester, _tab(ReportsTab.account));

      expect(_account(bookWalletId), findsNothing);
      final bank = _account(bookBankId);
      expect(_inside(bank, find.text('+5.000.000$_nbsp₫')), findsOneWidget);
      expect(_inside(bank, find.text('100%')), findsOneWidget);
      expect(_inside(_chart, find.text('Thu theo Tài khoản tiền')), findsOne);
      expect(
        tester.widget<Text>(_chartSummary).data,
        'Thu lớn nhất: Techcombank 5.000.000$_nbsp₫, 100%',
      );
    });

    testWidgets('an unknown account is "Tài khoản tiền không còn"; a '
        'deleted one has no row; one left out of the totals still counts', (
      tester,
    ) async {
      Transaction on(String id, String accountId) => expense(
        id,
        amount: vnd(1000),
        categoryId: bookFoodId,
        account: owned(accountId),
        occurredOn: bookToday,
        occurredAt: localAt(bookToday, 6),
      );
      await _pump(
        tester,
        ledger: TestLedger(
          bookLedger(
            [
              bookExpense,
              on('tx-lost', 'acc-lost'),
              on('tx-gone', 'acc-gone'),
              on('tx-off', 'acc-off'),
            ],
            [
              account('acc-gone', name: 'Đã xoá', deletedAt: testNow),
              account('acc-off', name: 'Tiết kiệm', includeInTotal: false),
            ],
          ),
        ),
      );
      await _tap(tester, _tab(ReportsTab.account));

      expect(
        _inside(_account('acc-lost'), find.text(vi.bookMissingAccount)),
        findsOneWidget,
      );
      expect(_account('acc-gone'), findsNothing);
      expect(
        _inside(_account('acc-off'), find.text('Tiết kiệm')),
        findsOneWidget,
      );
      expect(tester.widget<SummaryStrip>(_summary).expense, 394000);
    });

    testWidgets('the middle of the donut scrolls to the chosen row', (
      tester,
    ) async {
      await _pump(tester, size: compactSize);
      await _tap(tester, _tab(ReportsTab.account));

      await _show(tester, _donut);
      // "Ví" takes 99% of the ring, so its left side too.
      await tester.tapAt(
        tester.getCenter(_donut) -
            Offset(tester.getSize(_donut).width / 2 - 20, 0),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(_donut));
      await tester.pumpAndSettle();

      final view = tester.getRect(find.byType(Scaffold).first);
      final row = tester.getRect(_account(bookWalletId));
      expect(row.top, greaterThanOrEqualTo(view.top));
      expect(row.bottom, lessThanOrEqualTo(view.bottom));
    });

    testWidgets('income only: Chi says "Không có khoản Chi trong khoảng '
        'này", no chart', (tester) async {
      await _pump(tester, ledger: TestLedger(bookLedger([bookIncome])));
      await _tap(tester, _tab(ReportsTab.account));

      expect(tester.widget<Text>(_kindEmpty).data, vi.bookSummaryNoExpense);
      expect(_chart, findsNothing);
      await _tap(tester, _tab(ReportsTab.category));
      await _tap(tester, _income);
      await _tap(tester, _tab(ReportsTab.account));
      expect(_account(bookBankId), findsOneWidget);
    });

    testWidgets('in English: "Ví, Expense 392,000 dong, 99%"', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, locale: const Locale('en'));
      await _tap(tester, _tab(ReportsTab.account));

      expect(
        tester.getSemantics(_account(bookWalletId)).label,
        'Ví, Expense 392,000 dong, 99%',
      );
      expect(find.text('Details by Account'), findsOneWidget);
      expect(_inside(_chart, find.text('Expense by Account')), findsOne);
      semantics.dispose();
    });
  });

  group('Người tạo', () {
    testWidgets('Chi: Lan 392.000 (99%), Minh 3.300 (1%); Thu: Minh '
        '5.000.000', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      await _tap(tester, _tab(ReportsTab.creator));

      expect(find.text('Chi tiết theo Người tạo'), findsOneWidget);
      expect(_inside(_chart, find.text('Chi theo Người tạo')), findsOne);
      expect(
        tester.widget<Text>(_chartSummary).data,
        'Chi lớn nhất: Lan 392.000$_nbsp₫, 99%',
      );
      final lan = _creator('uid-lan');
      final minh = _creator('test-uid');
      expect(_inside(lan, find.text('−392.000$_nbsp₫')), findsOneWidget);
      expect(_inside(minh, find.text('Minh')), findsOneWidget);
      expect(_inside(minh, find.text('−3.300$_nbsp₫')), findsOneWidget);
      expect(_inside(minh, find.text('1%')), findsOneWidget);
      expect(
        tester.getSemantics(lan),
        isSemantics(label: 'Lan, Chi 392.000 đồng, 99%', isButton: false),
      );

      await _tap(tester, _tab(ReportsTab.category));
      await _tap(tester, _income);
      await _tap(tester, _tab(ReportsTab.creator));
      expect(lan, findsNothing);
      expect(_inside(minh, find.text('+5.000.000$_nbsp₫')), findsOneWidget);
      expect(_inside(minh, find.text('100%')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a member who left keeps their name, a uid without a member '
        'is "Thành viên cũ", a member without a name "Thành viên chưa đặt '
        'tên"', (tester) async {
      Transaction by(String id, String uid, int amount) => expense(
        id,
        amount: vnd(amount),
        categoryId: bookFoodId,
        account: owned(bookWalletId),
        occurredOn: bookToday,
        occurredAt: localAt(bookToday, 6),
        createdBy: uid,
      );
      await _pump(
        tester,
        ledger: TestLedger(
          bookLedger([
            by('tx-left', 'uid-left', 3000),
            by('tx-gone', 'uid-gone', 2000),
            by('tx-viewer', 'uid-viewer', 1000),
          ]),
        ),
      );
      await _tap(tester, _tab(ReportsTab.creator));

      expect(_inside(_creator('uid-left'), find.text('Hùng')), findsOneWidget);
      expect(
        _inside(_creator('uid-gone'), find.text(vi.bookFormerMember)),
        findsOneWidget,
      );
      expect(
        _inside(_creator('uid-viewer'), find.text(vi.membersUnnamed)),
        findsOneWidget,
      );
    });

    testWidgets('while the names load: a skeleton in place of the chart and '
        'the rows', (tester) async {
      await _pump(tester, members: SilentMembersRepository());
      await _tap(tester, _tab(ReportsTab.creator));

      expect(
        find.byKey(const ValueKey('reports-creator-loading')),
        findsOneWidget,
      );
      expect(_chart, findsNothing);
      expect(_creator('uid-lan'), findsNothing);
      expect(tester.widget<SummaryStrip>(_summary).expense, 395300);
    });
  });

  group('Quỹ', () {
    testWidgets('Quỹ nhà: Thu 0, Chi 200.000, Nạp vào 1.000.000, Rút ra '
        '300.000; no other row, no chart, no Chi · Thu', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        ledger: TestLedger(
          bookLedger([..._defaultDay(), ..._fundMoves], [_house]),
        ),
      );
      await _tap(tester, _tab(ReportsTab.fund));

      expect(_kindSwitch, findsNothing);
      expect(_chart, findsNothing);
      expect(find.text(vi.reportsChartHeading), findsNothing);
      expect(find.text('Chi tiết theo Quỹ'), findsOneWidget);
      final house = _fund(_houseId);
      expect(_inside(house, find.text('Quỹ nhà')), findsOneWidget);
      expect(_fund(bookBankId), findsNothing);
      for (final (cell, label, text) in [
        ('income', vi.homePeriodIncome, '0$_nbsp₫'),
        ('expense', vi.homePeriodExpense, '−200.000$_nbsp₫'),
        ('deposit', vi.reportsFundDeposit, '1.000.000$_nbsp₫'),
        ('withdrawal', vi.reportsFundWithdrawal, '300.000$_nbsp₫'),
      ]) {
        final found = _fundCell(_houseId, cell);
        expect(_inside(found, find.text(label)), findsOneWidget, reason: cell);
        expect(_inside(found, find.text(text)), findsOneWidget, reason: cell);
        // The label over its amount.
        expect(
          tester.getTopLeft(_inside(found, find.text(label))).dy,
          lessThan(tester.getTopLeft(_inside(found, find.text(text))).dy),
        );
      }
      expect(
        tester.getSemantics(house),
        isSemantics(
          label:
              'Quỹ nhà: Thu 0 đồng, Chi 200.000 đồng, Nạp vào 1.000.000 '
              'đồng, Rút ra 300.000 đồng',
          isButton: false,
        ),
      );
      // Compact: two lines of two cells.
      final income = tester.getTopLeft(_fundCell(_houseId, 'income'));
      final expense = tester.getTopLeft(_fundCell(_houseId, 'expense'));
      final deposit = tester.getTopLeft(_fundCell(_houseId, 'deposit'));
      expect(expense.dy, income.dy);
      expect(deposit.dy, greaterThan(income.dy));
      expect(deposit.dx, income.dx);
      // Deposits and withdrawals leave the card as it is.
      final card = tester.widget<SummaryStrip>(_summary);
      expect(card.income, 5000000);
      expect(card.expense, 595300);
      semantics.dispose();
    });

    testWidgets('expanded: the four cells on one line', (tester) async {
      await _pump(
        tester,
        size: tallExpandedSize,
        ledger: TestLedger(bookLedger(_fundMoves, [_house])),
      );
      await _tap(tester, _tab(ReportsTab.fund));

      final ys = {
        for (final cell in ['income', 'expense', 'deposit', 'withdrawal'])
          tester.getTopLeft(_fundCell(_houseId, cell)).dy,
      };
      expect(ys, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('200% text at 360 px: one cell per line, the account rows '
        'stack, nothing overflows or shrinks', (tester) async {
      await _pump(
        tester,
        size: compactSize,
        textScale: 2,
        ledger: TestLedger(
          bookLedger([..._defaultDay(), ..._fundMoves], [_house]),
        ),
      );
      await toggleReportsAdjustments(tester);
      await _tap(tester, _tab(ReportsTab.account));
      final wallet = _account(bookWalletId);
      await _show(tester, wallet);
      expect(
        tester.getBottomLeft(_inside(wallet, find.text('Ví'))).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(_inside(wallet, find.textContaining('392'))).dy,
        ),
      );
      expect(tester.takeException(), isNull);

      await _tap(tester, _tab(ReportsTab.fund));
      await _show(tester, _fund(_houseId));
      final ys = [
        for (final cell in ['income', 'expense', 'deposit', 'withdrawal'])
          tester.getTopLeft(_fundCell(_houseId, cell)).dy,
      ];
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i], greaterThan(ys[i - 1]));
      }
      // Only the figures of the strip scale down.
      expect(
        _inside(_body, find.byType(FittedBox)).evaluate().length,
        _inside(_summary, find.byType(FittedBox)).evaluate().length,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a fund whose refunds outweigh its expense: Chi "+50.000 ₫", '
        'read "Hoàn tiền 50.000 đồng"', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        ledger: TestLedger(
          bookLedger(
            [
              expense(
                'tx-fund-refund',
                amount: vnd(-50000),
                categoryId: bookFoodId,
                account: owned(_houseId),
                occurredOn: bookToday,
                occurredAt: localAt(bookToday, 8),
              ),
            ],
            [_house],
          ),
        ),
      );
      await _tap(tester, _tab(ReportsTab.fund));

      expect(
        _inside(_fundCell(_houseId, 'expense'), find.text('+50.000$_nbsp₫')),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(_fund(_houseId)).label,
        'Quỹ nhà: Thu 0 đồng, Hoàn tiền 50.000 đồng, Nạp vào 0 đồng, Rút ra '
        '0 đồng',
      );
      semantics.dispose();
    });

    testWidgets('no fund in the range: "Không có Giao dịch của Quỹ trong '
        'khoảng này"', (tester) async {
      await _pump(tester);
      await _tap(tester, _tab(ReportsTab.fund));

      expect(tester.widget<Text>(_fundEmpty).data, vi.reportsFundEmpty);
    });

    testWidgets('only a deposit into a fund: the tabs are there; Danh mục '
        'says "Không có khoản Chi…"; Quỹ has its Nạp vào', (tester) async {
      await _pump(
        tester,
        ledger: TestLedger(bookLedger([_fundMoves.first], [_house])),
      );

      expect(_empty, findsNothing);
      expect(tester.widget<Text>(_kindEmpty).data, vi.bookSummaryNoExpense);
      await _tap(tester, _tab(ReportsTab.fund));
      expect(
        _inside(_fundCell(_houseId, 'deposit'), find.text('1.000.000$_nbsp₫')),
        findsOneWidget,
      );
    });

    testWidgets('in English: "Quỹ nhà: Income 0 dong, …"', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        locale: const Locale('en'),
        ledger: TestLedger(bookLedger(_fundMoves, [_house])),
      );
      await _tap(tester, _tab(ReportsTab.fund));

      expect(
        tester.getSemantics(_fund(_houseId)).label,
        'Quỹ nhà: Income 0 dong, Expense 200,000 dong, Paid in 1,000,000 '
        'dong, Taken out 300,000 dong',
      );
      semantics.dispose();
    });
  });

  testWidgets("Danh mục: an editor's adjustment of their own fund, whose "
      'adjustment category has no document (Story 6.2), is "Điều chỉnh số '
      'dư"', (tester) async {
    final categoryId = adjustmentCategoryId(
      testHouseholdId,
      CategoryKind.income,
    );
    final fund = account(
      'fund-own',
      name: 'Tài khoản riêng',
      type: AccountType.fund,
      visibility: const AccountVisibility.private('m-test'),
    );
    final adjustment = income(
      'tx-own-adjust',
      amount: vnd(50000),
      categoryId: categoryId,
      account: owned(fund.id),
      occurredOn: bookToday,
      occurredAt: localAt(bookToday, 10),
      createdBy: 'test-uid',
      origin: TransactionOrigin.adjustment,
    );
    final households = FakeHouseholdRepository.owner(
      testHousehold(periodStartDay: 5, role: HouseholdRole.editor),
    );
    await pumpBook(
      tester,
      location: '/reports',
      ledger: TestLedger(bookLedger([adjustment], [fund])),
      households: households,
      size: tallCompactSize,
    );
    await _tap(tester, _income);

    final row = find.byKey(reportsCategoryKey(categoryId));
    expect(row, findsOneWidget);
    expect(
      _inside(row, find.text(vi.balanceAdjustmentCategoryName)),
      findsWidgets,
    );
    expect(_inside(row, find.text(vi.bookMissingCategory)), findsNothing);
  });

  group('Loại Giao dịch điều chỉnh khỏi Thu/Chi', () {
    testWidgets('on: the card, the breakdowns and a fund leave the '
        'adjustment out and the card says so; the book and Home do not '
        'change; off again: as before', (tester) async {
      final semantics = tester.ensureSemantics();
      final (:container, :router, households: _) = await _pump(
        tester,
        ledger: TestLedger(bookLedger([..._defaultDay(), _adjustment])),
      );
      final card = tester.widget<SummaryStrip>(_summary);
      expect(card.income, 5050000);
      expect(_note, findsNothing);
      // The ⋮ menu has it, unchecked (Story 4.16).
      expect(await reportsAdjustmentsChecked(tester), isFalse);

      await toggleReportsAdjustments(tester);

      expect(await reportsAdjustmentsChecked(tester), isTrue);
      expect(container.read(reportsSelectionProvider).excludeAdjustments, true);
      expect(tester.widget<SummaryStrip>(_summary).income, 5000000);
      expect(tester.widget<SummaryStrip>(_summary).adjustmentsExcluded, isTrue);
      expect(
        _inside(_summary, find.text(vi.reportsAdjustmentsExcluded)),
        findsOne,
      );
      // After the scope line.
      expect(
        tester.getTopLeft(_note).dy,
        greaterThan(tester.getTopLeft(find.text(vi.scopeNoteLine)).dy),
      );
      await _tap(tester, _income);
      await _tap(tester, _tab(ReportsTab.account));
      expect(_account(bookWalletId), findsNothing);
      expect(_account(bookBankId), findsOneWidget);
      await _tap(tester, _tab(ReportsTab.creator));
      expect(
        _inside(_creator('test-uid'), find.text('+5.000.000$_nbsp₫')),
        findsOneWidget,
      );

      // The book and Home keep the adjustment.
      router.go('/book');
      await tester.pumpAndSettle();
      expect(
        tester.widget<SummaryStrip>(find.byType(SummaryStrip)).income,
        5050000,
      );
      router.go('/home');
      await tester.pumpAndSettle();
      expect(
        tester.widget<PeriodCard>(find.byType(PeriodCard)).income,
        5050000,
      );
      router.go('/reports');
      await tester.pumpAndSettle();
      expect(tester.widget<SummaryStrip>(_summary).income, 5000000);

      await toggleReportsAdjustments(tester);
      expect(tester.widget<SummaryStrip>(_summary).income, 5050000);
      expect(_note, findsNothing);
      expect(
        _inside(_creator('test-uid'), find.text('+5.050.000$_nbsp₫')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('on a range with no data: the menu item stays, with the '
        'empty state', (tester) async {
      await _pump(tester, ledger: TestLedger(bookLedger([bookTransfer])));

      expect(_empty, findsOneWidget);
      expect(await reportsAdjustmentsChecked(tester), isFalse);
      await toggleReportsAdjustments(tester);
      expect(await reportsAdjustmentsChecked(tester), isTrue);
      expect(_empty, findsOneWidget);
    });

    testWidgets("on: a fund's Chi leaves its adjustment out; off: back in", (
      tester,
    ) async {
      await _pump(
        tester,
        ledger: TestLedger(
          bookLedger(
            [
              ..._fundMoves,
              expense(
                'tx-fund-adjust',
                amount: vnd(30000),
                categoryId: bookFoodId,
                account: owned(_houseId),
                occurredOn: bookToday,
                occurredAt: localAt(bookToday, 11),
                origin: TransactionOrigin.adjustment,
              ),
            ],
            [_house],
          ),
        ),
      );
      final expenseCell = _fundCell(_houseId, 'expense');

      await toggleReportsAdjustments(tester);
      await _tap(tester, _tab(ReportsTab.fund));
      expect(
        _inside(expenseCell, find.text('−200.000$_nbsp₫')),
        findsOneWidget,
      );

      await toggleReportsAdjustments(tester);
      expect(
        _inside(expenseCell, find.text('−230.000$_nbsp₫')),
        findsOneWidget,
      );
    });

    testWidgets('kept for the session with the tab; another household: off, '
        'Danh mục', (tester) async {
      final (:households, :container, :router) = await _pump(
        tester,
        ledger: TestLedger(
          bookLedger([..._defaultDay(), ..._fundMoves], [_house]),
        ),
      );
      await toggleReportsAdjustments(tester);
      await _tap(tester, _tab(ReportsTab.fund));

      router.go('/home');
      await tester.pumpAndSettle();
      router.go('/reports');
      await tester.pumpAndSettle();

      expect(await reportsAdjustmentsChecked(tester), isTrue);
      expect(_fund(_houseId), findsOneWidget);
      expect(tester.widget<SummaryStrip>(_summary).adjustmentsExcluded, isTrue);

      // Another range keeps the switch on.
      await _tap(tester, find.byKey(const ValueKey('reports-period-next')));
      expect(await reportsAdjustmentsChecked(tester), isTrue);
      expect(tester.widget<SummaryStrip>(_summary).adjustmentsExcluded, isTrue);
      await _tap(tester, find.byKey(const ValueKey('reports-period-previous')));
      expect(await reportsAdjustmentsChecked(tester), isTrue);

      households.emit([
        testHousehold(id: testInviteHouseholdId, periodStartDay: 5),
      ]);
      await tester.pumpAndSettle();
      expect(container.read(reportsSelectionProvider), const ReportsChoice());
    });
  });
}

/// The matrix day: [bookExpense], [bookIncome], [bookTransfer], [bookFee].
List<Transaction> _defaultDay() => [
  bookExpense,
  bookIncome,
  bookTransfer,
  bookFee,
];
