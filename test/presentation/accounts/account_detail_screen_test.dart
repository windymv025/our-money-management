import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_detail_screen.dart';
import 'package:our_money/presentation/accounts/account_page_providers.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/theme/app_colors.dart';

import '../../support/account_detail_actions.dart';
import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> _goldenPlatforms = {'linux', 'windows'};

final CalendarDay _nov23 = CalendarDay(2026, 11, 23);

/// "Ví" (1.000.000 ₫ at the start), "Techcombank", and the debit card
/// "Thẻ" on Techcombank.
final List<Account> _accounts = [
  account(
    bookWalletId,
    name: 'Ví',
    type: AccountType.cash,
    initialBalance: vnd(1000000),
  ),
  account(bookBankId, name: 'Techcombank'),
  account(
    'card',
    name: 'Thẻ',
    type: AccountType.debitCard,
    linkedAccountId: bookBankId,
  ),
  account('hidden', name: 'Cất đi', hidden: true, includeInTotal: false),
  account('gone', name: 'Đã xoá', deletedAt: DateTime.utc(2026, 11)),
];

Transaction _at(Transaction tx, CalendarDay day, int hour) => tx.copyWith(
  occurredOn: day,
  occurredAt: localAt(day, hour),
  createdAt: localAt(day, hour),
  editedAt: localAt(day, hour),
);

/// 23/11: an expense of 50.000 and an income of 200.000 in "Ví", an
/// expense of 200.000 with the card; 24/11: a transfer of 100.000 "Ví" →
/// "Techcombank" with a fee of 3.300; 15/10 an income of 10.000; 1/6/2025
/// an expense of 5.000. "Ví" ends at 1.051.700 ₫.
final List<Transaction> _transactions = [
  _at(
    expense(
      'chi',
      amount: vnd(50000),
      account: owned(bookWalletId),
      categoryId: bookFoodId,
      createdBy: 'test-uid',
    ),
    _nov23,
    9,
  ),
  _at(
    income(
      'thu',
      amount: vnd(200000),
      account: owned(bookWalletId),
      categoryId: bookSalaryId,
      createdBy: 'test-uid',
    ),
    _nov23,
    11,
  ),
  _at(
    expense(
      'card-chi',
      amount: vnd(200000),
      account: owned('card'),
      categoryId: bookFoodId,
      createdBy: 'test-uid',
    ),
    _nov23,
    12,
  ),
  _at(
    transfer(
      'ck',
      amount: vnd(100000),
      from: owned(bookWalletId),
      to: owned(bookBankId),
      createdBy: 'test-uid',
    ),
    bookToday,
    8,
  ),
  _at(
    expense(
      'ck-fee',
      amount: vnd(3300),
      account: owned(bookWalletId),
      categoryId: bookFeeCategoryId,
      origin: TransactionOrigin.fee,
      feeOf: 'ck',
      createdBy: 'test-uid',
    ),
    bookToday,
    8,
  ),
  _at(
    income(
      'october',
      amount: vnd(10000),
      account: owned(bookWalletId),
      categoryId: bookSalaryId,
      createdBy: 'test-uid',
    ),
    CalendarDay(2026, 10, 15),
    9,
  ),
  _at(
    expense(
      'old',
      amount: vnd(5000),
      account: owned(bookWalletId),
      categoryId: bookFoodId,
      createdBy: 'test-uid',
    ),
    CalendarDay(2025, 6, 1),
    9,
  ),
];

