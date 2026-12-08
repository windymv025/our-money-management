import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_summary.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/book_harness.dart';
import '../../support/ledger_fixtures.dart';

/// The space between an amount and its symbol.
const String _nbsp = ' ';

final CalendarDay _oct20 = CalendarDay(2026, 10, 20);

final Finder _block = find.byKey(const ValueKey('book-summary-accounts'));
final Finder _total = find.byKey(const ValueKey('book-summary-expense-total'));
final Finder _noExpense = find.byKey(const ValueKey('book-summary-no-expense'));

/// The line of account [id].
Finder _line(String id) => find.byKey(ValueKey('book-summary-account-$id'));

Finder _inLine(Finder line, Finder matching) =>
    find.descendant(of: line, matching: matching);

/// The book on "Tổng kết" with [ledger] (by default the matrix day).
Future<void> _pumpSummary(
  WidgetTester tester, {
  TestLedger? ledger,
  Locale locale = const Locale('vi'),
  double textScale = 1,
}) async {
  await pumpBook(tester, ledger: ledger, locale: locale, textScale: textScale);
  final segment = find.byKey(const ValueKey('book-view-summary'));
  await tester.ensureVisible(segment);
  await tester.pumpAndSettle();
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
  await tester.pumpAndSettle();
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

/// Scrolls the summary until [finder] is visible.
Future<void> _scrollTo(WidgetTester tester, Finder finder) =>
    tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('book-summary')),
            matching: find.byType(Scrollable),
          )
          .first,
    );

