import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';
import '../../support/sync_issues_fixtures.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

final Finder _table = find.byType(BookTable);

String _money(int minor, AmountTone tone) =>
    formatSignedMoney(Money(minor, 'VND'), tone, AppLanguage.vi);

/// [matching] in the table card (not the Period card above it).
Finder _inTable(Finder matching) => find.descendant(
  of: find.descendant(of: _table, matching: find.byType(DecoratedSliver)),
  matching: matching,
);

/// [count] expenses today with the notes `n0` (newest) to `n<count-1>`.
List<Transaction> _numbered(int count) => [
  for (var i = 0; i < count; i++)
    expense(
      'row-${i.toString().padLeft(2, '0')}',
      amount: vnd(1000 + i),
      categoryId: bookFoodId,
      account: owned(bookWalletId),
      occurredOn: bookToday,
      occurredAt: localAt(bookToday, 23, 59).subtract(Duration(minutes: i)),
      note: 'n$i',
    ),
];

/// The note of the row with the focus ring on, or `null` when none has it.
String? _focusedNote(WidgetTester tester) {
  final rings = find.byWidgetPredicate(
    (widget) => widget is FocusRing && (widget.focused ?? false),
  );
  if (rings.evaluate().isEmpty) return null;
  final texts = tester.widgetList<Text>(
    find.descendant(of: rings.first, matching: find.byType(Text)),
  );
  for (final text in texts) {
    final data = text.data;
    if (data != null && RegExp(r'^n\d+$').hasMatch(data)) return data;
  }
  return null;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('expanded: the Period card, then the table with its caption, '
      'heading cells and one row per transaction, newest first', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester, size: expandedSize);

    expect(_table, findsOneWidget);
    expect(find.byType(TransactionRow), findsNothing);
    expect(find.byType(SummaryStrip), findsOneWidget);
    // The caption is read, not shown.
    expect(
      find.text('Giao dịch · 01/11/2026 – 30/11/2026 · mới nhất trước'),
      findsNothing,
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('book-table-caption'))),
      isSemantics(
        label: 'Giao dịch · 01/11/2026 – 30/11/2026 · mới nhất trước',
      ),
    );
    for (final heading in [
      vi.recordCategoryLabel,
      vi.recordAccountLabel,
      vi.recordNoteLabel,
      vi.bookColumnAmount,
    ]) {
      final cell = find.descendant(
        of: find.byKey(const ValueKey('book-table-heading')),
        matching: find.text(heading),
      );
      expect(cell, findsOneWidget, reason: heading);
      expect(tester.getSemantics(cell), isSemantics(isHeader: true));
    }
    // Three rows (the fee is on its transfer), newest first.
    // One band over them.
    expect(find.byType(DayGroupHeader), findsOneWidget);
    final chi = _inTable(find.text('Đi chợ · Ăn uống'));
    final ck = _inTable(find.text('Techcombank → MoMo · Chuyển khoản'));
    final thu = _inTable(find.text('Lương'));
    expect(tester.getTopLeft(chi).dy, lessThan(tester.getTopLeft(ck).dy));
    expect(tester.getTopLeft(ck).dy, lessThan(tester.getTopLeft(thu).dy));
    expect(_inTable(find.text('Phí')), findsNothing);
    semantics.dispose();
  });

  testWidgets('a transfer: "Nguồn → Đích · Chuyển khoản", its accounts, the '
      'fee line under the amount; another member by name', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester, size: expandedSize);

    expect(
      _inTable(find.text('Techcombank → MoMo · Chuyển khoản')),
      findsOneWidget,
    );
    expect(_inTable(find.text('Techcombank → MoMo')), findsOneWidget);
    expect(
      _inTable(find.text(vi.bookRowFee(_money(3300, AmountTone.expense)))),
      findsOneWidget,
    );
    expect(
      _inTable(find.text(_money(2000000, AmountTone.transfer))),
      findsOneWidget,
    );
    expect(_inTable(find.text('Chợ')), findsOneWidget);
    expect(_inTable(find.text('Lan')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('each row reads the sentence of a transaction row, as a '
      'button', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester, size: expandedSize);

    expect(
      find.bySemanticsLabel(
        'Chi 392.000 đồng, Ăn uống › Đi chợ, Ví, Lan, Hôm nay, 20:05',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Chuyển khoản 2.000.000 đồng, Techcombank sang MoMo, phí 3.300 đồng, '
        'Minh, Hôm nay, 18:30',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a waiting row has the pending pill under its category', (
    tester,
  ) async {
    final pending = MemoryPendingChangesRepository()
      ..setPendingIds(testHouseholdId, {'tx-chi'});
    await pumpBook(tester, size: expandedSize, pending: pending);

    final pill = _inTable(find.byType(PendingSyncPill));
    expect(pill, findsOneWidget);
    final kind = _inTable(find.text('Đi chợ · Ăn uống'));
    expect(tester.getTopLeft(pill).dy, greaterThan(tester.getTopLeft(kind).dy));
    expect(
      (tester.getTopLeft(pill).dx - tester.getTopLeft(kind).dx).abs(),
      lessThan(1),
    );

    pending.setPendingIds(testHouseholdId, const {});
    await tester.pump();
    await tester.pump();
    expect(find.byType(PendingSyncPill), findsNothing);
  });

  testWidgets('a narrow window: no "Ghi chú" column, the note is under its '
      'category, and nothing is wider than the table', (tester) async {
    await pumpBook(tester, size: const Size(1024, 800));

    expect(_inTable(find.text(vi.recordNoteLabel)), findsNothing);
    final category = tester.getRect(_inTable(find.text('Đi chợ · Ăn uống')));
    final note = tester.getRect(_inTable(find.text('Chợ')));
    expect(note.left, category.left);
    expect(note.top, greaterThanOrEqualTo(category.bottom));
    expect(
      tester.getTopLeft(_inTable(find.text(vi.recordCategoryLabel))).dx,
      category.left,
    );
    final scroll = Scrollable.of(tester.element(_inTable(find.text('Chợ'))));
    expect(axisDirectionToAxis(scroll.axisDirection), Axis.vertical);
    final amount = tester.getRect(
      _inTable(find.text(_money(392000, AmountTone.expense))),
    );
    expect(amount.right, lessThanOrEqualTo(1024 - AppSpacing.marginDesktop));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the narrowest expanded window, and a narrow one with 200% '
      'text: no overflow', (tester) async {
    for (final (width, scale) in [(840.0, 1.0), (840.0, 1.3), (1024.0, 2.0)]) {
      await pumpBook(tester, size: Size(width, 800), textScale: scale);
      expect(_table, findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('wide enough: "Ghi chú" has its own column', (tester) async {
    for (final width in [1280.0, 1600.0]) {
      await pumpBook(tester, size: Size(width, 800));
      final heading = _inTable(find.text(vi.recordNoteLabel));
      expect(heading, findsOneWidget);
      expect(
        tester.getTopLeft(_inTable(find.text('Chợ'))).dx,
        closeTo(tester.getTopLeft(heading).dx, 0.001),
      );
    }
  });

  testWidgets('S14 narrow light golden', (tester) async {
    await pumpBook(tester, size: const Size(1024, 800));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_table_narrow.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  group('the keyboard', () {
    testWidgets('one Tab stop; ↓ ↓, End, Page Up move the focused row, '
        'Enter opens S12 in the side panel, Escape gives the focus back', (
      tester,
    ) async {
      await pumpBook(
        tester,
        size: expandedSize,
        ledger: TestLedger(bookLedger(_numbered(25))),
      );

      final tableFocus = Focus.of(
        tester.element(find.byKey(const ValueKey('book-table'))),
      );
      while (!tableFocus.hasPrimaryFocus) {
        await _key(tester, LogicalKeyboardKey.tab);
      }
      expect(_focusedNote(tester), 'n0');

      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focusedNote(tester), 'n2');

      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_focusedNote(tester), 'n1');

      await _key(tester, LogicalKeyboardKey.end);
      expect(_focusedNote(tester), 'n24');
      // Scrolled fully into view.
      final last = _inTable(find.text('n24'));
      expect(tester.getBottomLeft(last).dy, lessThanOrEqualTo(800));

      await _key(tester, LogicalKeyboardKey.pageUp);
      expect(_focusedNote(tester), 'n14');

      await _key(tester, LogicalKeyboardKey.pageDown);
      expect(_focusedNote(tester), 'n24');

      await _key(tester, LogicalKeyboardKey.home);
      expect(_focusedNote(tester), 'n0');
      await _key(tester, LogicalKeyboardKey.pageDown);
      expect(_focusedNote(tester), 'n10');

      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.byType(TransactionDetailPanel), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TransactionDetailPanel),
          matching: find.text('n10'),
        ),
        findsOneWidget,
      );

      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.byType(TransactionDetailPanel), findsNothing);
      expect(tableFocus.hasPrimaryFocus, isTrue);
      expect(_focusedNote(tester), 'n10');
    });

    testWidgets('the search field focused: no row shows the focus; the '
        'table focused again: its row does', (tester) async {
      await pumpBook(
        tester,
        size: expandedSize,
        ledger: TestLedger(bookLedger(_numbered(3))),
      );

      await tester.tap(find.byKey(const ValueKey('book-search')));
      await tester.pumpAndSettle();
      expect(_focusedNote(tester), isNull);

      final tableFocus = Focus.of(
        tester.element(find.byKey(const ValueKey('book-table'))),
      );
      while (!tableFocus.hasPrimaryFocus) {
        await _key(tester, LogicalKeyboardKey.tab);
      }
      expect(_focusedNote(tester), 'n0');
    });

    testWidgets('a tap opens the panel of that row; ✕ closes it', (
      tester,
    ) async {
      await pumpBook(tester, size: tallExpandedSize);

      await tester.tap(_inTable(find.text('Lương')));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionDetailPanel), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TransactionDetailPanel),
          matching: find.text(vi.transactionDetailTitle),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('transaction-detail-close')));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionDetailPanel), findsNothing);
    });
  });

  group('sideways and live changes', () {
    Future<FocusNode> focusTable(WidgetTester tester) async {
      final tableFocus = Focus.of(
        tester.element(find.byKey(const ValueKey('book-table'))),
      );
      while (!tableFocus.hasPrimaryFocus) {
        await _key(tester, LogicalKeyboardKey.tab);
      }
      return tableFocus;
    }

    testWidgets('a row coming in above keeps the focus on its transaction', (
      tester,
    ) async {
      final ledger = TestLedger(bookLedger(_numbered(5)));
      await pumpBook(tester, size: tallExpandedSize, ledger: ledger);
      await focusTable(tester);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focusedNote(tester), 'n2');

      ledger.emit(
        bookLedger([
          ..._numbered(5),
          expense(
            'newest',
            amount: vnd(1),
            categoryId: bookFoodId,
            account: owned(bookWalletId),
            occurredOn: bookToday,
            occurredAt: DateTime(2026, 11, 24, 23, 59, 30).toUtc(),
            note: 'new',
          ),
        ]),
      );
      await tester.pumpAndSettle();
      expect(_focusedNote(tester), 'n2');

      await _key(tester, LogicalKeyboardKey.enter);
      expect(
        find.descendant(
          of: find.byType(TransactionDetailPanel),
          matching: find.text('n2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a double tap or two Enters open one panel', (tester) async {
      await pumpBook(tester, size: tallExpandedSize);
      final row = _inTable(find.text('Lương'));
      await tester.tap(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(TransactionDetailPanel), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.byType(TransactionDetailPanel), findsNothing);

      final tableFocus = await focusTable(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(TransactionDetailPanel), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.byType(TransactionDetailPanel), findsNothing);
      expect(tableFocus.hasPrimaryFocus, isTrue);
    });

    testWidgets("another member's private fund: the account cell has "
        '"Tài khoản riêng của Lan" and the badge, never the fund\'s name', (
      tester,
    ) async {
      await pumpBook(
        tester,
        size: expandedSize,
        ledger: TestLedger(
          bookLedger([
            transfer(
              'to-pf',
              amount: vnd(1000),
              from: owned(bookBankId),
              to: const AccountRef.privateFundOf('m-lan'),
              occurredOn: bookToday,
              occurredAt: localAt(bookToday, 8),
            ),
          ]),
        ),
      );
      expect(
        _inTable(find.text('Techcombank → ${vi.bookPrivateFundOf('Lan')}')),
        findsOneWidget,
      );
      expect(_inTable(find.byType(PrivateFundBadge)), findsOneWidget);
    });
  });

  testWidgets('expanded first load: the skeleton; an empty period: the empty '
      'state instead of the table', (tester) async {
    await pumpBook(
      tester,
      size: expandedSize,
      ledger: TestLedger(bookLedger(), loaded: false),
      settle: false,
    );
    expect(find.byType(BookSkeleton), findsOneWidget);
    expect(_table, findsNothing);

    await pumpBook(
      tester,
      size: expandedSize,
      ledger: TestLedger(bookLedger(const [])),
    );
    expect(find.text(vi.bookEmptyPeriodTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('book-table-heading')), findsNothing);
  });

  testWidgets('200% text: no overflow', (tester) async {
    await pumpBook(tester, size: expandedSize, textScale: 2);
    expect(tester.takeException(), isNull);
    expect(_table, findsOneWidget);
  });

  testWidgets('S14 expanded light golden', (tester) async {
    await pumpBook(tester, size: expandedSize);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_table_expanded.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S14 expanded dark golden', (tester) async {
    await pumpBook(tester, size: expandedSize, brightness: Brightness.dark);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_table_expanded_dark.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('a row deleted from the panel: the row now at its place (the '
      'next, or the one before for the last) is selected and the table has '
      'the focus; then the empty state', (tester) async {
    final server = bookServer(_numbered(3));
    await pumpRecord(tester, server, size: expandedSize);

    Future<void> deleteRow(String note) async {
      await tester.tap(_inTable(find.text(note)));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionDetailPanel), findsOneWidget);
      await deleteFromDetail(tester);
      expect(find.byType(TransactionDetailPanel), findsNothing);
      expect(
        find.byKey(const ValueKey('transaction-deleted-snackbar')),
        findsOneWidget,
      );
    }

    await deleteRow('n1');
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'BookTable');
    expect(_focusedNote(tester), 'n2');

    await deleteRow('n2');
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'BookTable');
    expect(_focusedNote(tester), 'n0');

    await deleteRow('n0');
    expect(find.byKey(const ValueKey('book-empty-period')), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'RowFocus empty');
  });

  testWidgets('sync issues (Story 3.12): the line under the category, as the '
      'pending pill, and in the sentence', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(
      tester,
      size: tallExpandedSize,
      overrides: [
        syncIssuesOverride(
          MemorySyncIssuesRepository(
            issues: SyncIssues(
              rejected: [
                refusedChange(
                  'w1',
                  reason: RejectReason.olderEdit,
                  transactions: [bookExpense],
                ),
                refusedChange(
                  'w2',
                  reason: RejectReason.deleted,
                  transactions: [bookIncome],
                ),
              ],
            ),
          ),
        ),
      ],
    );
    final lost = _inTable(find.text(vi.syncLostEdit));
    expect(lost, findsOneWidget);
    // Under the category of its row.
    final kind = _inTable(find.text('Đi chợ · Ăn uống'));
    expect(tester.getTopLeft(lost).dy, greaterThan(tester.getTopLeft(kind).dy));
    expect(_inTable(find.text(vi.syncReasonDeletedTitle)), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('${RegExp.escape(vi.syncLostEdit)}\$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp('${RegExp.escape(vi.syncReasonDeletedTitle)}\$'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
