import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/carry_over_row.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/common/summary_strip.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';

/// 1.000.000 ₫ income and 400.000 ₫ expense in the period before the
/// matrix one: 600.000 ₫ left to carry.
final List<Transaction> _october = [
  income(
    'tx-oct-in',
    amount: vnd(1000000),
    categoryId: bookSalaryId,
    occurredOn: CalendarDay(2026, 10, 20),
    occurredAt: localAt(CalendarDay(2026, 10, 20), 9),
    createdBy: 'test-uid',
  ),
  expense(
    'tx-oct-out',
    amount: vnd(400000),
    categoryId: bookFoodId,
    occurredOn: CalendarDay(2026, 10, 21),
    occurredAt: localAt(CalendarDay(2026, 10, 21), 9),
    createdBy: 'test-uid',
  ),
];

TestLedger _ledger({bool withOctober = true}) => TestLedger(
  bookLedger([
    bookExpense,
    bookIncome,
    bookTransfer,
    bookFee,
    if (withOctober) ..._october,
  ]),
);

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

Future<void> _show(WidgetTester tester, String view) async {
  await tester.tap(find.byKey(ValueKey('book-view-$view')));
  await tester.pumpAndSettle();
}

final Finder _row = find.byKey(carryOverRowKey);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('off by default: no row, the card holds the period only', (
    tester,
  ) async {
    await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
    expect(_row, findsNothing);
    expect(
      tester.widget<SummaryStrip>(find.byType(SummaryStrip)).carryOver,
      isNull,
    );
    expect(find.text(_vnd(4604700)), findsOneWidget);
  });

  testWidgets('on: "Chuyển từ Kỳ trước" under the Period card in Ngày, Lịch '
      'and Tổng kết; Còn lại holds it, Thu and Chi do not', (tester) async {
    await pumpBook(
      tester,
      ledger: _ledger(),
      size: tallCompactSize,
      households: FakeHouseholdRepository.owner(
        testHousehold(carryOverEnabled: true),
      ),
    );
    for (final view in ['day', 'calendar', 'summary']) {
      await _show(tester, view);
      expect(_row, findsOneWidget, reason: view);
      expect(
        find.descendant(of: _row, matching: find.text(vi.bookCarryOverLabel)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _row, matching: find.text(_vnd(600000))),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _row, matching: find.byType(InkWell)),
        findsNothing,
      );
      final card = tester.widget<SummaryStrip>(find.byType(SummaryStrip));
      expect(card.carryOver, 600000);
      // Outside the day blocks, above the first one (Story 4.13).
      expect(
        find.descendant(of: find.byType(DayGroup), matching: _row),
        findsNothing,
      );
      expect(card.income, 5000000);
      expect(card.expense, 395300);
      expect(find.text(_vnd(5204700)), findsOneWidget, reason: view);
    }
  });

  testWidgets('on: Tuần and Tháng show no carried amount', (tester) async {
    await pumpBook(
      tester,
      ledger: _ledger(),
      size: tallCompactSize,
      households: FakeHouseholdRepository.owner(
        testHousehold(carryOverEnabled: true),
      ),
    );
    for (final view in ['week', 'month']) {
      await _show(tester, view);
      expect(_row, findsNothing, reason: view);
    }
  });

  testWidgets('on, but nothing before the first period: no row and the '
      'card is as it was', (tester) async {
    await pumpBook(
      tester,
      ledger: _ledger(withOctober: false),
      size: tallCompactSize,
      households: FakeHouseholdRepository.owner(
        testHousehold(carryOverEnabled: true),
      ),
    );
    expect(_row, findsNothing);
    expect(find.text(_vnd(4604700)), findsOneWidget);
  });

  testWidgets('a viewer sees it too: it is a household setting', (
    tester,
  ) async {
    await pumpBook(
      tester,
      ledger: _ledger(),
      size: tallCompactSize,
      households: FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.viewer, carryOverEnabled: true),
      ),
    );
    expect(_row, findsOneWidget);
  });
}
