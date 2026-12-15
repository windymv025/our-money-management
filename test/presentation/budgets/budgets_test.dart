import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultPeriodStartDay;
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/reports_menu.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

/// The label of the period of the test day (24/11/2026, periods from day 1).
const String _label = '2026-11';

const ValueKey<String> _tab = ValueKey('budget-tab');
const ValueKey<String> _edit = ValueKey('budget-edit');
const ValueKey<String> _amount = ValueKey('budget-form-amount');
const ValueKey<String> _save = ValueKey('budget-form-save');
const ValueKey<String> _reason = ValueKey('budget-form-save-reason');
const ValueKey<String> _copied = ValueKey('budget-form-copied');

String _money(int minor, {AppLanguage language = AppLanguage.vi}) =>
    formatMoney(vnd(minor), language);

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

Finder _row(String id) => find.byKey(ValueKey('budget-row-$id'));

/// The "spent / limit" text of a row with nothing spent.
Finder _limit(int limit, {int spent = 0}) =>
    find.text(_vi.budgetSpentOfLimit(_money(spent), _money(limit)));

MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  return server;
}

List<Map<String, Object?>> _budgets(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/budgets/'))
      server.document(path)!,
];

Map<String, Object?>? _doc(
  MemoryLedgerServer server,
  String categoryId,
  String label,
) => server.document(
  'households/$testHouseholdId/budgets/${budgetId(categoryId, label)}',
);

Future<void> _pump(
  WidgetTester tester,
  MemoryLedgerServer server,
  String location, {
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  int periodStartDay = defaultPeriodStartDay,
  double textScale = 1,
  Locale locale = fallbackLocale,
}) async {
  await pumpRecord(
    tester,
    server,
    location: location,
    textScale: textScale,
    locale: locale,
    households: FakeHouseholdRepository.owner(
      testHousehold(
        role: role,
        writeLocked: writeLocked,
        periodStartDay: periodStartDay,
      ),
    ),
  );
}

/// Opens the budget tab of the reports.
Future<void> _openTab(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  int periodStartDay = defaultPeriodStartDay,
  double textScale = 1,
  Locale locale = fallbackLocale,
}) async {
  await _pump(
    tester,
    server,
    '/reports',
    role: role,
    writeLocked: writeLocked,
    periodStartDay: periodStartDay,
    textScale: textScale,
    locale: locale,
  );
  await tester.tap(find.byKey(const ValueKey('reports-tab-budget')));
  await tester.pumpAndSettle();
}

String? _reasonText(WidgetTester tester) {
  final finder = find.byKey(_reason);
  return finder.evaluate().isEmpty ? null : tester.widget<Text>(finder).data;
}

bool _saveOn(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(_save)).onPressed != null;

String _saveLabel(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: find.byKey(_save), matching: find.byType(Text)),
    )
    .data!;

Future<void> _typeAmount(WidgetTester tester, String text) async {
  await tapShown(tester, find.byKey(_amount));
  await typeOnKeypad(tester, text);
}