MemoryLedgerServer _server() {
  final server = MemoryLedgerServer();
  for (final item in _accounts) {
    seedAccount(server, item);
  }
  for (final item in bookCategories) {
    seedCategory(server, item);
  }
  for (final item in _transactions) {
    seedTransaction(server, item);
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester, {
  String location = '/accounts/$bookWalletId',
  HouseholdRole role = HouseholdRole.owner,
  int periodStartDay = 1,
  Size size = compactSize,
  MemoryLedgerServer? server,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  households: FakeHouseholdRepository.owner(
    testHousehold(role: role, periodStartDay: periodStartDay),
  ),
  ledger: MemoryLedgerBackend(server ?? _server()),
);

String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _day(CalendarDay day) => _key('account-detail-day-${day.iso}');

Finder _row(String id) => _key('account-detail-tx-$id');

Finder _rangeRow(CalendarDay first) => _key('account-detail-row-${first.iso}');

String _rangeLabel(WidgetTester tester) =>
    tester.widget<Text>(_key('account-detail-period-range')).data!;

Future<void> _tapShown(WidgetTester tester, Finder finder) async {
  // Scrolls only when it cannot be tapped where it is: scrolling a visible
  // button under the top bar would hide it.
  if (finder.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) =>
    tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .descendant(
            of: find.byType(AccountDetailBody),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first,
    );

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('Ngày: the current period day by day, the totals and the '
      'balance', (tester) async {
    await _pump(tester);

    expect(find.byType(AccountDetailScreen), findsOneWidget);
    expect(find.text('Ví'), findsWidgets);
    expect(_rangeLabel(tester), 'Tháng 11/2026');
    final totals = find.byType(SummaryStrip);
    expect(
      find.descendant(of: totals, matching: find.text('+${_money(200000)}')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: totals,
        matching: find.text('$minusSign${_money(153300)}'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: totals, matching: find.text(_money(1051700))),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: totals,
        matching: find.text(vi.accountDetailClosingBalance),
      ),
      findsOneWidget,
    );

    expect(_day(bookToday), findsOneWidget);
    expect(_row('ck'), findsOneWidget);
    // The fee is on the transfer's row, never a row of its own.
    expect(_row('ck-fee'), findsNothing);
    expect(find.text(vi.bookRowFee('$minusSign${_money(3300)}')), findsOne);
    await _scrollTo(tester, _row('chi'));
    expect(_day(_nov23), findsOneWidget);
    expect(_row('thu'), findsOneWidget);
    // The card's expense counts on Techcombank, not on "Ví".
    expect(_row('card-chi'), findsNothing);
  });

  testWidgets('S26 and S27 share the day block: one block per day with its '
      'heading and its rows (Story 4.13)', (tester) async {
    await _pump(tester);

    expect(find.byType(DayGroup), findsWidgets);
    final today = find.descendant(
      of: _day(bookToday),
      matching: find.byType(DayGroup),
    );
    expect(today, findsOneWidget);
    expect(find.descendant(of: today, matching: _row('ck')), findsOneWidget);
    // The heading is the top of its block, its rows are under it.
    expect(
      find.descendant(of: today, matching: find.byType(DayGroupHeader)),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(_row('ck')).dy,
      greaterThan(tester.getTopLeft(find.byType(DayGroupHeader).first).dy),
    );
    // The rows have no card of their own: the block is the card.
    expect(
      find.descendant(of: _row('ck'), matching: find.byType(DayGroup)),
      findsNothing,
    );
  });

  testWidgets('a private fund of the user has the badge '
      '(Story 6.1); the header reads the name once', (tester) async {
    final semantics = tester.ensureSemantics();
    final server = _server();
    seedPrivateAccount(
      server,
      account(
        'P',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        initialBalance: vnd(80000),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    await _pump(tester, server: server, location: '/accounts/P');
    expect(find.byType(PrivateFundBadge), findsOneWidget);
    expect(find.text(vi.accountTypeFund), findsNothing);
    expect(find.text(_money(80000)), findsWidgets);
    // The title gives the name; the badge only says what the fund is.
    expect(find.bySemanticsLabel(vi.privateFundHeaderLabel), findsOneWidget);
    expect(
      find.bySemanticsLabel(vi.privateFundOwnerLabel('Tiết kiệm')),
      findsNothing,
    );
    semantics.dispose();
  });

  testWidgets('a tap on a day heading opens S11 with that day and this '
      'account (Story 4.12)', (tester) async {
    final router = await _pump(tester);

    await tester.tap(find.byType(DayGroupHeader).first);
    await tester.pumpAndSettle();

    expect(
      router.state.uri.toString(),
      '/transaction/new/expense?date=${bookToday.iso}&account=$bookWalletId',
    );
    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(find.text('Ví'), findsWidgets);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormScreen), findsNothing);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'day-heading');
  });

  testWidgets('a viewer has plain day headings on S26', (tester) async {
    await _pump(tester, role: HouseholdRole.viewer);

    expect(find.byType(DayGroupHeader), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(DayGroupHeader),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
  });

  testWidgets('the heading of a day shows the closing balance and the '
      'in / out of the account', (tester) async {
    await _pump(tester);

    expect(
      find.byKey(ValueKey('account-detail-day-closing-${bookToday.iso}')),
      findsOneWidget,
    );
    final heading = tester.widget<DayGroupHeader>(
      find.byType(DayGroupHeader).first,
    );
    expect(heading.account, isTrue);
    expect(heading.closingBalance, 1051700);
  });

  testWidgets('a day heading reads as one sentence', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    final heading = daySpokenHeading(
      vi,
      AppLanguage.vi,
      bookToday,
      today: bookToday,
    );
    expect(heading, 'Thứ Ba, 24/11/2026, hôm nay');
    expect(
      find.bySemanticsLabel(
        vi.accountDetailRowSpoken(
          heading,
          '0 đồng',
          '103.300 đồng',
          '1.051.700 đồng',
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('‹ › go to the period before and after, without end', (
    tester,
  ) async {
    await _pump(tester);

    await _tapShown(tester, _key('account-detail-period-previous'));
    expect(_rangeLabel(tester), 'Tháng 10/2026');
    expect(_row('october'), findsOneWidget);
    expect(_row('ck'), findsNothing);

    await _tapShown(tester, _key('account-detail-period-next'));
    await _tapShown(tester, _key('account-detail-period-next'));
    expect(_rangeLabel(tester), 'Tháng 12/2026');
    expect(find.text(vi.accountDetailEmptyRange), findsOneWidget);
  });

  testWidgets('a period that does not start on the 1st shows its days', (
    tester,
  ) async {
    await _pump(tester, periodStartDay: 25);

    expect(_rangeLabel(tester), vi.homePeriodRange('25/10/2026', '24/11/2026'));
  });

  testWidgets('Tháng: the periods of the year; a tap opens Ngày there', (
    tester,
  ) async {
    await _pump(tester);

    await _tapShown(tester, _key('account-detail-mode-month'));
    expect(_rangeLabel(tester), 'Năm 2026');
    expect(_rangeRow(CalendarDay(2026, 11, 1)), findsOneWidget);
    expect(_rangeRow(CalendarDay(2026, 12, 1)), findsNothing);
    expect(
      find.bySemanticsLabel(
        RegExp('^${RegExp.escape(vi.accountDetailMonthLabel('10', '2026'))}'),
      ),
      findsOneWidget,
    );

    await _tapShown(tester, _rangeRow(CalendarDay(2026, 10, 1)));
    expect(_rangeLabel(tester), 'Tháng 10/2026');
    expect(_row('october'), findsOneWidget);
  });

  testWidgets('Năm: every year; a tap opens Tháng on that year', (
    tester,
  ) async {
    await _pump(tester);

    await _tapShown(tester, _key('account-detail-mode-year'));
    expect(_key('account-detail-period-range'), findsNothing);
    expect(_rangeRow(CalendarDay(2026, 1, 1)), findsOneWidget);
    expect(_rangeRow(CalendarDay(2025, 1, 1)), findsOneWidget);
    expect(
      find.descendant(
        of: _rangeRow(CalendarDay(2025, 1, 1)),
        matching: find.text(vi.accountDetailRowClosing(_money(995000))),
      ),
      findsOneWidget,
    );

    await _tapShown(tester, _rangeRow(CalendarDay(2025, 1, 1)));
    expect(_rangeLabel(tester), 'Năm 2025');
    expect(_rangeRow(CalendarDay(2025, 12, 1)), findsOneWidget);
    await _scrollTo(tester, _rangeRow(CalendarDay(2025, 6, 1)));
    expect(_rangeRow(CalendarDay(2025, 6, 1)), findsOneWidget);
  });

  testWidgets('the owner has "Điều chỉnh số dư" and "Sửa"', (tester) async {
    await _pump(tester);

    // On the top bar, not in the content.
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(TonalButton), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppTopBar),
        matching: _key('account-detail-edit'),
      ),
      findsOneWidget,
    );
    expect(_key('account-detail-adjust'), findsNothing);
    await openAccountDetailMenu(tester);
    expect(_key('account-detail-adjust'), findsOneWidget);
    expect(find.text(vi.balanceAdjustmentTitle), findsOneWidget);
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name}: reads all, without "Điều chỉnh số dư" or '
        '"Sửa"', (tester) async {
      await _pump(tester, role: role);

      expect(_row('ck'), findsOneWidget);
      expect(find.byType(SummaryStrip), findsOneWidget);
      // An editor may choose rows, nothing else.
      if (role == HouseholdRole.viewer) {
        expect(accountDetailMenu, findsNothing);
      } else {
        await openAccountDetailMenu(tester);
        expect(_key('account-detail-select'), findsOneWidget);
        expect(accountDetailAdjust, findsNothing);
      }
      expect(_key('account-detail-edit'), findsNothing);
    });
  }

  testWidgets('editor: "Điều chỉnh số dư" and "Sửa" on their own private '
      'fund (Story 6.2), not on a shared account', (tester) async {
    final server = _server();
    seedPrivateAccount(
      server,
      account(
        'P',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        initialBalance: vnd(80000),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    final router = await _pump(
      tester,
      server: server,
      role: HouseholdRole.editor,
      location: '/accounts/P',
    );

    expect(accountDetailMenu, findsOneWidget);
    expect(_key('account-detail-edit'), findsOneWidget);
    await openAccountDetailMenu(tester);
    expect(find.text(vi.balanceAdjustmentTitle), findsOneWidget);
    await tester.tapAt(const Offset(5, 400));
    await tester.pumpAndSettle();

    router.go('/accounts/$bookWalletId');
    await tester.pumpAndSettle();
    expect(_row('ck'), findsOneWidget);
    await openAccountDetailMenu(tester);
    expect(accountDetailAdjust, findsNothing);
    expect(_key('account-detail-edit'), findsNothing);
  });

  testWidgets('a debit card: its own side, no balance, no adjustment', (
    tester,
  ) async {
    await _pump(tester, location: '/accounts/card');

    expect(find.text(vi.accountDebitCardLine('Techcombank')), findsOneWidget);
    expect(_key('summary-strip-closing'), findsNothing);
    expect(_key('account-detail-edit'), findsOneWidget);
    expect(_row('card-chi'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SummaryStrip),
        matching: find.text('$minusSign${_money(200000)}'),
      ),
      findsOneWidget,
    );
    await openAccountDetailMenu(tester);
    expect(accountDetailAdjust, findsNothing);
  });

  group('a credit card (Story 7.1)', () {
    MemoryLedgerServer cardServer() {
      final server = _server();
      seedAccount(
        server,
        account(
          'visa',
          name: 'Visa',
          type: AccountType.creditCard,
          payingAccountId: bookBankId,
          statementDay: 20,
          dueDay: 5,
        ),
      );
      seedAccount(
        server,
        account('over', name: 'Thẻ trả dư', type: AccountType.creditCard),
      );
      for (final (id, minor) in [('v1', 3000000), ('v2', 500000)]) {
        seedTransaction(
          server,
          _at(
            expense(
              id,
              amount: vnd(minor),
              account: owned('visa'),
              categoryId: bookFoodId,
              createdBy: 'test-uid',
            ),
            _nov23,
            12,
          ),
        );
      }
      seedTransaction(
        server,
        _at(
          income(
            'refund',
            amount: vnd(200000),
            account: owned('over'),
            categoryId: bookSalaryId,
            createdBy: 'test-uid',
          ),
          _nov23,
          12,
        ),
      );
      return server;
    }

    testWidgets('leads with Dư nợ, unsigned and neutral, an explanation, '
        'then the Thẻ block, then the transactions', (tester) async {
      await _pump(tester, location: '/accounts/visa', server: cardServer());

      final debit = find.descendant(
        of: _key('account-detail-debt'),
        matching: find.text(_money(3500000)),
      );
      expect(debit, findsOneWidget);
      expect(
        tester.widget<Text>(debit).style!.color,
        isNot(AppColors.defaultLight.expenseText),
      );
      expect(find.text(vi.creditCardDebtLabel), findsOneWidget);
      expect(find.text(vi.creditCardDebtExplain), findsOneWidget);
      expect(find.text(vi.creditCardBlockPaying('Techcombank')), findsOne);
      expect(find.text(vi.creditCardBlockStatement('20')), findsOneWidget);
      expect(find.text(vi.creditCardBlockDue('5')), findsOneWidget);

      double top(String key) => tester.getTopLeft(_key(key)).dy;
      expect(
        top('account-detail-debt'),
        lessThan(top('account-detail-card-block')),
      );
      expect(
        top('account-detail-card-block'),
        lessThan(top('account-detail-mode')),
      );
      await _scrollTo(tester, _row('v1'));
      expect(_row('v1'), findsOneWidget);
      expect(accountDetailMenu, findsOneWidget);
    });

    testWidgets('a card in credit owes nothing: Dư nợ 0 and the no-debt '
        'line', (tester) async {
      await _pump(tester, location: '/accounts/over', server: cardServer());

      expect(
        find.descendant(
          of: _key('account-detail-debt'),
          matching: find.text(_money(0)),
        ),
        findsOneWidget,
      );
      expect(find.text(vi.creditCardDebtNone), findsOneWidget);
      expect(find.text(vi.creditCardDebtExplain), findsNothing);
    });

    testWidgets('golden: S27 compact, light', (tester) async {
      await _pump(tester, location: '/accounts/visa', server: cardServer());
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/credit_card_detail_compact.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });

  group('Trả góp đang chạy (Story 7.3)', () {
    MemoryLedgerServer installmentServer({bool plan = true}) {
      final server = _server();
      seedAccount(
        server,
        account(
          'visa',
          name: 'Visa',
          type: AccountType.creditCard,
          payingAccountId: bookBankId,
          statementDay: 20,
          dueDay: 5,
        ),
      );
      seedTransaction(
        server,
        _at(
          expense(
            'fridge',
            amount: vnd(12000000),
            account: owned('visa'),
            categoryId: bookFoodId,
            createdBy: 'test-uid',
          ),
          CalendarDay(2026, 11, 10),
          12,
        ),
      );
      if (plan) {
        seedInstallmentPlan(
          server,
          InstallmentPlan(
            id: 'plan-1',
            transactionId: 'fridge',
            cardAccountId: 'visa',
            n: 6,
            startCycle: CalendarDay(2026, 11, 20),
            partAmount: vnd(2000000),
          ),
        );
      }
      return server;
    }

    testWidgets('lists the plan as "đã trả 1/6 · Còn lại 10.000.000 ₫ trên '
        '12.000.000 ₫" and counts only the part due in Số phải trả', (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        server: installmentServer(),
      );
      expect(_key('account-detail-installments'), findsOneWidget);
      expect(find.text(vi.installmentRunningTitle), findsOneWidget);
      expect(
        find.text(
          vi.installmentProgress(1, 6, _money(10000000), _money(12000000)),
        ),
        findsOneWidget,
      );
      expect(find.text(vi.installmentPart(_money(2000000))), findsOneWidget);
      // The debt is the whole purchase, the amount due one part.
      expect(
        find.descendant(
          of: _key('account-detail-debt'),
          matching: find.text(_money(12000000)),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: _key('account-detail-due'),
          matching: find.text(_money(2000000)),
        ),
        findsWidgets,
      );
    });

    testWidgets('a card without a plan has no installments block', (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        server: installmentServer(plan: false),
      );
      // The heading is for running plans; only "Gắn Trả góp" shows.
      expect(find.text(vi.installmentRunningTitle), findsNothing);
      expect(_key('account-detail-add-installment'), findsOneWidget);
    });

    testWidgets('a viewer sees the plan but no Sửa, Tất toán or Gắn buttons', (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        server: installmentServer(),
        role: HouseholdRole.viewer,
      );
      expect(find.text(vi.installmentRunningTitle), findsOneWidget);
      expect(_key('installment-edit-plan-1'), findsNothing);
      expect(_key('installment-settle-plan-1'), findsNothing);
      expect(_key('account-detail-add-installment'), findsNothing);
    });

    testWidgets('Sửa changes the months; Tất toán sớm settles into the next '
        'cycle', (tester) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        server: installmentServer(),
      );
      await _tapShown(tester, _key('installment-edit-plan-1'));
      expect(find.text(vi.installmentEditTitle), findsOneWidget);
      await tester.enterText(_key('installment-dialog-months'), '12');
      await tester.pumpAndSettle();
      await _tapShown(tester, _key('installment-dialog-confirm'));
      expect(
        find.text(
          vi.installmentProgress(1, 12, _money(11000000), _money(12000000)),
        ),
        findsOneWidget,
      );

      await _tapShown(tester, _key('installment-settle-plan-1'));
      expect(find.text(vi.installmentSettleTitle), findsOneWidget);
      await _tapShown(tester, _key('installment-settle-confirm'));
      expect(find.text(vi.installmentSettled), findsOneWidget);
    });

    testWidgets('Gắn Trả góp picks an expense and asks for the months', (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        server: installmentServer(plan: false),
      );
      await _tapShown(tester, _key('account-detail-add-installment'));
      expect(find.text(vi.installmentPickExpenseTitle), findsOneWidget);
      await tester.tap(_key('installment-pick-fridge'));
      await tester.pumpAndSettle();
      expect(find.text(vi.installmentAttachBody), findsOneWidget);
      // Below 2 months the dialog cannot confirm.
      await tester.enterText(_key('installment-dialog-months'), '1');
      await tester.pumpAndSettle();
      expect(find.text(vi.installmentDialogInvalid), findsOneWidget);
      await tester.enterText(_key('installment-dialog-months'), '6');
      await tester.pumpAndSettle();
      await _tapShown(tester, _key('installment-dialog-confirm'));
      expect(find.text(vi.installmentRunningTitle), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget.key.toString().startsWith("[<'installment-edit-"),
          description: 'the Sửa button of the new plan',
        ),
        findsOneWidget,
      );
    });
  });

  group('Số phải trả and the Trả button (Story 7.2)', () {
    MemoryLedgerServer dueServer({int spend = 2500000, int paid = 0}) {
      final server = _server();
      seedAccount(
        server,
        account(
          'visa',
          name: 'Visa',
          type: AccountType.creditCard,
          payingAccountId: bookBankId,
          statementDay: 20,
          dueDay: 5,
        ),
      );
      seedTransaction(
        server,
        _at(
          expense(
            'spend',
            amount: vnd(spend),
            account: owned('visa'),
            categoryId: bookFoodId,
            createdBy: 'test-uid',
          ),
          CalendarDay(2026, 11, 10),
          12,
        ),
      );
      if (paid > 0) {
        seedTransaction(
          server,
          _at(
            transfer(
              'pay',
              amount: vnd(paid),
              from: owned(bookBankId),
              to: owned('visa'),
              createdBy: 'test-uid',
            ),
            CalendarDay(2026, 11, 22),
            12,
          ),
        );
      }
      return server;
    }

    testWidgets('shows the amount, its explanation and the button under '
        'Dư nợ', (tester) async {
      await _pump(tester, location: '/accounts/visa', server: dueServer());

      expect(
        find.descendant(
          of: _key('account-detail-due'),
          matching: find.text(_money(2500000)),
        ),
        findsWidgets,
      );
      expect(find.text(vi.creditCardDueLabel), findsOneWidget);
      expect(
        find.text(
          vi.creditCardDueExplain(
            '21/10/2026',
            '20/11/2026',
            _money(2500000),
            '05/12/2026',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(vi.creditCardPayButton(_money(2500000), 'Techcombank')),
        findsOneWidget,
      );
      double top(String key) => tester.getTopLeft(_key(key)).dy;
      expect(top('account-detail-debt'), lessThan(top('account-detail-due')));
      expect(
        top('account-detail-due'),
        lessThan(top('account-detail-card-block')),
      );
    });

    testWidgets('a part payment lowers it', (tester) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        server: dueServer(paid: 1000000),
      );

      expect(
        find.descendant(
          of: _key('account-detail-due'),
          matching: find.text(_money(1500000)),
        ),
        findsWidgets,
      );
      expect(_key('account-detail-due-paid'), findsOneWidget);
    });

    testWidgets('nothing due: no button and a line saying so', (tester) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        server: dueServer(paid: 2500000),
      );

      expect(_key('account-detail-pay'), findsNothing);
      expect(find.text(vi.creditCardDueNone('20/11/2026')), findsOneWidget);
    });

    testWidgets('a viewer cannot pay', (tester) async {
      await _pump(
        tester,
        location: '/accounts/visa',
        role: HouseholdRole.viewer,
        server: dueServer(),
      );

      expect(_key('account-detail-due'), findsOneWidget);
      expect(_key('account-detail-pay'), findsNothing);
    });

    testWidgets('the button opens S11 as a transfer with the amount', (
      tester,
    ) async {
      await _pump(tester, location: '/accounts/visa', server: dueServer());

      // Centre the button: at the top edge it sits under the app bar.
      await Scrollable.ensureVisible(
        tester.element(_key('account-detail-pay')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(_key('account-detail-pay'));
      await tester.pumpAndSettle();

      final form = tester.widget<RecordFormScreen>(
        find.byType(RecordFormScreen),
      );
      expect(form.kind, TransactionKind.transfer);
      expect(form.transferPrefill?.fromAccountId, bookBankId);
      expect(form.transferPrefill?.toAccountId, 'visa');
      expect(form.transferPrefill?.amountMinor, 2500000);
    });
  });

  testWidgets("the linked account counts the card's expense", (tester) async {
    await _pump(tester, location: '/accounts/$bookBankId');

    expect(_row('ck'), findsOneWidget);
    await _scrollTo(tester, _row('card-chi'));
    expect(_row('card-chi'), findsOneWidget);
    // 100.000 in, 200.000 out.
    expect(
      find.descendant(
        of: _key('summary-strip-closing'),
        matching: find.text('$minusSign${_money(100000)}'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a negative closing balance is in expense-text, by day and '
      'by period; a positive one is in income-text by day', (tester) async {
    Color? colorOf(Finder finder) => tester.widget<Text>(finder).style!.color;
    final colors = AppColors.defaultLight;

    await _pump(tester, location: '/accounts/$bookBankId');
    final dayClosing = _key('account-detail-day-closing-${bookToday.iso}');
    expect(tester.widget<Text>(dayClosing).data, '$minusSign${_money(100000)}');
    expect(colorOf(dayClosing), colors.expenseText);
    await _tapShown(tester, _key('account-detail-mode-month'));
    final novemberClosing = _key('account-detail-row-closing-2026-11-01');
    expect(
      tester.widget<Text>(novemberClosing).data,
      vi.accountDetailRowClosing('$minusSign${_money(100000)}'),
    );
    expect(colorOf(novemberClosing), colors.expenseText);

    await _pump(tester);
    final positive = _key('account-detail-day-closing-${bookToday.iso}');
    expect(colorOf(positive), colors.incomeText);
  });

  testWidgets('a hidden account left out of the total has both tags', (
    tester,
  ) async {
    await _pump(tester, location: '/accounts/hidden');

    expect(find.text(vi.accountTagHidden), findsOneWidget);
    expect(find.text(vi.accountTagNotInTotal), findsOneWidget);
    expect(find.text(vi.accountDetailEmptyRange), findsOneWidget);
  });

  for (final id in ['gone', 'nope']) {
    testWidgets('a ${id == 'gone' ? 'deleted' : 'missing'} account: '
        '"Tài khoản tiền này không còn"', (tester) async {
      await _pump(tester, location: '/accounts/$id');

      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text(vi.accountDetailGoneTitle), findsOneWidget);
    });
  }

  testWidgets('while the ledger loads: the skeleton', (tester) async {
    await pumpBook(
      tester,
      location: '/accounts/$bookWalletId',
      ledger: TestLedger(LedgerSnapshot(), loaded: false),
      settle: false,
    );

    expect(find.byType(BookSkeleton), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('compact: a row opens S12 below S26; back returns to S26', (
    tester,
  ) async {
    final router = await _pump(tester);

    await _tapShown(tester, _row('ck'));
    expect(currentPath(router), '/accounts/$bookWalletId/transaction/ck');
    expect(find.byType(TransactionDetailScreen), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/accounts/$bookWalletId');
  });

  testWidgets('an old Home address opens S26 of the accounts (Story 24.15)', (
    tester,
  ) async {
    final router = await _pump(tester, location: '/home/account/$bookWalletId');

    await _tapShown(tester, _row('ck'));
    expect(currentPath(router), '/accounts/$bookWalletId/transaction/ck');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/accounts/$bookWalletId');
  });

  testWidgets('expanded: the table of the book; a row opens the side panel', (
    tester,
  ) async {
    final router = await _pump(tester, size: expandedSize);

    expect(find.byType(BookTable), findsOneWidget);
    expect(_key('page-back'), findsOneWidget);
    await _tapShown(tester, find.text('Ví → Techcombank · Chuyển khoản'));
    expect(_key('transaction-detail-panel'), findsOneWidget);
    expect(currentPath(router), '/accounts/$bookWalletId');
  });

  for (final mode in AccountDetailMode.values) {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      testWidgets('${mode.name}, 200% text at 360 in ${locale.languageCode}: '
          'no overflow', (tester) async {
        await pumpShell(
          tester,
          location: '/accounts/$bookWalletId',
          locale: locale,
          textScale: 2,
          households: FakeHouseholdRepository.owner(),
          ledger: MemoryLedgerBackend(_server()),
        );
        if (mode != AccountDetailMode.day) {
          await _tapShown(tester, _key('account-detail-mode-${mode.name}'));
        }
        expect(tester.takeException(), isNull);
        // "Sửa" and ⋮ stay inside the window.
        final screen = tester.getRect(find.byType(Scaffold).first);
        for (final button in [_key('account-detail-edit'), accountDetailMenu]) {
          expect(screen.contains(tester.getCenter(button)), isTrue);
          expect(tester.getRect(button).right, lessThanOrEqualTo(screen.right));
        }
      });
    }
  }

  testWidgets('at 360 x 800 the mode switch, the period, the totals and then '
      'the first day come in that order, the day not below y = 330', (
    tester,
  ) async {
    await _pump(tester);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final mode = top(_key('account-detail-mode'));
    final range = top(_key('account-detail-period-range'));
    final totals = top(find.byType(SummaryStrip));
    final firstDay = top(_day(bookToday));
    expect(mode, lessThan(range));
    expect(range, lessThan(totals));
    expect(totals, lessThan(firstDay));
    expect(firstDay, lessThanOrEqualTo(330));
    // No big buttons any more.
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(TonalButton), findsNothing);
  });

  group('the same tools as the book (Story 24.14)', () {
    testWidgets('a swipe goes to the period before and after', (tester) async {
      await _pump(tester);
      await tester.fling(
        find.byType(AccountDetailBody),
        const Offset(300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(_rangeLabel(tester), 'Tháng 10/2026');
      expect(_row('october'), findsOneWidget);
      await tester.fling(
        find.byType(AccountDetailBody),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(_rangeLabel(tester), 'Tháng 11/2026');
    });

    testWidgets('the search keeps the rows that match, without a balance; '
        'the book keeps its own', (tester) async {
      final server = _server();
      seedTransaction(
        server,
        _at(
          expense(
            'noted',
            amount: vnd(1000),
            account: owned(bookWalletId),
            categoryId: bookFoodId,
            createdBy: 'test-uid',
            note: 'Đi chợ',
          ),
          _nov23,
          10,
        ),
      );
      await _pump(tester, server: server);
      await tester.tap(_key('book-search-button'));
      await tester.pumpAndSettle();
      await tester.enterText(_key('book-search'), 'chợ');
      await tester.pumpAndSettle();

      expect(_row('noted'), findsOneWidget);
      expect(_row('thu'), findsNothing);
      expect(_row('chi'), findsNothing);
      expect(_row('ck'), findsNothing);
      expect(_key('summary-strip-closing'), findsNothing);
      expect(_key('account-detail-day-closing-${_nov23.iso}'), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AccountDetailBody)),
      );
      expect(container.read(accountFilterProvider(bookWalletId)).query, 'chợ');
      expect(container.read(bookFilterProvider).query, '');

      await tester.enterText(_key('book-search'), 'zzz');
      await tester.pumpAndSettle();
      expect(_key('book-no-match'), findsOneWidget);
      await _tapShown(tester, _key('book-filter-clear-all'));
      expect(_row('ck'), findsOneWidget);
    });

    testWidgets('the filter has no row for the account itself', (tester) async {
      await _pump(tester);
      await tester.tap(_key('book-filter-button'));
      await tester.pumpAndSettle();
      expect(_key('book-filter-row-kinds'), findsOneWidget);
      expect(_key('book-filter-row-accounts'), findsNothing);
    });

    testWidgets('a long press chooses rows here, not in the book', (
      tester,
    ) async {
      await _pump(tester);
      await tester.longPress(_row('ck'));
      await tester.pumpAndSettle();

      expect(find.byType(RowCheckbox), findsWidgets);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AccountDetailBody)),
      );
      final selection = container.read(rowSelectionProvider);
      expect(selection.ids, {'ck'});
      expect(selection.activeIn(bookWalletId), isTrue);
      expect(selection.activeIn(null), isFalse);

      // Another period leaves the mode.
      await _tapShown(tester, _key('account-detail-period-previous'));
      expect(
        container.read(rowSelectionProvider).activeIn(bookWalletId),
        isFalse,
      );
    });
  });

  testWidgets('golden: S26 compact, light', (tester) async {
    await _pump(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/account_detail_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('golden: S26 expanded, light', (tester) async {
    await _pump(tester, size: expandedSize);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/account_detail_expanded.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
