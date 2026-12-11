import 'dart:io';

import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/sync/sync_row_notice.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';
import '../../support/sync_issues_fixtures.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

String _money(int minor, AmountTone tone) =>
    formatSignedMoney(Money(minor, 'VND'), tone, AppLanguage.vi);

Finder _inSummaryStrip(Finder matching) =>
    find.descendant(of: find.byType(SummaryStrip), matching: matching);

Finder _inHeader(Finder matching) =>
    find.descendant(of: find.byType(DayGroupHeader), matching: matching);

/// The IDs of the rows built, top to bottom.
List<String> _rowIds(WidgetTester tester) => [
  for (final row in tester.widgetList<TransactionRow>(
    find.byType(TransactionRow),
  ))
    row.entry.transaction.id,
];

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('a screen without actions has only the ⚙ in its top bar', (
    tester,
  ) async {
    await pumpBook(tester, location: '/home');

    expect(tester.widget<AppTopBar>(find.byType(AppTopBar)).actions, [
      isA<HubButton>(),
    ]);
    expect(find.byKey(const ValueKey('book-more')), findsNothing);
  });

  for (final (name, size) in [
    ('compact', tallCompactSize),
    ('expanded', tallExpandedSize),
  ]) {
    testWidgets('$name: ⋮ "Thêm" has "Xuất", which opens the export sheet '
        'on the period of the book (Story 5.1)', (tester) async {
      await pumpBook(tester, size: size);

      final more = find.byKey(const ValueKey('book-more'));
      expect(
        tester.widget<PopupMenuButton<Object?>>(more).tooltip,
        vi.bookMore,
      );
      // At the end of the top bar; on an expanded window (no top bar), at
      // the end of the heading row.
      final topBar = find.byType(AppTopBar);
      if (size == tallCompactSize) {
        expect(find.descendant(of: topBar, matching: more), findsOneWidget);
      } else {
        expect(topBar, findsNothing);
        final heading = find.descendant(
          of: find.byType(DestinationPage),
          matching: find.text(vi.navBook),
        );
        expect(
          tester.getCenter(more).dy,
          moreOrLessEquals(tester.getCenter(heading).dy, epsilon: 12),
        );
        expect(
          tester.getTopLeft(more).dx,
          greaterThanOrEqualTo(tester.getTopRight(heading).dx),
        );
      }
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text(vi.exportTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('book-export')));
      await tester.pumpAndSettle();

      expect(find.byType(ExportSheet), findsOneWidget);
      expect(find.text('Xuất Excel · 01/11 – 30/11/2026'), findsOneWidget);
    });
  }

  testWidgets('one day: the totals strip, the day heading with today and its '
      'totals, the rows newest first, no fee row', (tester) async {
    await pumpBook(tester, size: tallCompactSize);

    expect(find.byType(BookBody), findsOneWidget);
    expect(
      _inSummaryStrip(find.text(_money(5000000, AmountTone.income))),
      findsOneWidget,
    );
    expect(
      _inSummaryStrip(find.text(_money(395300, AmountTone.expense))),
      findsOneWidget,
    );
    expect(
      _inSummaryStrip(
        find.text(formatMoney(const Money(4604700, 'VND'), AppLanguage.vi)),
      ),
      findsOneWidget,
    );
    // The scope note leaves the pinned strip: it opens the list.
    expect(_inSummaryStrip(find.text(vi.scopeNoteLine)), findsNothing);
    expect(find.text(vi.scopeNoteLine), findsOne);
    expect(find.byKey(const ValueKey('scope-note-info')), findsOneWidget);

    expect(find.byType(DayGroupHeader), findsOneWidget);
    expect(_inHeader(find.text('24')), findsOneWidget);
    expect(_inHeader(find.text('T3')), findsOneWidget);
    expect(_inHeader(find.text('11.2026')), findsOneWidget);
    expect(_inHeader(find.text('Hôm nay')), findsOneWidget);
    final income = _inHeader(find.text(_money(5000000, AmountTone.income)));
    final expense = _inHeader(find.text(_money(395300, AmountTone.expense)));
    expect(income, findsOneWidget);
    expect(expense, findsOneWidget);
    // Income first, then expense.
    expect(
      tester.getTopLeft(income).dx,
      lessThan(tester.getTopLeft(expense).dx),
    );
    expect(_rowIds(tester), ['tx-chi', 'tx-ck', 'tx-thu']);
    expect(bookRow('tx-ck-fee'), findsNothing);
    // The day heading sits above its rows.
    expect(
      tester.getBottomLeft(find.byType(DayGroupHeader)).dy,
      lessThanOrEqualTo(tester.getTopLeft(bookRow('tx-chi')).dy),
    );
  });

  group('the day heading records on its day (Story 4.12)', () {
    testWidgets('a tap opens S11 on the expense tab with that day', (
      tester,
    ) async {
      final router = await pumpBook(tester, size: tallCompactSize);

      await tester.tap(find.byType(DayGroupHeader));
      await tester.pumpAndSettle();

      expect(
        router.state.uri.toString(),
        '/transaction/new/expense?date=${bookToday.iso}',
      );
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(find.text(vi.recordDateToday('10:16')), findsOneWidget);
    });

    testWidgets('on an older day the form is on that day; closing without a '
        'change gives the focus back to the heading', (tester) async {
      final router = await pumpBook(
        tester,
        size: tallCompactSize,
        ledger: TestLedger(
          bookLedger([
            bookExpense,
            expense(
              'y',
              amount: vnd(1000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: bookYesterday,
              occurredAt: localAt(bookYesterday, 12),
            ),
          ]),
        ),
      );

      await tester.tap(find.byType(DayGroupHeader).last);
      await tester.pumpAndSettle();
      expect(
        router.state.uri.toString(),
        '/transaction/new/expense?date=${bookYesterday.iso}',
      );
      expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/book');
      expect(find.text(vi.recordDiscardTitle), findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'day-heading');
    });

    testWidgets('a viewer and a locked editor get a plain heading', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final households in [
        FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.viewer),
        ),
        FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor, writeLocked: true),
        ),
      ]) {
        await pumpBook(tester, households: households);

        expect(find.byType(DayGroupHeader), findsOneWidget);
        expect(find.byKey(const ValueKey('day-heading-add')), findsNothing);
        expect(
          find.descendant(
            of: find.byType(DayGroupHeader),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
        expect(
          tester.getSemantics(
            find.bySemanticsLabel(
              'Thứ Ba, 24/11/2026, hôm nay. '
              'Thu 5.000.000 đồng, Chi 395.300 đồng',
            ),
          ),
          isSemantics(isHeader: true, isButton: false),
        );
      }
      semantics.dispose();
    });

    testWidgets('the totals end where the amounts of the rows below end', (
      tester,
    ) async {
      await pumpBook(tester, size: tallCompactSize);

      final total = tester.getRect(
        find.byKey(const ValueKey('day-heading-expense')),
      );
      // The row card has the same padding at its end as the heading.
      final rows = tester.getRect(bookRow('tx-chi'));
      expect(total.right, moreOrLessEquals(rows.right - 16, epsilon: 0.5));
    });
  });

  testWidgets('a new period start day of the household moves the period '
      'at once (Story 4.1)', (tester) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(periodStartDay: 5),
    );
    await pumpBook(tester, households: households);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('book-period-range'))).data,
      '05/11/2026 – 04/12/2026',
    );

    households.emit([testHousehold(periodStartDay: 25)]);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('book-period-range'))).data,
      '25/10/2026 – 24/11/2026',
    );
    expect(_inSummaryStrip(find.text('05/11/2026 – 04/12/2026')), findsNothing);
  });

  testWidgets('the day heading is a heading and a button for who may record; '
      'it reads the day in full, then "Thu …, Chi …"', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester);

    const label =
        'Thứ Ba, 24/11/2026, hôm nay. Thu 5.000.000 đồng, Chi 395.300 đồng';
    expect(find.bySemanticsLabel(label), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      isSemantics(isHeader: true, isButton: true, hasTapAction: true),
    );
    expect(find.bySemanticsLabel('T3'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a day with only an expense: "+0 ₫" first; another day has no '
      '"Hôm nay"', (tester) async {
    await pumpBook(
      tester,
      ledger: TestLedger(
        bookLedger([
          expense(
            'only',
            amount: vnd(50000),
            categoryId: bookFoodId,
            account: owned(bookWalletId),
            occurredOn: bookYesterday,
            occurredAt: localAt(bookYesterday, 12),
          ),
        ]),
      ),
    );

    expect(_inHeader(find.text('23')), findsOneWidget);
    expect(_inHeader(find.text('T2')), findsOneWidget);
    expect(_inHeader(find.textContaining('Hôm nay')), findsNothing);
    expect(_inHeader(find.text('+${_money(0, AmountTone.neutral)}')), findsOne);
    expect(
      _inHeader(find.text(_money(50000, AmountTone.expense))),
      findsOneWidget,
    );
  });

  testWidgets('days newest first, each with its own heading', (tester) async {
    await pumpBook(
      tester,
      size: tallCompactSize,
      ledger: TestLedger(
        bookLedger([
          bookExpense,
          expense(
            'y',
            amount: vnd(1000),
            categoryId: bookFoodId,
            account: owned(bookWalletId),
            occurredOn: bookYesterday,
            occurredAt: localAt(bookYesterday, 12),
          ),
        ]),
      ),
    );

    final headers = tester
        .widgetList<DayGroupHeader>(find.byType(DayGroupHeader))
        .map((header) => header.day)
        .toList();
    expect(headers, [bookToday, bookYesterday]);
    expect(_rowIds(tester), ['tx-chi', 'y']);
  });

  testWidgets('transactions outside the period, deleted, or on a deleted '
      'account have no row and do not count', (tester) async {
    await pumpBook(
      tester,
      size: tallCompactSize,
      ledger: TestLedger(
        bookLedger(
          [
            bookExpense,
            bookIncome,
            bookTransfer,
            bookFee,
            expense(
              'last-period',
              amount: vnd(9000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: CalendarDay(2026, 10, 31),
            ),
            expense(
              'deleted',
              amount: vnd(9000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: bookToday,
              deletedAt: DateTime.utc(2026, 11, 24),
            ),
            expense(
              'on-gone',
              amount: vnd(9000),
              categoryId: bookFoodId,
              account: owned('acc-gone'),
              occurredOn: bookToday,
            ),
          ],
          [account('acc-gone', deletedAt: DateTime.utc(2026, 11))],
        ),
      ),
    );

    expect(_rowIds(tester), ['tx-chi', 'tx-ck', 'tx-thu']);
    expect(
      _inSummaryStrip(find.text(_money(395300, AmountTone.expense))),
      findsOneWidget,
    );
  });

  group('first load', () {
    testWidgets('a skeleton laid out as the book, read "Đang tải Sổ", no '
        'progress ring; it stops pulsing after 5 seconds', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(
        tester,
        ledger: TestLedger(bookLedger(), loaded: false),
        settle: false,
      );

      expect(find.byType(BookSkeleton), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(TransactionRow), findsNothing);
      expect(find.byType(SummaryStrip), findsNothing);
      expect(find.bySemanticsLabel(vi.bookLoading), findsOneWidget);
      expect(vi.bookLoading, 'Đang tải Sổ');
      final fade = find.descendant(
        of: find.byType(BookSkeleton),
        matching: find.byType(FadeTransition),
      );
      double opacity() => tester.widget<FadeTransition>(fade).opacity.value;

      await tester.pump(const Duration(milliseconds: 800));
      expect(opacity(), lessThan(1));
      expect(tester.binding.hasScheduledFrame, isTrue);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(opacity(), 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
      semantics.dispose();
    });

    testWidgets('under reduced motion it never pulses', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpBook(
        tester,
        ledger: TestLedger(bookLedger(), loaded: false),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 800));

      final fade = find.descendant(
        of: find.byType(BookSkeleton),
        matching: find.byType(FadeTransition),
      );
      expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
    });

    testWidgets('once loaded, the rows replace it', (tester) async {
      final ledger = TestLedger(bookLedger(), loaded: false);
      await pumpBook(
        tester,
        ledger: ledger,
        size: tallCompactSize,
        settle: false,
      );
      ledger.emit(bookLedger());
      await tester.pumpAndSettle();

      expect(find.byType(BookSkeleton), findsNothing);
      expect(_rowIds(tester), ['tx-chi', 'tx-ck', 'tx-thu']);
    });
  });

  group('an empty period', () {
    testWidgets('the owner: the Period card at 0, "Kỳ này chưa có Giao '
        'dịch" and "Ghi Giao dịch" to S11', (tester) async {
      final router = await pumpBook(
        tester,
        ledger: TestLedger(bookLedger(const [])),
      );

      expect(find.byType(SummaryStrip), findsOneWidget);
      expect(
        _inSummaryStrip(find.text(_money(0, AmountTone.income))),
        findsNWidgets(3),
      );
      expect(find.text(vi.bookEmptyPeriodTitle), findsOneWidget);
      expect(find.text(vi.bookEmptyPeriodBody), findsOneWidget);
      final record = find.byKey(const ValueKey('book-empty-record'));
      expect(record, findsOneWidget);
      expect(find.text(vi.bookRecordTransaction), findsOneWidget);

      await tester.ensureVisible(record);
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(currentPath(router), '/transaction/new/expense');
      expect(find.byType(RecordFormScreen), findsOneWidget);
    });

    testWidgets('an editor has the button too; a viewer does not', (
      tester,
    ) async {
      await pumpBook(
        tester,
        role: HouseholdRole.editor,
        ledger: TestLedger(bookLedger(const [])),
      );
      expect(find.byKey(const ValueKey('book-empty-record')), findsOneWidget);

      await pumpBook(
        tester,
        role: HouseholdRole.viewer,
        ledger: TestLedger(bookLedger(const [])),
      );
      expect(find.text(vi.bookEmptyPeriodTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('book-empty-record')), findsNothing);
    });
  });

  testWidgets("no household: the book's own empty state", (tester) async {
    await pumpShell(
      tester,
      location: '/book',
      households: FakeHouseholdRepository.owner()
        ..householdAnswer = () => Stream<CurrentHousehold?>.value(null),
      overrides: [TestLedger(bookLedger()).override],
    );

    expect(find.text(vi.emptyBookTitle), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.byType(TransactionRow), findsNothing);
  });

  testWidgets('300 transactions: only the rows in view are built', (
    tester,
  ) async {
    await pumpBook(
      tester,
      ledger: TestLedger(
        bookLedger([
          for (var i = 0; i < 300; i++)
            expense(
              'many-${i.toString().padLeft(3, '0')}',
              amount: vnd(1000 + i),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: CalendarDay(2026, 11, 1 + i % 24),
              occurredAt: localAt(CalendarDay(2026, 11, 1 + i % 24), 8),
            ),
        ]),
      ),
    );

    expect(find.byType(TransactionRow).evaluate().length, lessThan(30));
    expect(find.byType(TransactionRow), findsWidgets);
  });

  testWidgets('a tap opens S12 at /book/transaction/<id> with a back button '
      'and the tab kept; back gives the focus to the row', (tester) async {
    final router = await pumpBook(tester, size: tallCompactSize);

    await tester.tap(bookRow('tx-chi'));
    await tester.pumpAndSettle();

    expect(currentPath(router), '/book/transaction/tx-chi');
    expect(
      find.descendant(
        of: find.byType(AppTopBar),
        matching: find.text(vi.transactionDetailTitle),
      ),
      findsOneWidget,
    );
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/book');
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TransactionRow');
    expect(
      find.ancestor(
        of: find.byWidget(FocusManager.instance.primaryFocus!.context!.widget),
        matching: bookRow('tx-chi'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('no pull to refresh', (tester) async {
    await pumpBook(tester);
    expect(find.byType(RefreshIndicator), findsNothing);
    expect(find.byType(Dismissible), findsNothing);
  });

  testWidgets('S13 compact light golden: one day', (tester) async {
    await pumpBook(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_day_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S13 compact dark golden: one day', (tester) async {
    await pumpBook(tester, brightness: Brightness.dark);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_day_compact_dark.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S13 compact dark golden, sakura: one day', (tester) async {
    await pumpBook(
      tester,
      brightness: Brightness.dark,
      colorTheme: FlexScheme.sakura,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_day_compact_dark_sakura.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S13 compact light golden at 200% text: one day', (tester) async {
    await pumpBook(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_day_compact_200.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('a row deleted from S12 gives the focus to the next row '
      '(across days), the one before for the last, then the empty state', (
    tester,
  ) async {
    final server = bookServer([
      bookExpenseAt('a', bookToday, 20),
      bookExpenseAt('b', bookToday, 19),
      bookExpenseAt('c', bookYesterday, 18),
    ]);
    await pumpRecord(tester, server, location: '/book', size: tallCompactSize);
    expect(_rowIds(tester), ['a', 'b', 'c']);

    Future<void> deleteRow(String id) async {
      await scrollBookTo(tester, bookRow(id));
      await tester.tap(bookRow(id));
      await tester.pumpAndSettle();
      await deleteFromDetail(tester);
      expect(bookRow(id), findsNothing);
      expect(
        find.byKey(const ValueKey('transaction-deleted-snackbar')),
        findsOneWidget,
      );
    }

    await deleteRow('b');
    expect(hasFocusIn(bookRow('c')), isTrue);

    await deleteRow('c');
    expect(hasFocusIn(bookRow('a')), isTrue);

    await deleteRow('a');
    expect(find.byKey(const ValueKey('book-empty-period')), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'RowFocus empty');
    expect(storedTransaction(server, 'a')!['write_op'], 'delete');
  });

  group('sync issues on the rows (Story 3.12)', () {
    MemorySyncIssuesRepository issuesWith({
      List<RejectedChange> rejected = const [],
    }) => MemorySyncIssuesRepository(issues: SyncIssues(rejected: rejected));

    testWidgets('an edit not kept: "Bản sửa của bạn không được giữ — xem '
        'Lịch sử sửa" under the meta line, in the sentence too', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(
        tester,
        overrides: [
          syncIssuesOverride(
            issuesWith(
              rejected: [
                refusedChange(
                  'w1',
                  reason: RejectReason.olderEdit,
                  transactions: [bookExpense],
                ),
              ],
            ),
          ),
        ],
      );
      final row = bookRow('tx-chi');
      expect(
        find.descendant(of: row, matching: find.text(vi.syncLostEdit)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(Symbols.history_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bookRow('tx-thu'),
          matching: find.text(vi.syncLostEdit),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.bySemanticsLabel(
            RegExp('${RegExp.escape(vi.syncLostEdit)}\$'),
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('a change that could not sync: an error edge and the title '
        'of its reason; the fee of a transfer counts for its row', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(
        tester,
        overrides: [
          syncIssuesOverride(
            issuesWith(
              rejected: [
                refusedChange(
                  'w1',
                  reason: RejectReason.clockSkew,
                  transactions: [bookFee],
                ),
              ],
            ),
          ),
        ],
      );
      final row = bookRow('tx-ck');
      double edgeOf(String id) {
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: bookRow(id),
            matching: find.byKey(const ValueKey('sync-row-edge')),
          ),
        );
        return ((box.decoration as BoxDecoration).border! as Border).left.width;
      }

      expect(edgeOf('tx-ck'), syncRejectedEdgeWidth);
      // Every row keeps the same widgets; only the refused one has an edge.
      expect(edgeOf('tx-chi'), 0);
      expect(
        find.descendant(
          of: row,
          matching: find.text(vi.syncReasonClockSkewTitle),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.bySemanticsLabel(
            RegExp('${RegExp.escape(vi.syncReasonClockSkewTitle)}\$'),
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('a refused change whose reason is not known yet: "Đang tìm '
        'lý do"', (tester) async {
      await pumpBook(
        tester,
        size: tallCompactSize,
        overrides: [
          syncIssuesOverride(
            issuesWith(
              rejected: [
                refusedChange('w1', transactions: [bookIncome]),
              ],
            ),
          ),
        ],
      );
      expect(
        find.descendant(
          of: bookRow('tx-thu'),
          matching: find.text(vi.syncReasonPendingTitle),
        ),
        findsOneWidget,
      );
    });
  });
}