void main() {
  group('the Ngân sách tab', () {
    testWidgets('the owner sees the period, "Sửa Ngân sách" and a row per '
        'top-level expense category: limits, "Chưa đặt", "Sao từ Kỳ trước"', (
      tester,
    ) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label));
      seedBudget(server, budget(travelId, '2026-09', amount: vnd(3000000)));
      await _openTab(tester, server);

      expect(find.byKey(_tab), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('budget-period'))).data,
        'Kỳ 11/2026',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('budget-period-range')))
            .data,
        '01/11/2026 – 30/11/2026',
      );
      expect(find.byKey(_edit), findsOneWidget);
      // The text button "Sửa" at the end of the period row, read "Sửa Ngân
      // sách" (Story 4.16).
      expect(find.text(_vi.budgetEditShort), findsOneWidget);
      expect(tester.getSemantics(find.byKey(_edit)).label, _vi.budgetEdit);
      expect(
        tester.getCenter(find.byKey(_edit)).dy,
        moreOrLessEquals(
          tester.getCenter(find.byKey(const ValueKey('budget-period'))).dy,
          epsilon: 24,
        ),
      );

      // Ăn uống has its own limit; Đi lại copies September's.
      expect(
        find.descendant(of: _row(foodId), matching: _limit(5000000)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _row(foodId),
          matching: find.byKey(const ValueKey('budget-bar-$foodId-copied')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: _row(travelId), matching: _limit(3000000)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _row(travelId),
          matching: find.text(_vi.budgetCopiedLabel),
        ),
        findsOneWidget,
      );
      // No row for a subcategory, a hidden or an income category.
      expect(_row(marketId), findsNothing);
      expect(_row(giftId), findsNothing);
      expect(_row(salaryId), findsNothing);
      // Nothing was written by showing a copied limit.
      expect(_budgets(server), hasLength(2));
    });

    testWidgets('periods from day 28: today (24/11) is in the period of '
        '2026-10, so its limits show and its edit link uses that label', (
      tester,
    ) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, '2026-10', amount: vnd(4000000)));
      seedBudget(server, budget(foodId, '2026-11', amount: vnd(9000000)));
      await _openTab(tester, server, periodStartDay: 28);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('budget-period'))).data,
        'Kỳ 10/2026',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('budget-period-range')))
            .data,
        '28/10/2026 – 27/11/2026',
      );
      expect(
        find.descendant(of: _row(foodId), matching: _limit(4000000)),
        findsOneWidget,
      );
      expect(_limit(9000000), findsNothing);
      await tapShown(tester, _row(foodId));
      expect(find.text('Kỳ 10/2026'), findsOneWidget);
      expect(find.text(_money(4000000)), findsNothing);
      expect(_saveOn(tester), isTrue);
    });

    testWidgets('a locked editor has no "Sửa Ngân sách"; the '
        'form shows the band and Save stays off', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label));
      await _openTab(
        tester,
        server,
        role: HouseholdRole.editor,
        writeLocked: true,
      );
      expect(find.byKey(_tab), findsOneWidget);
      expect(find.byKey(_edit), findsNothing);
      await _pump(
        tester,
        server,
        '/budgets/edit/$foodId/$_label',
        role: HouseholdRole.editor,
        writeLocked: true,
      );
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      expect(_saveOn(tester), isFalse);
      expect(_budgets(server), hasLength(1));
    });

    testWidgets('a category without a limit says "Chưa đặt"', (tester) async {
      await _openTab(tester, _seeded());
      expect(
        find.descendant(
          of: _row(foodId),
          matching: find.text(_vi.budgetNotSet),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _row(travelId),
          matching: find.text(_vi.budgetNotSet),
        ),
        findsOneWidget,
      );
    });

    testWidgets('an editor and a viewer see the limits and no "Sửa Ngân sách"; '
        'a locked editor is no owner', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label));
      for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
        await _openTab(tester, server, role: role);
        expect(find.byKey(_tab), findsOneWidget, reason: '$role');
        expect(
          find.descendant(of: _row(foodId), matching: _limit(5000000)),
          findsOneWidget,
        );
        expect(find.byKey(_edit), findsNothing, reason: '$role');
        // A row does nothing for them.
        await tester.tap(_row(foodId));
        await tester.pumpAndSettle();
        expect(find.byKey(_amount), findsNothing, reason: '$role');
      }
    });

    testWidgets('"Sửa Ngân sách" asks for an expense category, then opens its '
        'form; saving writes budgets/{budgetId} and the tab shows the limit', (
      tester,
    ) async {
      final server = _seeded();
      await _openTab(tester, server);
      await tapShown(tester, find.byKey(_edit));
      // The picker offers the top-level expense categories only.
      expect(
        find.byKey(const ValueKey('category-picker-$foodId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('category-picker-$travelId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('category-picker-$salaryId')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('category-picker-$travelId')));
      await tester.pumpAndSettle();

      // The full-screen child page: back arrow, no bottom bar.
      expect(find.text('Ngân sách Đi lại'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byKey(const ValueKey('bottom-nav')), findsNothing);
      expect(find.text('Đi lại'), findsWidgets);
      expect(find.text('Kỳ 11/2026'), findsOneWidget);
      expect(_saveOn(tester), isFalse);
      expect(_reasonText(tester), _vi.budgetAmountRequired);
      expect(find.byKey(_copied), findsNothing);

      await _typeAmount(tester, '5kk');
      expect(_saveOn(tester), isTrue);
      expect(_saveLabel(tester), 'Lưu · ${_money(5000000)}');
      await tapShown(tester, find.byKey(_save));

      final doc = _doc(server, travelId, _label)!;
      expect(doc['category_id'], travelId);
      expect(doc['period_label'], _label);
      expect(doc['amount'], 5000000);
      expect(doc['currency'], 'VND');
      expect(doc['created_by'], testUser.uid);
      // Back on the tab, the limit shows at once.
      expect(find.byKey(_tab), findsOneWidget);
      expect(
        find.descendant(of: _row(travelId), matching: _limit(5000000)),
        findsOneWidget,
      );
    });

    testWidgets('the owner taps a row to open its form', (tester) async {
      await _openTab(tester, _seeded());
      await tapShown(tester, _row(foodId));
      expect(find.text('Ngân sách Ăn uống'), findsOneWidget);
    });

    testWidgets('no expense category: a sentence, and the owner still has '
        'the button', (tester) async {
      final server = MemoryLedgerServer();
      await _openTab(tester, server);
      expect(find.byKey(const ValueKey('budget-empty')), findsOneWidget);
      expect(find.text(_vi.budgetNoCategories), findsOneWidget);
      // The empty state has its own button for the owner (Story 4.16).
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('budget-empty')),
          matching: find.text(_vi.budgetEmptyAction),
        ),
        findsOneWidget,
      );
    });

    testWidgets('in English', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, '2026-09'));
      await _openTab(tester, server, locale: const Locale('en'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text(en.budgetEditShort), findsOneWidget);
      expect(find.text(en.budgetCopiedLabel), findsOneWidget);
      expect(find.text(en.budgetNotSet), findsOneWidget);
      expect(find.text('Period 11/2026'), findsOneWidget);
    });

    testWidgets('200% text at 360 px does not overflow, vi and en', (
      tester,
    ) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, '2026-09'));
      for (final locale in const [Locale('vi'), Locale('en')]) {
        await _openTab(tester, server, textScale: 2, locale: locale);
        expect(tester.takeException(), isNull, reason: '$locale tab');
        await _pump(
          tester,
          server,
          '/budgets/edit/$foodId/$_label',
          textScale: 2,
          locale: locale,
        );
        await tapShown(tester, find.byKey(_amount));
        expect(tester.takeException(), isNull, reason: '$locale form');
      }
    });
  });

  group('against the real spend (Story 10.2)', () {
    void spend(
      MemoryLedgerServer server,
      String id,
      int minor, {
      String categoryId = foodId,
      CalendarDay? on,
      TransactionOrigin origin = TransactionOrigin.normal,
    }) => seedTransaction(
      server,
      expense(
        id,
        amount: vnd(minor),
        categoryId: categoryId,
        account: owned(walletId),
        occurredOn: on ?? CalendarDay(2026, 11, 10),
        origin: origin,
      ),
    );

    testWidgets('over: the summary, the total, the bar says "Vượt" and the '
        'order of the tab is as designed', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label, amount: vnd(1000000)));
      // A subcategory counts for its parent.
      spend(server, 'a', 1000000);
      spend(server, 'b', 600000, categoryId: marketId);
      await _openTab(tester, server);

      expect(
        _text(tester, 'budget-summary'),
        '1 Danh mục vượt Ngân sách: Ăn uống, vượt ${_money(600000)}',
      );
      expect(
        _text(tester, 'budget-bar-$foodId-amounts'),
        _vi.budgetSpentOfLimit(_money(1600000), _money(1000000)),
      );
      expect(
        _text(tester, 'budget-bar-$foodId-status'),
        _vi.budgetOver(_money(600000)),
      );
      // The icon comes with "Vượt": not colour alone.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('budget-bar-$foodId')),
          matching: find.byIcon(Symbols.error_rounded),
        ),
        findsOneWidget,
      );
      expect(
        _text(tester, 'budget-total-amounts'),
        _vi.budgetSpentOfLimit(_money(1600000), _money(1000000)),
      );
      expect(
        _text(tester, 'budget-total-status'),
        _vi.budgetOver(_money(600000)),
      );
      // Đi lại has no budget: "Chưa đặt", no bar.
      expect(
        find.descendant(
          of: _row(travelId),
          matching: find.text(_vi.budgetNotSet),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('budget-bar-$travelId-bar')),
        findsNothing,
      );

      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final order = [
        top(find.byKey(const ValueKey('budget-total'))),
        top(find.byKey(const ValueKey('scope-note'))),
        top(find.byKey(const ValueKey('budget-summary'))),
        top(find.byKey(const ValueKey('budget-bar-$foodId'))),
        top(_row(travelId)),
        top(find.byKey(const ValueKey('budget-view-toggle'))),
      ];
      expect(order, [...order]..sort());
      expect(find.text(_vi.scopeNoteLinePrivateFunds), findsOneWidget);
      // The first line of the tab, the total, starts high on a phone: under
      // the top bar and the tabs, no big button or switch before it (Story
      // 4.16).
      expect(top(find.byKey(const ValueKey('budget-total'))), lessThan(260));
      expect(find.text(_vi.budgetViewTable), findsOneWidget);
    });

    testWidgets('left, exactly on the limit, and no one over', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label, amount: vnd(1000000)));
      seedBudget(server, budget(travelId, _label, amount: vnd(500000)));
      spend(server, 'a', 800000);
      spend(server, 'b', 500000, categoryId: travelId);
      await _openTab(tester, server);
      expect(_text(tester, 'budget-summary'), _vi.budgetSummaryAllWithin);
      expect(
        _text(tester, 'budget-bar-$foodId-status'),
        _vi.budgetLeft(_money(200000)),
      );
      expect(
        _text(tester, 'budget-bar-$travelId-status'),
        _vi.budgetLeft(_money(0)),
      );
      expect(
        _text(tester, 'budget-total-status'),
        _vi.budgetLeft(_money(200000)),
      );
      expect(find.byIcon(Symbols.error_rounded), findsNothing);
    });

    testWidgets('several over: the count, the names and the total', (
      tester,
    ) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label, amount: vnd(1000000)));
      seedBudget(server, budget(travelId, _label, amount: vnd(500000)));
      spend(server, 'a', 1200000);
      spend(server, 'b', 700000, categoryId: travelId);
      await _openTab(tester, server);
      expect(
        _text(tester, 'budget-summary'),
        _vi.budgetSummaryOverMany(2, 'Ăn uống, Đi lại', _money(400000)),
      );
    });

    testWidgets('no budget in the period: "Chưa đặt Ngân sách cho Kỳ này" '
        'and no total', (tester) async {
      await _openTab(tester, _seeded());
      expect(_text(tester, 'budget-summary'), _vi.budgetSummaryNone);
      expect(find.byKey(const ValueKey('budget-total')), findsNothing);
      expect(find.byKey(const ValueKey('budget-view-toggle')), findsNothing);
    });

    testWidgets('a refund subtracts: the spend is negative', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label, amount: vnd(1000000)));
      spend(server, 'a', -200000);
      await _openTab(tester, server);
      expect(
        _text(tester, 'budget-bar-$foodId-amounts'),
        _vi.budgetSpentOfLimit(_money(-200000), _money(1000000)),
      );
      expect(
        _text(tester, 'budget-bar-$foodId-status'),
        _vi.budgetLeft(_money(1200000)),
      );
    });

    testWidgets('the reports switch "Loại Giao dịch điều chỉnh" applies and '
        'the tab says so', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label, amount: vnd(1000000)));
      spend(server, 'a', 300000);
      spend(server, 'adj', 400000, origin: TransactionOrigin.adjustment);
      await _openTab(tester, server);
      expect(
        _text(tester, 'budget-bar-$foodId-amounts'),
        _vi.budgetSpentOfLimit(_money(700000), _money(1000000)),
      );
      expect(find.byKey(const ValueKey('period-card-note')), findsNothing);
      await toggleReportsAdjustments(tester);
      expect(
        _text(tester, 'budget-bar-$foodId-amounts'),
        _vi.budgetSpentOfLimit(_money(300000), _money(1000000)),
      );
      expect(_text(tester, 'period-card-note'), _vi.reportsAdjustmentsExcluded);
    });

    testWidgets('‹ shows the period before: its days, its spend and its '
        'copied limit; › comes back', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, '2026-09', amount: vnd(800000)));
      seedBudget(server, budget(foodId, _label, amount: vnd(2000000)));
      spend(server, 'now', 100000);
      spend(server, 'old', 900000, on: CalendarDay(2026, 10, 12));
      await _openTab(tester, server);
      expect(_text(tester, 'budget-period'), 'Kỳ 11/2026');

      await tapShown(
        tester,
        find.byKey(const ValueKey('budget-period-previous')),
      );
      expect(_text(tester, 'budget-period'), 'Kỳ 10/2026');
      expect(_text(tester, 'budget-period-range'), '01/10/2026 – 31/10/2026');
      expect(
        _text(tester, 'budget-bar-$foodId-amounts'),
        _vi.budgetSpentOfLimit(_money(900000), _money(800000)),
      );
      expect(
        find.byKey(const ValueKey('budget-bar-$foodId-copied')),
        findsOneWidget,
      );
      expect(
        _text(tester, 'budget-bar-$foodId-status'),
        _vi.budgetOver(_money(100000)),
      );
      // Editing opens the form of the period shown.
      await tapShown(tester, _row(foodId));
      expect(find.text('Kỳ 10/2026'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tapShown(tester, find.byKey(const ValueKey('budget-period-next')));
      expect(_text(tester, 'budget-period'), 'Kỳ 11/2026');
      expect(
        _text(tester, 'budget-bar-$foodId-amounts'),
        _vi.budgetSpentOfLimit(_money(100000), _money(2000000)),
      );
    });

    testWidgets('"Xem dạng bảng" shows Danh mục · Hạn mức · Đã chi · '
        'Còn/Vượt and "Xem dạng thanh" goes back', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label, amount: vnd(1000000)));
      spend(server, 'a', 1250000);
      await _openTab(tester, server);
      await tapShown(tester, find.byKey(const ValueKey('budget-view-toggle')));
      expect(find.byKey(const ValueKey('budget-table')), findsOneWidget);
      expect(find.byKey(const ValueKey('budget-bar-$foodId')), findsNothing);
      for (final header in [
        _vi.budgetTableCategory,
        _vi.budgetTableLimit,
        _vi.budgetTableSpent,
        _vi.budgetTableRemaining,
      ]) {
        expect(find.text(header), findsOneWidget);
      }
      expect(_text(tester, 'budget-table-$foodId-name'), 'Ăn uống');
      expect(
        _text(tester, 'budget-table-$foodId-status'),
        _vi.budgetOver(_money(250000)),
      );
      expect(
        _text(tester, 'budget-table-total-status'),
        _vi.budgetOver(_money(250000)),
      );
      expect(find.text(_vi.budgetViewBars), findsOneWidget);
      await tapShown(tester, find.byKey(const ValueKey('budget-view-toggle')));
      expect(find.byKey(const ValueKey('budget-table')), findsNothing);
      expect(find.byKey(const ValueKey('budget-bar-$foodId')), findsOneWidget);
    });

    testWidgets('200% text, vi and en: bars and table do not overflow', (
      tester,
    ) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label, amount: vnd(1000000)));
      seedBudget(server, budget(travelId, _label, amount: vnd(500000)));
      spend(server, 'a', 1600000);
      for (final locale in const [Locale('vi'), Locale('en')]) {
        await _openTab(tester, server, textScale: 2, locale: locale);
        expect(tester.takeException(), isNull, reason: '$locale bars');
        // The list is lazy: the toggle below it is built once scrolled to.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('budget-view-toggle')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tapShown(
          tester,
          find.byKey(const ValueKey('budget-view-toggle')),
        );
        expect(tester.takeException(), isNull, reason: '$locale table');
      }
    });
  });

  group('the budget form', () {
    testWidgets('a period without a limit offers the previous one: tapping '
        '"Sao từ Kỳ trước" fills the field; saving makes a document for this '
        'period only', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, '2026-10', amount: vnd(3000000)));
      await _pump(tester, server, '/budgets/edit/$foodId/$_label');
      expect(find.byKey(_copied), findsOneWidget);
      expect(find.text(_vi.budgetCopiedFrom(_money(3000000))), findsOneWidget);
      expect(_saveOn(tester), isFalse);

      await tapShown(tester, find.byKey(_copied));
      expect(_saveOn(tester), isTrue);
      expect(_saveLabel(tester), 'Lưu · ${_money(3000000)}');
      // Edit the copied value before saving.
      await _typeAmount(tester, '+1kk');
      expect(_saveLabel(tester), 'Lưu · ${_money(4000000)}');
      await tapShown(tester, find.byKey(_save));

      expect(_doc(server, foodId, _label)!['amount'], 4000000);
      expect(
        _doc(server, foodId, '2026-10')!['amount'],
        3000000,
        reason: 'the previous period keeps its limit',
      );
      expect(_budgets(server), hasLength(2));
    });

    testWidgets('a period with its own limit starts on it, has no copied '
        'line, and saving changes the same document', (tester) async {
      final server = _seeded();
      seedBudget(server, budget(foodId, _label));
      seedBudget(server, budget(foodId, '2026-10', amount: vnd(3000000)));
      await _pump(tester, server, '/budgets/edit/$foodId/$_label');
      expect(find.byKey(_copied), findsNothing);
      expect(_saveLabel(tester), 'Lưu · ${_money(5000000)}');
      expect(_saveOn(tester), isTrue);

      await tapShown(tester, find.byKey(_amount));
      // Clear the typed expression with the keypad, then type a new one.
      await tester.longPress(
        find.byKey(const ValueKey('keypad-key-backspace')),
      );
      await tester.pumpAndSettle();
      await typeOnKeypad(tester, '6kk');
      await tapShown(tester, find.byKey(_save));

      expect(_budgets(server), hasLength(2));
      expect(_doc(server, foodId, _label)!['amount'], 6000000);
      expect(_doc(server, foodId, _label)!['write_op'], 'update');
    });

    testWidgets('closing with unsaved changes asks "Bỏ thay đổi?"; keep '
        'editing stays, discard leaves without writing', (tester) async {
      final server = _seeded();
      await _pump(tester, server, '/budgets/edit/$foodId/$_label');
      await _typeAmount(tester, '7kk');

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text(_vi.discardChangesTitle), findsOneWidget);
      await tester.tap(find.text(_vi.discardChangesKeepEditing));
      await tester.pumpAndSettle();
      expect(find.byKey(_amount), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_vi.discardChangesDiscard));
      await tester.pumpAndSettle();
      expect(find.byKey(_amount), findsNothing);
      expect(_budgets(server), isEmpty);
    });

    testWidgets('closing an untouched form asks nothing', (tester) async {
      await _pump(tester, _seeded(), '/budgets/edit/$foodId/$_label');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text(_vi.discardChangesTitle), findsNothing);
      expect(find.byKey(_amount), findsNothing);
    });

    testWidgets('0 and a missing limit keep Save off and say why', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(tester, server, '/budgets/edit/$foodId/$_label');
      expect(_reasonText(tester), _vi.budgetAmountRequired);
      await _typeAmount(tester, '0');
      expect(_saveOn(tester), isFalse);
      expect(_reasonText(tester), isNotNull);
      expect(_budgets(server), isEmpty);
    });

    testWidgets('a person who is not the owner is stopped: the band, Save '
        'off, nothing written', (tester) async {
      final server = _seeded();
      for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
        await _pump(
          tester,
          server,
          '/budgets/edit/$foodId/$_label',
          role: role,
        );
        expect(
          find.byType(WriteAccessLostBand),
          findsOneWidget,
          reason: '$role',
        );
        await _typeAmount(tester, '5kk');
        expect(_saveOn(tester), isFalse, reason: '$role');
      }
      expect(_budgets(server), isEmpty);
    });

    testWidgets('an income category, or one that is gone, has no form', (
      tester,
    ) async {
      final server = _seeded();
      for (final id in [salaryId, 'cat-missing']) {
        await _pump(tester, server, '/budgets/edit/$id/$_label');
        expect(
          find.byKey(const ValueKey('budget-form-gone')),
          findsOneWidget,
          reason: id,
        );
        expect(find.byType(AmountKeypad), findsNothing);
      }
    });
  });

  testWidgets('budget tab compact light golden', (tester) async {
    final server = _seeded();
    seedBudget(server, budget(foodId, _label));
    seedBudget(server, budget(travelId, '2026-09', amount: vnd(3000000)));
    await _openTab(tester, server);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/budget_list_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