/// A private fund expense of another member, 7.000 ₫ today.
final Transaction _privateFundExpense = expense(
  'tx-pf',
  amount: vnd(7000),
  categoryId: bookFoodId,
  account: const AccountRef.privateFundOf('m-other'),
  occurredOn: bookToday,
  occurredAt: localAt(bookToday, 7),
  createdBy: 'test-uid',
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('the matrix period: the strip with its scope note, a line '
      'per account with an expense (the fee on the source), in the order of '
      'the accounts, and "Tổng Chi" equal to the expense of the card', (
    tester,
  ) async {
    await _pumpSummary(tester);

    expect(find.byType(BookViewSwitcher), findsOneWidget);
    expect(find.byType(BookPeriodSelector), findsOneWidget);
    expect(find.text(vi.scopeNoteLine), findsOneWidget);
    expect(find.byKey(const ValueKey('scope-note-info')), findsOneWidget);
    final card = tester.widget<SummaryStrip>(find.byType(SummaryStrip));
    expect(card.income, 5000000);
    expect(card.expense, 395300);

    await _scrollTo(tester, _total);
    expect(_block, findsOneWidget);
    expect(_inLine(_block, find.text(vi.bookSummaryAccountsHeading)), findsOne);
    // Techcombank (the fee of the transfer), then Ví; MoMo, the
    // destination of the transfer, has none.
    final bank = _line(bookBankId);
    final wallet = _line(bookWalletId);
    expect(_inLine(bank, find.text('Techcombank')), findsOneWidget);
    expect(_inLine(bank, find.text('−3.300$_nbsp₫')), findsOneWidget);
    expect(_inLine(wallet, find.text('Ví')), findsOneWidget);
    expect(_inLine(wallet, find.text('−392.000$_nbsp₫')), findsOneWidget);
    expect(_line(bookMomoId), findsNothing);
    expect(tester.getTopLeft(bank).dy, lessThan(tester.getTopLeft(wallet).dy));
    expect(
      tester.getTopLeft(wallet).dy,
      lessThan(tester.getTopLeft(_total).dy),
    );
    expect(_inLine(_total, find.text(vi.bookSummaryExpenseTotal)), findsOne);
    final total = _inLine(_total, find.text('−395.300$_nbsp₫'));
    expect(total, findsOneWidget);
    expect(_inLine(_block, find.byType(Divider)), findsOneWidget);
    expect(_noExpense, findsNothing);

    final colors = tester.element(_block).appColors;
    expect(tester.widget<Text>(total).style!.color, colors.expenseText);
    final box = tester.widget<DecoratedBox>(_block).decoration as BoxDecoration;
    expect(box.color, colors.surfaceContainerLowest);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a hidden account, the private fund of another member and a '
      'refund '
      'larger than the expense: each a line, the refund signed "+"', (
    tester,
  ) async {
    final hidden = account('acc-hidden', name: 'Thẻ cũ', hidden: true);
    await _pumpSummary(
      tester,
      ledger: TestLedger(
        bookLedger(
          [
            bookExpense,
            bookIncome,
            expense(
              'tx-hidden',
              amount: vnd(15000),
              categoryId: bookFoodId,
              account: owned('acc-hidden'),
              occurredOn: bookToday,
              createdBy: 'test-uid',
            ),
            expense(
              'tx-refund',
              amount: vnd(-400000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: bookYesterday,
              createdBy: 'test-uid',
            ),
            _privateFundExpense,
          ],
          [hidden],
        ),
      ),
    );

    await _scrollTo(tester, _total);
    expect(_inLine(_line('acc-hidden'), find.text('Thẻ cũ')), findsOneWidget);
    expect(
      _inLine(_line('acc-hidden'), find.text('−15.000$_nbsp₫')),
      findsOneWidget,
    );
    final refund = _inLine(_line(bookWalletId), find.text('+8.000$_nbsp₫'));
    expect(refund, findsOneWidget);
    expect(
      tester.widget<Text>(refund).style!.color,
      tester.element(_block).appColors.incomeText,
    );
    final fund = _line('pf-m-other');
    expect(_inLine(fund, find.text(vi.bookOthersPrivateFund)), findsOneWidget);
    expect(_inLine(fund, find.text('−7.000$_nbsp₫')), findsOneWidget);
    // The private fund comes last, after the accounts.
    expect(
      tester.getTopLeft(_line(bookWalletId)).dy,
      lessThan(tester.getTopLeft(fund).dy),
    );
    // −15.000 + 8.000 − 7.000 = −14.000, as the card.
    expect(_inLine(_total, find.text('−14.000$_nbsp₫')), findsOneWidget);
    expect(
      tester.widget<SummaryStrip>(find.byType(SummaryStrip)).expense,
      14000,
    );
  });

  testWidgets('a range with income only: "Không có khoản Chi trong khoảng '
      'này", no lines and no total', (tester) async {
    await _pumpSummary(tester, ledger: TestLedger(bookLedger([bookIncome])));

    expect(
      tester.widget<SummaryStrip>(find.byType(SummaryStrip)).income,
      5000000,
    );
    await _scrollTo(tester, _noExpense);
    expect(find.text(vi.bookSummaryNoExpense), findsOneWidget);
    expect(_total, findsNothing);
    expect(_line(bookBankId), findsNothing);
    expect(find.text(vi.bookSummaryAccountsHeading), findsOneWidget);
  });

  testWidgets('a period without transactions: the card at 0 and "Kỳ này chưa '
      'có Giao dịch", no block', (tester) async {
    await _pumpSummary(tester, ledger: TestLedger(bookLedger(const [])));

    expect(_block, findsNothing);
    expect(find.byKey(const ValueKey('book-empty-period')), findsOneWidget);
    expect(find.text(vi.bookEmptyPeriodTitle), findsOneWidget);
    final card = tester.widget<SummaryStrip>(find.byType(SummaryStrip));
    expect(card.income, 0);
    expect(card.expense, 0);
  });

  testWidgets('‹ goes to the previous period: its lines', (tester) async {
    await _pumpSummary(
      tester,
      ledger: TestLedger(
        bookLedger([
          bookExpense,
          bookIncome,
          bookTransfer,
          bookFee,
          bookExpenseAt('tx-oct', _oct20, 9),
        ]),
      ),
    );
    expect(_line(bookBankId), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('book-period-previous')));
    await tester.pumpAndSettle();
    await _scrollTo(tester, _total);
    expect(_line(bookBankId), findsNothing);
    expect(
      _inLine(_line(bookWalletId), find.text('−10.000$_nbsp₫')),
      findsOneWidget,
    );
    expect(_inLine(_total, find.text('−10.000$_nbsp₫')), findsOneWidget);
    expect(
      tester.widget<SummaryStrip>(find.byType(SummaryStrip)).expense,
      10000,
    );
  });

  testWidgets('a change of the ledger on the same range: the lines and '
      '"Tổng Chi" follow', (tester) async {
    final ledger = TestLedger(bookLedger());
    await _pumpSummary(tester, ledger: ledger);
    expect(_line(bookMomoId), findsNothing);

    ledger.emit(
      bookLedger([
        bookExpense,
        bookIncome,
        bookTransfer,
        bookFee,
        expense(
          'tx-momo',
          amount: vnd(50000),
          categoryId: bookFoodId,
          account: owned(bookMomoId),
          occurredOn: bookToday,
          occurredAt: localAt(bookToday, 10),
          createdBy: 'test-uid',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, _total);
    expect(
      _inLine(_line(bookMomoId), find.text('−50.000$_nbsp₫')),
      findsOneWidget,
    );
    expect(_inLine(_total, find.text('−445.300$_nbsp₫')), findsOneWidget);
    expect(
      tester.widget<SummaryStrip>(find.byType(SummaryStrip)).expense,
      445300,
    );
  });

  testWidgets('each line is one item for screen readers, not a button: '
      '"Ví: Chi 392.000 đồng", "âm" for a refund', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpSummary(
      tester,
      ledger: TestLedger(
        bookLedger([
          bookExpense,
          bookIncome,
          bookTransfer,
          bookFee,
          expense(
            'tx-refund',
            amount: vnd(-10000),
            categoryId: bookFoodId,
            account: owned(bookMomoId),
            occurredOn: bookToday,
            createdBy: 'test-uid',
          ),
        ]),
      ),
    );

    await _scrollTo(tester, _total);
    expect(
      tester.getSemantics(_line(bookWalletId)),
      isSemantics(
        label: 'Ví: Chi 392.000 đồng',
        isButton: false,
        hasTapAction: false,
      ),
    );
    expect(
      tester.getSemantics(_line(bookMomoId)).label,
      'MoMo: Chi âm 10.000 đồng',
    );
    expect(tester.getSemantics(_total).label, 'Tổng Chi: 385.300 đồng');
    expect(
      tester.getSemantics(find.text(vi.bookSummaryAccountsHeading)),
      isSemantics(isHeader: true),
    );
    semantics.dispose();
  });

  testWidgets('in English: "Ví: Expense 392,000 dong", "Total expense: …"', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpSummary(tester, locale: const Locale('en'));

    await _scrollTo(tester, _total);
    expect(find.text('Expense by account'), findsOneWidget);
    expect(
      tester.getSemantics(_line(bookWalletId)).label,
      'Ví: Expense 392,000 dong',
    );
    expect(tester.getSemantics(_total).label, 'Total expense: 395,300 dong');
    semantics.dispose();
  });

  for (final scale in [1.5, 2.0]) {
    testWidgets('${(scale * 100).round()}% text at 360 px: the name and the '
        'amount stack, a long name wraps, nothing overflows', (tester) async {
      const longName = 'Tài khoản tiết kiệm dài hạn của gia đình tại ngân hàng';
      await _pumpSummary(
        tester,
        textScale: scale,
        ledger: TestLedger(
          bookLedger(
            [
              bookExpense,
              bookIncome,
              bookTransfer,
              bookFee,
              expense(
                'tx-long',
                amount: vnd(123456789),
                categoryId: bookFoodId,
                account: owned('acc-long'),
                occurredOn: bookToday,
                createdBy: 'test-uid',
              ),
            ],
            [account('acc-long', name: longName)],
          ),
        ),
      );

      await _scrollTo(tester, _total);
      expect(tester.takeException(), isNull);
      final wallet = _line(bookWalletId);
      final name = _inLine(wallet, find.text('Ví'));
      final amount = _inLine(wallet, find.text('−392.000$_nbsp₫'));
      expect(
        tester.getBottomLeft(name).dy,
        lessThanOrEqualTo(tester.getTopLeft(amount).dy),
      );
      final long = _inLine(_line('acc-long'), find.text(longName));
      // Wrapped, on more than one line.
      expect(
        tester.getSize(long).height,
        greaterThan(tester.getSize(name).height),
      );
      expect(_inLine(_block, find.byType(FittedBox)), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('at 130% the name and the amount stay side by side', (
    tester,
  ) async {
    await _pumpSummary(tester, textScale: 1.3);

    await _scrollTo(tester, _total);
    final wallet = _line(bookWalletId);
    expect(
      tester.getTopLeft(_inLine(wallet, find.text('Ví'))).dx,
      lessThan(
        tester.getTopLeft(_inLine(wallet, find.text('−392.000$_nbsp₫'))).dx,
      ),
    );
    expect(
      tester.getTopLeft(_inLine(wallet, find.text('Ví'))).dy,
      tester.getTopLeft(_inLine(wallet, find.text('−392.000$_nbsp₫'))).dy,
    );
    expect(tester.takeException(), isNull);
  });

  test('the key of a line', () {
    expect(
      bookSummaryAccountKey(const AccountRef.owned('a')),
      const ValueKey('book-summary-account-a'),
    );
    expect(
      bookSummaryAccountKey(const AccountRef.privateFundOf('m')),
      const ValueKey('book-summary-account-pf-m'),
    );
  });

  group('the budget block (Story 10.2)', () {
    final budgetBlock = find.byKey(const ValueKey('book-summary-budget'));

    TestLedger withBudgets(List<Budget> budgets) => TestLedger(
      LedgerSnapshot(
        accounts: bookAccounts,
        categories: bookCategories,
        transactions: [bookExpense, bookIncome, bookTransfer, bookFee],
        budgets: budgets,
      ),
    );

    testWidgets('a period with a budget: the heading, the total row and a '
        'bar per budgeted category; no warning and no "Chưa đặt"', (
      tester,
    ) async {
      await _pumpSummary(
        tester,
        ledger: withBudgets([
          budget(bookFoodId, '2026-11', amount: vnd(300000)),
        ]),
      );
      await _scrollTo(tester, budgetBlock);
      expect(
        _inLine(budgetBlock, find.text(vi.budgetSummaryHeading)),
        findsOneWidget,
      );
      expect(
        _inLine(
          budgetBlock,
          find.text(vi.budgetSpentOfLimit('392.000$_nbsp₫', '300.000$_nbsp₫')),
        ),
        findsNWidgets(2),
        reason: 'the total row and the bar of Ăn uống',
      );
      expect(
        _inLine(budgetBlock, find.text(vi.budgetOver('92.000$_nbsp₫'))),
        findsNWidgets(2),
      );
      expect(
        find.byKey(const ValueKey('book-summary-budget-row-$bookFoodId')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('book-summary-budget-row-$bookFeeCategoryId'),
        ),
        findsNothing,
      );
      expect(find.text(vi.budgetNotSet), findsNothing);
      expect(
        find.text(vi.budgetSummaryOverOne('Ăn uống', '92.000$_nbsp₫')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a period without a budget: no block', (tester) async {
      await _pumpSummary(tester, ledger: withBudgets(const []));
      expect(budgetBlock, findsNothing);
      expect(find.text(vi.budgetSummaryHeading), findsNothing);
    });

    testWidgets('the previous period uses its own spend and a copied '
        'limit', (tester) async {
      await _pumpSummary(
        tester,
        ledger: TestLedger(
          LedgerSnapshot(
            accounts: bookAccounts,
            categories: bookCategories,
            transactions: [bookExpenseAt('tx-oct', _oct20, 9)],
            budgets: [budget(bookFoodId, '2026-09', amount: vnd(50000))],
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('book-period-previous')));
      await tester.pumpAndSettle();
      await _scrollTo(tester, budgetBlock);
      expect(
        _inLine(
          budgetBlock,
          find.text(vi.budgetSpentOfLimit('10.000$_nbsp₫', '50.000$_nbsp₫')),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('a range that is not a period (a year) hides the block while '
        'budgets exist', (tester) async {
      await _pumpSummary(
        tester,
        ledger: withBudgets([
          budget(bookFoodId, '2026-11', amount: vnd(300000)),
        ]),
      );
      expect(budgetBlock, findsOneWidget);
      ProviderScope.containerOf(tester.element(find.byType(BookSummary)))
          .read(bookSelectionProvider.notifier)
          .selectKind(ReportRangeKind.year);
      await tester.pumpAndSettle();
      expect(find.byType(BookSummary), findsOneWidget);
      expect(budgetBlock, findsNothing);
    });

    testWidgets('the block follows the Reports switch "Loại Giao dịch điều '
        'chỉnh"', (tester) async {
      await _pumpSummary(
        tester,
        ledger: TestLedger(
          LedgerSnapshot(
            accounts: bookAccounts,
            categories: bookCategories,
            transactions: [
              bookExpense,
              expense(
                'tx-adj',
                amount: vnd(100000),
                categoryId: bookFoodId,
                account: owned(bookWalletId),
                occurredOn: bookToday,
                origin: TransactionOrigin.adjustment,
              ),
            ],
            budgets: [budget(bookFoodId, '2026-11', amount: vnd(500000))],
          ),
        ),
      );
      await _scrollTo(tester, budgetBlock);
      expect(
        _inLine(
          budgetBlock,
          find.text(vi.budgetSpentOfLimit('492.000$_nbsp₫', '500.000$_nbsp₫')),
        ),
        findsNWidgets(2),
      );
      ProviderScope.containerOf(tester.element(find.byType(BookSummary)))
          .read(reportsSelectionProvider.notifier)
          .setExcludeAdjustments(true);
      await tester.pumpAndSettle();
      await _scrollTo(tester, budgetBlock);
      expect(
        _inLine(
          budgetBlock,
          find.text(vi.budgetSpentOfLimit('392.000$_nbsp₫', '500.000$_nbsp₫')),
        ),
        findsNWidgets(2),
      );
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('${(scale * 100).round()}% text: the block does not '
          'overflow', (tester) async {
        await _pumpSummary(
          tester,
          ledger: withBudgets([
            budget(bookFoodId, '2026-11', amount: vnd(300000)),
          ]),
          textScale: scale,
        );
        await _scrollTo(tester, budgetBlock);
        expect(budgetBlock, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
