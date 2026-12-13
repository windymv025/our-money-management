import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/shell_harness.dart';

String _money(int minor, AmountTone tone) =>
    formatSignedMoney(Money(minor, 'VND'), tone, AppLanguage.vi);

Finder _inRow(String id, Finder matching) =>
    find.descendant(of: bookRow(id), matching: matching);

/// The one label screen readers read for the row of [id].
String _spoken(WidgetTester tester, String id) => tester
    .getSemantics(find.byType(TransactionRow).at(_indexOf(tester, id)))
    .label;

int _indexOf(WidgetTester tester, String id) {
  final rows = tester.widgetList<TransactionRow>(find.byType(TransactionRow));
  return rows.toList().indexWhere((row) => row.entry.transaction.id == id);
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('an expense: the category, the note, "Ví • Lan • 20:05", the '
      'amount in expense-text, at least 56 tall', (tester) async {
    await pumpBook(tester);

    expect(_inRow('tx-chi', find.text('Ăn uống › Đi chợ')), findsOneWidget);
    expect(_inRow('tx-chi', find.text('Chợ')), findsOneWidget);
    expect(_inRow('tx-chi', find.text('Ví • Lan • 20:05')), findsOneWidget);
    final amount = _inRow('tx-chi', find.byType(MoneyText));
    expect(
      find.descendant(
        of: amount,
        matching: find.text(_money(392000, AmountTone.expense)),
      ),
      findsOneWidget,
    );
    final colors = Theme.of(tester.element(amount)).extension<AppColors>()!;
    expect(
      tester
          .widget<Text>(
            find.descendant(of: amount, matching: find.byType(Text)),
          )
          .style!
          .color,
      colors.expenseText,
    );
    expect(
      tester.getSize(find.byType(TransactionRow).first).height,
      greaterThanOrEqualTo(TransactionRowTokens.minHeight),
    );
    expect(_inRow('tx-chi', find.byType(CategoryIcon)), findsOneWidget);
    expect(_inRow('tx-chi', find.text('Đ')), findsOneWidget);
  });

  group('the event chip (Story 15.3)', () {
    final linked = (bookExpense as Expense).copyWith(eventId: 'ev-wedding');

    TestLedger ledgerOf({bool deleted = false}) => TestLedger(
      LedgerSnapshot(
        accounts: bookAccounts,
        categories: bookCategories,
        events: [
          event(
            'ev-wedding',
            name: 'Cưới Hà',
            deletedAt: deleted ? DateTime.utc(2026, 11) : null,
          ),
        ],
        transactions: [linked, bookIncome, bookTransfer, bookFee],
      ),
    );

    Finder chip(String id) => find.byKey(ValueKey('event-chip-$id'));

    testWidgets('exactly one chip on a linked row: the icon and the name, '
        'none on the others', (tester) async {
      await pumpBook(tester, ledger: ledgerOf());

      expect(_inRow(linked.id, chip('ev-wedding')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('event-chip-ev-wedding')),
        findsOneWidget,
      );
      expect(_inRow(linked.id, find.text('Cưới Hà')), findsOneWidget);
      expect(
        _inRow(linked.id, find.byIcon(Symbols.celebration_rounded)),
        findsOneWidget,
      );
      expect(
        _inRow(bookIncome.id, find.byIcon(Symbols.celebration_rounded)),
        findsNothing,
      );
    });

    testWidgets('a screen reader reads the event in the row sentence', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(tester, ledger: ledgerOf());

      expect(
        _spoken(tester, linked.id),
        contains(vi.eventChipSpoken('Cưới Hà')),
      );
      expect(_spoken(tester, bookIncome.id), isNot(contains('Cưới Hà')));
      semantics.dispose();
    });

    testWidgets('a tap on the chip opens the event, not the details', (
      tester,
    ) async {
      final router = await pumpBook(tester, ledger: ledgerOf());

      await tester.tap(chip('ev-wedding'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/household/events/ev-wedding');
      expect(find.byType(TransactionDetailView), findsNothing);
    });

    testWidgets('a deleted event reads "(đã xoá)" and cannot be tapped', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final router = await pumpBook(tester, ledger: ledgerOf(deleted: true));

      expect(_inRow(linked.id, find.text('Cưới Hà (đã xoá)')), findsOneWidget);
      expect(
        _spoken(tester, linked.id),
        contains(vi.eventChipSpokenDeleted('Cưới Hà')),
      );
      await tester.tap(chip('ev-wedding'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, isNot(startsWith('/household/events')));
      semantics.dispose();
    });

    testWidgets('a row of an event the snapshot does not have has no chip', (
      tester,
    ) async {
      await pumpBook(
        tester,
        ledger: TestLedger(
          LedgerSnapshot(
            accounts: bookAccounts,
            categories: bookCategories,
            transactions: [linked, bookIncome, bookTransfer, bookFee],
          ),
        ),
      );

      expect(find.byKey(const ValueKey('event-chip-ev-wedding')), findsNothing);
    });

    testWidgets('S12 shows the chip too', (tester) async {
      await pumpBook(tester, ledger: ledgerOf());

      await tester.tap(_inRow(linked.id, find.text('Chợ')));
      await tester.pumpAndSettle();

      expect(find.byType(TransactionDetailView), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TransactionDetailView),
          matching: find.text('Cưới Hà'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the book table shows it too', (tester) async {
      await pumpBook(tester, ledger: ledgerOf(), size: expandedSize);

      expect(find.text('Cưới Hà'), findsWidgets);
    });
  });

  testWidgets('an expense whose category has an icon shows it, not the '
      'first letter', (tester) async {
    final base = bookLedger();
    final snapshot = LedgerSnapshot(
      accounts: base.accounts,
      categories: [
        for (final c in base.categories)
          if (c.id == bookMarketId) c.copyWith(icon: 'fork-knife') else c,
      ],
      transactions: base.transactions,
    );
    await pumpBook(tester, ledger: TestLedger(snapshot));

    expect(_inRow('tx-chi', find.byType(DuotoneIcon)), findsOneWidget);
    expect(_inRow('tx-chi', find.text('Đ')), findsNothing);
    // Story 4.21: by default the glyph takes the colour of its family.
    final icon = tester.widget<DuotoneIcon>(
      _inRow('tx-chi', find.byType(DuotoneIcon)),
    );
    expect(
      icon.color,
      categoryFamilyColor(CategoryIconFamily.amber, dark: false),
    );
  });

  testWidgets('a transfer: "Techcombank → MoMo", the transfer tag, no sign, '
      'the fee line, no account in the meta, no separate fee row', (
    tester,
  ) async {
    await pumpBook(tester, size: tallCompactSize);

    expect(_inRow('tx-ck', find.text('Techcombank → MoMo')), findsOneWidget);
    expect(_inRow('tx-ck', find.text(vi.bookTransferTag)), findsOneWidget);
    expect(
      _inRow('tx-ck', find.text(_money(2000000, AmountTone.transfer))),
      findsOneWidget,
    );
    expect(_money(2000000, AmountTone.transfer), isNot(startsWith('+')));
    expect(
      _inRow(
        'tx-ck',
        find.text(vi.bookRowFee(_money(3300, AmountTone.expense))),
      ),
      findsOneWidget,
    );
    expect(vi.bookRowFee(_money(3300, AmountTone.expense)), 'Phí −3.300 ₫');
    expect(_inRow('tx-ck', find.text('Minh • 18:30')), findsOneWidget);
    expect(
      _inRow('tx-ck', find.byIcon(Symbols.swap_horiz_rounded)),
      findsOneWidget,
    );
    expect(bookRow('tx-ck-fee'), findsNothing);
    expect(find.byType(TransactionRow), findsNWidgets(3));
  });

  testWidgets('the rows read one sentence each (UX-DR306), as a button, '
      'with the day although the row shows only the time', (tester) async {
    final semantics = tester.ensureSemantics();
    final pending = MemoryPendingChangesRepository()
      ..setPendingIds(testHouseholdId, {'tx-chi'});
    await pumpBook(tester, size: tallCompactSize, pending: pending);

    expect(
      _spoken(tester, 'tx-chi'),
      'Chi 392.000 đồng, Ăn uống › Đi chợ, Ví, Lan, Hôm nay, 20:05, '
      'chờ đồng bộ',
    );
    expect(
      _spoken(tester, 'tx-ck'),
      'Chuyển khoản 2.000.000 đồng, Techcombank sang MoMo, phí 3.300 đồng, '
      'Minh, Hôm nay, 18:30',
    );
    // Under the switcher, the period selector and the Period card.
    await scrollBookTo(tester, bookRow('tx-thu'));
    expect(
      _spoken(tester, 'tx-thu'),
      'Thu 5.000.000 đồng, Lương, Techcombank, Minh, Hôm nay, 09:00',
    );
    expect(
      tester.getSemantics(find.byType(TransactionRow).first),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('a refund, an income reversal and an adjustment have their '
      'tags and say them last', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(
      tester,
      size: tallCompactSize,
      ledger: TestLedger(
        bookLedger([
          expense(
            'refund',
            amount: vnd(-25000),
            categoryId: bookMarketId,
            account: owned(bookWalletId),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 12),
            createdBy: 'uid-lan',
          ),
          income(
            'reversal',
            amount: vnd(-10000),
            categoryId: bookSalaryId,
            account: owned(bookBankId),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 11),
            createdBy: 'uid-lan',
          ),
          expense(
            'adjust',
            amount: vnd(7000),
            categoryId: bookFoodId,
            account: owned(bookWalletId),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 10),
            origin: TransactionOrigin.adjustment,
            createdBy: 'test-uid',
          ),
        ]),
      ),
    );

    expect(_inRow('refund', find.text(vi.bookRefundTag)), findsOneWidget);
    expect(
      _inRow('refund', find.text(_money(-25000, AmountTone.expense))),
      findsOneWidget,
    );
    expect(_money(-25000, AmountTone.expense), '+25.000 ₫');
    expect(
      _spoken(tester, 'refund'),
      'Hoàn tiền 25.000 đồng, Ăn uống › Đi chợ, Ví, Lan, Hôm nay, 12:00, '
      'hoàn tiền',
    );
    expect(
      _inRow('reversal', find.text(vi.bookIncomeReversalTag)),
      findsOneWidget,
    );
    expect(
      _inRow('reversal', find.text(_money(-10000, AmountTone.income))),
      findsOneWidget,
    );
    expect(_spoken(tester, 'reversal'), endsWith(', giảm thu'));
    expect(_spoken(tester, 'reversal'), startsWith('Giảm thu 10.000 đồng'));
    expect(_inRow('adjust', find.text(vi.bookAdjustmentTag)), findsOneWidget);
    expect(_spoken(tester, 'adjust'), endsWith(', điều chỉnh'));
    semantics.dispose();
  });

  group("the pending pill (only this device's outbox)", () {
    testWidgets('on the row of a waiting expense; gone at once when synced', (
      tester,
    ) async {
      final pending = MemoryPendingChangesRepository()
        ..setPendingIds(testHouseholdId, {'tx-chi'});
      await pumpBook(tester, pending: pending);

      expect(_inRow('tx-chi', find.byType(PendingSyncPill)), findsOneWidget);
      expect(_inRow('tx-chi', find.text(vi.bookPendingSync)), findsOneWidget);
      expect(_inRow('tx-thu', find.byType(PendingSyncPill)), findsNothing);
      expect(find.byType(PendingSyncPill), findsOneWidget);

      pending.setPendingIds(testHouseholdId, const {});
      // No time passes: nothing fades out.
      await tester.pump();
      await tester.pump();
      expect(find.byType(PendingSyncPill), findsNothing);
    });

    testWidgets('a transfer whose fee alone waits has the pill', (
      tester,
    ) async {
      final pending = MemoryPendingChangesRepository()
        ..setPendingIds(testHouseholdId, {'tx-ck-fee'});
      await pumpBook(tester, pending: pending);

      expect(_inRow('tx-ck', find.byType(PendingSyncPill)), findsOneWidget);
      expect(find.byType(PendingSyncPill), findsOneWidget);
    });

    testWidgets('IDs of another household give no pill', (tester) async {
      final pending = MemoryPendingChangesRepository()
        ..setPendingIds('another-household', {'tx-chi'});
      await pumpBook(tester, pending: pending);

      expect(find.byType(PendingSyncPill), findsNothing);
    });
  });

  group('the creator', () {
    Future<void> pumpBy(
      WidgetTester tester,
      String uid, {
      bool silent = false,
    }) => pumpBook(
      tester,
      members: silent ? SilentMembersRepository() : null,
      ledger: TestLedger(
        bookLedger([
          expense(
            'by',
            amount: vnd(1000),
            categoryId: bookFoodId,
            account: owned(bookWalletId),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 8),
            createdBy: uid,
          ),
        ]),
      ),
    );

    testWidgets('a member who left keeps their name', (tester) async {
      await pumpBy(tester, 'uid-left');
      expect(_inRow('by', find.text('Ví • Hùng • 08:00')), findsOneWidget);
    });

    testWidgets('a member without a name', (tester) async {
      await pumpBy(tester, 'uid-viewer');
      expect(
        _inRow('by', find.text('Ví • ${vi.membersUnnamed} • 08:00')),
        findsOneWidget,
      );
    });

    testWidgets('a uid without a member document: "Thành viên cũ"', (
      tester,
    ) async {
      await pumpBy(tester, 'uid-unknown');
      expect(
        _inRow('by', find.text('Ví • ${vi.bookFormerMember} • 08:00')),
        findsOneWidget,
      );
      expect(vi.bookFormerMember, 'Thành viên cũ');
    });

    testWidgets('members not loaded yet: no name', (tester) async {
      await pumpBy(tester, 'uid-lan', silent: true);
      expect(_inRow('by', find.text('Ví • 08:00')), findsOneWidget);
    });
  });

  testWidgets('a deleted account keeps its name; a missing account or '
      'category says so; no crash', (tester) async {
    await pumpBook(
      tester,
      ledger: TestLedger(
        bookLedger(
          [
            transfer(
              'to-deleted',
              amount: vnd(1000),
              from: owned(bookBankId),
              to: owned('acc-deleted'),
              occurredOn: bookToday,
              occurredAt: localAt(bookToday, 9),
            ),
            expense(
              'missing',
              amount: vnd(1000),
              categoryId: 'cat-missing',
              account: owned('acc-missing'),
              occurredOn: bookToday,
              occurredAt: localAt(bookToday, 8),
            ),
          ],
          [
            account(
              'acc-deleted',
              name: 'Sổ cũ',
              deletedAt: DateTime.utc(2026, 11),
            ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(
      _inRow('to-deleted', find.text('Techcombank → Sổ cũ')),
      findsOneWidget,
    );
    expect(
      _inRow('missing', find.text(vi.bookMissingCategory)),
      findsOneWidget,
    );
    expect(
      _inRow('missing', find.textContaining(vi.bookMissingAccount)),
      findsOneWidget,
    );
  });

  testWidgets('a long note: one line at normal size, wrapped at 200%', (
    tester,
  ) async {
    const note = 'Đi chợ cuối tuần mua rau, thịt, cá và trái cây cho cả nhà';
    final ledger = TestLedger(
      bookLedger([
        expense(
          'long',
          amount: vnd(1000),
          categoryId: bookFoodId,
          account: owned(bookWalletId),
          occurredOn: bookToday,
          occurredAt: localAt(bookToday, 8),
          note: note,
        ),
      ]),
    );
    await pumpBook(tester, ledger: ledger);
    expect(tester.widget<Text>(_inRow('long', find.text(note))).maxLines, 1);

    await pumpBook(tester, ledger: ledger, textScale: 2);
    expect(tester.takeException(), isNull);
    await scrollBookTo(tester, bookRow('long'));
    expect(
      tester.widget<Text>(_inRow('long', find.text(note))).maxLines,
      isNull,
    );
  });

  testWidgets('two tiers in a block: the category · note and the amount on '
      'one line, the meta under it, no card of its own (Story 4.13)', (
    tester,
  ) async {
    await pumpBook(tester);

    final title = tester.getRect(
      _inRow('tx-chi', find.text('Ăn uống › Đi chợ')),
    );
    final note = tester.getRect(_inRow('tx-chi', find.text('Chợ')));
    final meta = tester.getRect(
      _inRow('tx-chi', find.text('Ví • Lan • 20:05')),
    );
    final amount = tester.getRect(
      _inRow('tx-chi', find.byType(MoneyText)).first,
    );
    // Tier 1: the name, " · ", the note and the amount side by side.
    expect(note.center.dy, moreOrLessEquals(title.center.dy, epsilon: 4));
    expect(note.left, greaterThan(title.right));
    expect(amount.top, lessThan(meta.top));
    expect(amount.left, greaterThan(note.left));
    expect(find.text(' · '), findsWidgets);
    // Tier 2 is under tier 1.
    expect(meta.top, greaterThanOrEqualTo(title.bottom - 1));
    // The round icon: 36.
    final icon = tester.getSize(_inRow('tx-chi', find.byType(CategoryIcon)));
    expect(icon, const Size.square(TransactionRowTokens.leadingIconSize));
    // The row has no background, corners or shadow: the block has them.
    for (final box in tester.widgetList<DecoratedBox>(
      find.descendant(
        of: bookRow('tx-chi'),
        matching: find.byType(DecoratedBox),
      ),
    )) {
      final decoration = box.decoration;
      if (decoration is BoxDecoration &&
          decoration.shape == BoxShape.rectangle) {
        expect(decoration.boxShadow, isNull);
        expect(decoration.borderRadius, isNull);
        expect(decoration.color, isNull);
      }
    }
    // The block: a surface-container-lowest, rounded.lg box with the shadow.
    final block = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(DayGroup),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final decoration = block.decoration as BoxDecoration;
    expect(decoration.color, AppColors.defaultLight.surfaceContainerLowest);
    expect(decoration.borderRadius, BorderRadius.circular(AppRadius.lg));
    expect(decoration.boxShadow, isNotEmpty);
  });

  testWidgets('from 130% the note has a line of its own, two lines at '
      'most; at 200% all its lines (Story 4.13)', (tester) async {
    const note =
        'Đi chợ cuối tuần mua rau, thịt, cá và trái cây cho cả nhà '
        'và thêm bánh kẹo cho các cháu, nước ngọt, sữa chua, hoa quả';
    final ledger = TestLedger(
      bookLedger([
        expense(
          'long',
          amount: vnd(1000),
          categoryId: bookFoodId,
          account: owned(bookWalletId),
          occurredOn: bookToday,
          occurredAt: localAt(bookToday, 8),
          note: note,
        ),
      ]),
    );
    await pumpBook(tester, ledger: ledger, textScale: 1.3);
    expect(tester.takeException(), isNull);
    final text = _inRow('long', find.text(note));
    expect(
      tester.widget<Text>(text).maxLines,
      TransactionRowTokens.noteOwnLineMaxLines,
    );
    final title = _inRow('long', find.text('Ăn uống'));
    expect(
      tester.getTopLeft(text).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(title).dy - 1),
    );
    expect(
      tester.getTopLeft(text).dx,
      moreOrLessEquals(tester.getTopLeft(title).dx, epsilon: 0.5),
    );

    await pumpBook(tester, ledger: ledger, textScale: 2);
    expect(tester.takeException(), isNull);
    await scrollBookTo(tester, bookRow('long'));
    expect(
      tester.widget<Text>(_inRow('long', find.text(note))).maxLines,
      isNull,
    );
    // The amount is not cut: it stays inside the row.
    final amount = tester.getRect(_inRow('long', find.byType(MoneyText)).first);
    expect(amount.right, lessThanOrEqualTo(360));
    expect(amount.left, greaterThanOrEqualTo(0));
  });

  testWidgets('a refused change: the 4px error edge inside the row, inside '
      'the block (Story 4.13)', (tester) async {
    await pumpBook(tester);
    final edge = tester.widget<DecoratedBox>(
      find.descendant(
        of: bookRow('tx-chi'),
        matching: find.byKey(const ValueKey('sync-row-edge')),
      ),
    );
    // Not refused: no edge; the same widgets are there for the focus.
    expect(
      ((edge.decoration as BoxDecoration).border! as Border).left,
      BorderSide.none,
    );
    expect(
      find.ancestor(of: bookRow('tx-chi'), matching: find.byType(DayGroup)),
      findsOneWidget,
    );
  });

  testWidgets("another member's private fund: never the fund's name, on "
      'the row and in its sentence', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(
      tester,
      ledger: TestLedger(
        bookLedger([
          transfer(
            'to-pf',
            amount: vnd(1000),
            from: owned(bookBankId),
            to: const AccountRef.privateFundOf('m-lan'),
            occurredOn: bookToday,
            occurredAt: localAt(bookToday, 8),
            createdBy: 'test-uid',
          ),
        ]),
      ),
    );

    expect(
      _inRow(
        'to-pf',
        find.text('Techcombank → ${vi.bookPrivateFundOf('Lan')}'),
      ),
      findsOneWidget,
    );
    expect(_inRow('to-pf', find.byType(PrivateFundBadge)), findsOneWidget);
    expect(
      _spoken(tester, 'to-pf'),
      'Chuyển khoản 1.000 đồng, Techcombank sang '
      '${vi.bookPrivateFundOfSpoken('Lan')}, Minh, Hôm nay, 08:00',
    );
    semantics.dispose();
  });

  testWidgets('a quick double tap opens S12 once', (tester) async {
    final router = await pumpBook(tester, size: tallCompactSize);

    await tester.tap(bookRow('tx-chi'));
    await tester.tap(bookRow('tx-chi'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionDetailScreen), findsOneWidget);
    expect(currentPath(router), '/book/transaction/tx-chi');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/book');
    expect(find.byType(TransactionDetailScreen), findsNothing);

    // Open again once closed.
    await tester.tap(bookRow('tx-chi'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionDetailScreen), findsOneWidget);
  });
}
