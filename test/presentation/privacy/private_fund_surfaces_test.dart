import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/private_fund_household.dart';

// Story 6.4 (FR-10, CR-3): two members of one household, each on their own
// device. Minh, the owner, never sees anything of Lan's private fund on any
// surface (no row, name, note or amount), only the transfers into and out
// of it as "Tài khoản riêng của Lan" with the badge; Lan sees all of it. The
// note "Không gồm Tài khoản riêng của người khác" is always there.

/// A compact window tall enough to build every section of Home and S24.
const Size _tallerCompactSize = Size(360, 2400);

/// An expanded window tall enough to build every row of S14 and S26.
const Size _tallerExpandedSize = Size(1280, 1600);

/// [minor] VND as the user reads it, without sign or symbol: "4.321.000".
String _number(int minor) =>
    formatMoneyNumber(Money(minor, 'VND'), AppLanguage.vi);

/// [minor] VND as shown without a sign: "7.850.000 ₫".
String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

/// Every text of the screen: what each [Text], [RichText] and
/// [EditableText] shows (offstage ones included), each [Semantics] label,
/// value, hint and tooltip, and every node of the semantics tree when it
/// is on.
List<String> _screenTexts(WidgetTester tester) {
  final texts = <String>[];
  void add(String? text) {
    if (text != null && text.isNotEmpty) texts.add(text);
  }

  for (final widget in tester.widgetList<Text>(
    find.byType(Text, skipOffstage: false),
  )) {
    add(widget.data);
    add(widget.textSpan?.toPlainText());
    add(widget.semanticsLabel);
  }
  for (final widget in tester.widgetList<RichText>(
    find.byType(RichText, skipOffstage: false),
  )) {
    add(widget.text.toPlainText());
  }
  for (final widget in tester.widgetList<EditableText>(
    find.byType(EditableText, skipOffstage: false),
  )) {
    add(widget.controller.text);
  }
  for (final widget in tester.widgetList<Semantics>(
    find.byType(Semantics, skipOffstage: false),
  )) {
    final properties = widget.properties;
    add(properties.label);
    add(properties.value);
    add(properties.hint);
    add(properties.tooltip);
  }
  bool visit(SemanticsNode node) {
    add(node.label);
    add(node.value);
    add(node.hint);
    add(node.tooltip);
    node.visitChildren(visit);
    return true;
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return texts;
}

/// Expects the screen to show nothing of Lan's private fund: not its name,
/// a note or a template name of it, nor one of its amounts or a total that
/// holds them as the app writes them. What the user [typed] in a field is
/// left out.
void _expectSealed(WidgetTester tester, String where, {String? typed}) {
  final forbidden = [
    ...privateTexts,
    for (final amount in [...privateAmounts, ...combinedAmounts])
      _number(amount),
  ];
  for (final raw in _screenTexts(tester)) {
    final text = typed == null ? raw : raw.replaceAll(typed, '');
    for (final word in forbidden) {
      expect(text, isNot(contains(word)), reason: '$where: "$raw"');
    }
  }
}

/// The income and expense of the only Period card (Home, reports) or totals
/// strip (the book) on screen.
({int income, int expense}) _periodCard(WidgetTester tester) {
  final cards = tester.widgetList<PeriodCard>(find.byType(PeriodCard));
  if (cards.isNotEmpty) {
    final card = cards.single;
    return (income: card.income, expense: card.expense);
  }
  final strip = tester
      .widgetList<SummaryStrip>(find.byType(SummaryStrip))
      .single;
  return (income: strip.income, expense: strip.expense);
}

Finder _inside(Finder parent, Finder matching) =>
    find.descendant(of: parent, matching: matching);

/// Scrolls [finder] into view, taps it and lets the app settle.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the filter sheet or popover and taps its row [row].
Future<void> _openFilterRow(WidgetTester tester, String row) async {
  await _tap(tester, find.byKey(const ValueKey('book-filter-button')));
  await _tap(tester, find.byKey(ValueKey('book-filter-row-$row')));
}

/// Every option of the open filter sheet, by its key name.
List<String> _filterOptions(WidgetTester tester) => [
  for (final element
      in find
          .byWidgetPredicate(
            (widget) => switch (widget.key) {
              ValueKey<String>(:final value) => value.startsWith(
                'book-filter-option-',
              ),
              _ => false,
            },
          )
          .evaluate())
    (element.widget.key! as ValueKey<String>).value.substring(
      'book-filter-option-'.length,
    ),
];

void main() {
  late PrivateFundHousehold household;
  late AppLocalizations vi;

  setUpAll(() async {
    household = await PrivateFundHousehold.build();
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  /// The shell at [location] on Minh's device, as the owner.
  Future<void> pumpMinh(
    WidgetTester tester, {
    String location = '/home',
    Size size = _tallerCompactSize,
  }) => pumpBook(
    tester,
    ledger: TestLedger(household.minhSnapshot),
    location: location,
    size: size,
  );

  /// The shell at [location] on Lan's device, as an editor.
  Future<void> pumpLan(
    WidgetTester tester, {
    String location = '/home',
    Size size = _tallerCompactSize,
  }) => pumpBook(
    tester,
    ledger: TestLedger(household.lanSnapshot),
    location: location,
    size: size,
    role: HouseholdRole.editor,
  );

  String toLan() => 'Techcombank → ${vi.bookPrivateFundOf('Lan')}';
  String fromLan() => '${vi.bookPrivateFundOf('Lan')} → Techcombank';

  group("Minh's device", () {
    testWidgets('Home: the Period card counts only the shared income and '
        'expense and has the note; Số dư, recent transactions and templates '
        'show nothing of the fund; the transfers read "Tài khoản riêng của '
        'Lan" '
        'with the badge', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester);

      final card = _periodCard(tester);
      expect(card.income, sharedIncome);
      expect(card.expense, sharedExpense);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
      expect(find.text(sharedTemplateName), findsOneWidget);
      expect(find.text(_money(bankBalance)), findsWidgets);
      for (final (id, title) in [
        (household.transferInId, toLan()),
        (household.transferOutId, fromLan()),
      ]) {
        final row = homeRecentRow(id);
        expect(_inside(row, find.text(title)), findsOneWidget, reason: id);
        expect(
          _inside(row, find.byType(PrivateFundBadge)),
          findsOneWidget,
          reason: id,
        );
      }
      expect(homeRecentRow(household.privateIncomeId), findsNothing);
      expect(homeRecentRow(household.privateExpenseId), findsNothing);
      _expectSealed(tester, 'Home');
      semantics.dispose();
    });

    testWidgets('the book, in every view, shows nothing of the fund; the day '
        'list has both transfers with the badge, and the Period card has '
        'the note and only the shared totals', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester, location: '/book', size: tallCompactSize);

      final card = _periodCard(tester);
      expect(card.income, sharedIncome);
      expect(card.expense, sharedExpense);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
      for (final (id, title) in [
        (household.transferInId, toLan()),
        (household.transferOutId, fromLan()),
      ]) {
        await scrollBookTo(tester, bookRow(id));
        expect(_inside(bookRow(id), find.text(title)), findsOneWidget);
        expect(
          _inside(bookRow(id), find.byType(PrivateFundBadge)),
          findsOneWidget,
        );
      }
      expect(bookRow(household.privateIncomeId), findsNothing);
      expect(bookRow(household.privateExpenseId), findsNothing);
      _expectSealed(tester, 'Sổ › Ngày');

      for (final mode in ['week', 'month', 'summary', 'calendar']) {
        await _tap(tester, find.byKey(ValueKey('book-view-$mode')));
        _expectSealed(tester, 'Sổ › $mode');
      }
      semantics.dispose();
    });

    testWidgets('searching the note of her income finds nothing; the money '
        'account filter offers no private fund', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester, location: '/book', size: tallCompactSize);

      await _tap(tester, find.byKey(const ValueKey('book-search-button')));
      await tester.enterText(
        find.byKey(const ValueKey('book-search')),
        privateIncomeNote,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('book-no-match')), findsOneWidget);
      expect(bookRow(household.privateIncomeId), findsNothing);
      _expectSealed(tester, 'search', typed: privateIncomeNote);
      await tester.tap(find.byKey(const ValueKey('book-search-clear')));
      await tester.pumpAndSettle();

      await _openFilterRow(tester, 'accounts');
      final options = _filterOptions(tester);
      expect(options, contains(bookBankId));
      expect(options, isNot(contains(secretFundId)));
      expect(options, isNot(contains('type-fund')));
      // No option is a private fund, by name or by "Tài khoản riêng".
      for (final option in options) {
        final labels = tester.widgetList<Text>(
          _inside(
            find.byKey(ValueKey('book-filter-option-$option')),
            find.byType(Text),
          ),
        );
        for (final label in labels) {
          expect(label.data, isNot(contains(vi.privateFundBadge)));
        }
      }
      _expectSealed(tester, 'filter Tài khoản tiền');
      // The "Quỹ" row has none of her private funds either.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('book-filter-row-funds')));
      expect(_filterOptions(tester), isNot(contains(secretFundId)));
      expect(_filterOptions(tester), isNot(contains('type-fund')));
      _expectSealed(tester, 'filter Quỹ');
      semantics.dispose();
    });

    testWidgets('S14 without and with a filter: nothing of the fund, the '
        'note under the totals of the results', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester, location: '/book', size: _tallerExpandedSize);

      expect(find.byKey(const ValueKey('book-table')), findsOneWidget);
      expect(find.text(toLan()), findsOneWidget);
      expect(find.text(fromLan()), findsOneWidget);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
      _expectSealed(tester, 'S14');

      await _openFilterRow(tester, 'accounts');
      expect(_filterOptions(tester), isNot(contains(secretFundId)));
      await _tap(
        tester,
        find.byKey(const ValueKey('book-filter-option-$bookBankId')),
      );
      await _tap(tester, find.byKey(const ValueKey('book-filter-done')));

      // Filtered on one account: its card, with the note under it.
      expect(find.byKey(const ValueKey('book-account-card')), findsOneWidget);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
      expect(find.text(toLan()), findsOneWidget);
      expect(find.text(fromLan()), findsOneWidget);
      _expectSealed(tester, 'S14 filtered');
      semantics.dispose();
    });

    for (final (name, id) in [
      ('into', () => household.transferInId),
      ('out of', () => household.transferOutId),
    ]) {
      testWidgets(
        'S12 of the transfer $name the fund: "Tài khoản riêng của Lan" '
        'with the badge, its edit history shows nothing of the fund',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpMinh(
            tester,
            location: AppRoutes.transactionDetail(AppDestination.book, id()),
            size: tallCompactSize,
          );

          final detail = find.byKey(const ValueKey('transaction-detail'));
          expect(detail, findsOneWidget);
          expect(
            _inside(detail, find.text(vi.bookPrivateFundOf('Lan'))),
            findsWidgets,
          );
          expect(_inside(detail, find.byType(PrivateFundBadge)), findsWidgets);
          expect(find.byKey(const ValueKey('edit-history')), findsOneWidget);
          expect(find.byKey(const ValueKey('edit-history-create')), findsOne);
          _expectSealed(tester, 'S12 $name');
          semantics.dispose();
        },
      );
    }

    testWidgets("Minh's edit of the transfer into the fund is in its history, "
        'with nothing else of the fund', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(
        tester,
        location: AppRoutes.transactionDetail(
          AppDestination.book,
          household.transferInId,
        ),
        size: tallCompactSize,
      );

      final history = find.byKey(const ValueKey('edit-history'));
      expect(
        _inside(history, find.textContaining(_number(transferInBefore))),
        findsWidgets,
      );
      _expectSealed(tester, 'S12 history');
      semantics.dispose();
    });

    testWidgets('S31 templates: the shared template, nothing of the fund', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester, location: AppRoutes.templates);

      expect(find.text(sharedTemplateName), findsOneWidget);
      expect(find.text(privateTemplateName), findsNothing);
      _expectSealed(tester, 'S31');
      semantics.dispose();
    });

    testWidgets('S29 funds: no private fund, nothing of the fund', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester, location: AppRoutes.funds);

      expect(find.text(secretFundName), findsNothing);
      expect(find.byType(PrivateFundBadge), findsNothing);
      _expectSealed(tester, 'S29');
      semantics.dispose();
    });

    testWidgets('S24: only Techcombank, its balance with both transfers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester, location: AppRoutes.accounts);

      final card = find.byKey(const ValueKey('account-card-$bookBankId'));
      expect(card, findsOneWidget);
      expect(_inside(card, find.text(_money(bankBalance))), findsOneWidget);
      expect(
        find.byKey(const ValueKey('account-card-$secretFundId')),
        findsNothing,
      );
      expect(find.byType(PrivateFundBadge), findsNothing);
      _expectSealed(tester, 'S24');
      semantics.dispose();
    });

    testWidgets('S26 of Techcombank: the balance holds both transfers, rows '
        'read "Tài khoản riêng của Lan", nothing else of the fund', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(
        tester,
        location: AppRoutes.accountDetail(AppDestination.accounts, bookBankId),
        size: _tallerExpandedSize,
      );

      expect(
        _inside(
          find.byKey(const ValueKey('account-detail-balance')),
          find.text(_money(bankBalance)),
        ),
        findsOneWidget,
      );
      for (final id in [household.transferInId, household.transferOutId]) {
        final row = find.byKey(ValueKey('account-detail-tx-$id'));
        expect(row, findsOneWidget, reason: id);
        expect(_inside(row, find.byType(PrivateFundBadge)), findsOneWidget);
      }
      _expectSealed(tester, 'S26');
      semantics.dispose();
    });

    testWidgets('reports, on every tab and kind: only the shared totals, '
        'the note, nothing of the fund', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpMinh(tester, location: '/reports', size: tallCompactSize);

      final card = _periodCard(tester);
      expect(card.income, sharedIncome);
      expect(card.expense, sharedExpense);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
      // Chi · Thu are the cells of the strip, on Danh mục only (Story 4.16):
      // pick the kind there, then visit the other tabs.
      for (final kind in ['income', 'expense']) {
        await _tap(
          tester,
          find.byKey(const ValueKey('reports-breakdown-category')),
        );
        final segment = find.byKey(ValueKey('reports-kind-$kind'));
        expect(segment, findsOneWidget, reason: 'category › $kind');
        await _tap(tester, segment);
        _expectSealed(tester, 'Báo cáo › category › $kind');
        for (final tab in ReportsTab.values.skip(1)) {
          await _tap(
            tester,
            find.byKey(ValueKey('reports-breakdown-${tab.name}')),
          );
          _expectSealed(tester, 'Báo cáo › ${tab.name} › $kind');
        }
      }
      // The chart of the expense by category, as a table.
      await _tap(
        tester,
        find.byKey(const ValueKey('reports-breakdown-category')),
      );
      await _tap(tester, find.byKey(const ValueKey('reports-kind-expense')));
      await _tap(tester, find.byKey(const ValueKey('reports-chart-toggle')));
      expect(find.byKey(const ValueKey('reports-chart-table')), findsOneWidget);
      _expectSealed(tester, 'Báo cáo › table');
      semantics.dispose();
    });
  });

  group("Lan's device", () {
    testWidgets('Home and the book: the Period card holds her own income and '
        'expense, still with the note; her rows name her fund', (tester) async {
      await pumpLan(tester);

      var card = _periodCard(tester);
      expect(card.income, sharedIncome + privateIncome);
      expect(card.expense, sharedExpense + privateExpense);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);

      await pumpLan(tester, location: '/book', size: tallCompactSize);
      card = _periodCard(tester);
      expect(card.income, sharedIncome + privateIncome);
      expect(card.expense, sharedExpense + privateExpense);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
      for (final id in [
        household.privateIncomeId,
        household.privateExpenseId,
        household.transferInId,
        household.transferOutId,
      ]) {
        await scrollBookTo(tester, bookRow(id));
        expect(
          _inside(bookRow(id), find.textContaining(secretFundName)),
          findsWidgets,
          reason: id,
        );
      }
      expect(find.textContaining(vi.bookPrivateFundOf('Lan')), findsNothing);
    });

    testWidgets('S24: her fund by its name with the badge', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpLan(tester, location: AppRoutes.accounts);

      final card = find.byKey(const ValueKey('account-card-$secretFundId'));
      expect(card, findsOneWidget);
      expect(_inside(card, find.text(secretFundName)), findsOneWidget);
      expect(_inside(card, find.byType(PrivateFundBadge)), findsOneWidget);
      expect(
        _inside(card, find.text(_money(secretFundBalance))),
        findsOneWidget,
      );
      // The check Minh's surfaces pass finds the fund here.
      final texts = _screenTexts(tester);
      expect(texts.where((text) => text.contains(secretFundName)), isNotEmpty);
      expect(
        texts.where((text) => text.contains(_number(secretFundBalance))),
        isNotEmpty,
      );
      semantics.dispose();
    });

    testWidgets("reports: her totals differ from Minh's by exactly her "
        'income and expense, still with the note', (tester) async {
      await pumpLan(tester, location: '/reports', size: tallCompactSize);

      final card = _periodCard(tester);
      expect(card.income - sharedIncome, privateIncome);
      expect(card.expense - sharedExpense, privateExpense);
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
    });
  });

  test("note suggestions: Minh's ledger gives none of Lan's private notes, "
      "Lan's gives them", () {
    List<String> texts(LedgerSnapshot snapshot) => [
      for (final suggestion in harvestNoteSuggestions(
        snapshot: snapshot,
        stored: const [],
        householdId: testHouseholdId,
        newId: () => 'suggestion',
      ))
        suggestion.text,
    ];

    final minh = texts(household.minhSnapshot);
    expect(minh, contains(sharedIncomeNote));
    expect(minh, isNot(contains(privateIncomeNote)));
    expect(minh, isNot(contains(privateExpenseNote)));
    expect(
      texts(household.lanSnapshot),
      containsAll([privateIncomeNote, privateExpenseNote]),
    );
  });

  testWidgets('a household without any private fund: Home still has the '
      'note', (tester) async {
    await pumpBook(
      tester,
      location: '/home',
      ledger: TestLedger(
        LedgerSnapshot(
          accounts: [account(bookBankId, name: 'Techcombank')],
          categories: bookCategories,
          transactions: [bookIncome],
        ),
      ),
    );

    expect(find.text(vi.scopeNoteLine), findsOneWidget);
    expect(find.byType(PrivateFundBadge), findsNothing);
  });
}
