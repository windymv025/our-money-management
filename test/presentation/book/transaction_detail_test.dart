import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const ValueKey<String> _edit = ValueKey('transaction-detail-edit');
const ValueKey<String> _delete = ValueKey('transaction-detail-delete');

final Finder _detail = find.byType(TransactionDetailView);

Finder _inDetail(Finder matching) =>
    find.descendant(of: _detail, matching: matching);

/// The expense of the matrix with a tag, edited later by the user.
final Transaction _taggedExpense = (bookExpense as Expense).copyWith(
  tags: ['chợ', 'tuần'],
  updatedBy: 'test-uid',
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  Future<void> pumpDetail(
    WidgetTester tester, {
    String id = 'tx-chi',
    HouseholdRole role = HouseholdRole.owner,
    TestLedger? ledger,
    Size size = compactSize,
    MemoryPendingChangesRepository? pending,
  }) => pumpBook(
    tester,
    location: '/book/transaction/$id',
    role: role,
    size: size,
    pending: pending,
    ledger:
        ledger ??
        TestLedger(
          bookLedger([_taggedExpense, bookIncome, bookTransfer, bookFee]),
        ),
  );

  testWidgets('an expense: the amount, the kind, then every field read as '
      '"label, value"', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDetail(tester);

    expect(
      _inDetail(
        find.text(
          formatSignedMoney(
            const Money(392000, 'VND'),
            AmountTone.expense,
            AppLanguage.vi,
          ),
        ),
      ),
      findsOneWidget,
    );
    expect(_inDetail(find.text(vi.bookKindExpense)), findsOneWidget);
    for (final (label, value) in [
      (vi.recordCategoryLabel, 'Ăn uống › Đi chợ'),
      (vi.recordAccountLabel, 'Ví'),
      (vi.recordDateLabel, '24/11/2026, 20:05'),
      (vi.recordNoteLabel, 'Chợ'),
      (vi.recordTags, '#chợ, #tuần'),
    ]) {
      expect(
        find.bySemanticsLabel(vi.recordFieldSemantics(label, value)),
        findsOneWidget,
        reason: label,
      );
    }
    expect(_inDetail(find.text('#chợ')), findsOneWidget);
    expect(_inDetail(find.textContaining('Lan · ')), findsOneWidget);
    expect(_inDetail(find.textContaining('Minh · ')), findsOneWidget);
    expect(_inDetail(find.text(vi.transactionDetailCreatedBy)), findsOneWidget);
    expect(_inDetail(find.text(vi.transactionDetailEditedBy)), findsOneWidget);
    expect(_inDetail(find.text(vi.recordFromLabel)), findsNothing);
    semantics.dispose();
  });

  testWidgets('the owner and an editor see "Sửa" and "Xoá", off until 3.11; '
      'a viewer sees neither', (tester) async {
    for (final role in [HouseholdRole.owner, HouseholdRole.editor]) {
      await pumpDetail(tester, role: role);
      for (final key in [_edit, _delete]) {
        expect(find.byKey(key), findsOneWidget, reason: '$role');
        await tester.ensureVisible(find.byKey(key));
        expect(
          tester.widget<ButtonStyleButton>(find.byKey(key)).onPressed,
          isNull,
        );
      }
      expect(find.text(vi.transactionDetailEdit), findsOneWidget);
      expect(find.text(vi.commonDelete), findsOneWidget);
    }

    await pumpDetail(tester, role: HouseholdRole.viewer);
    expect(_detail, findsOneWidget);
    expect(find.byKey(_edit), findsNothing);
    expect(find.byKey(_delete), findsNothing);
  });

  testWidgets('a transfer with a fee: Nguồn, Đích, "3.300 ₫ · Phí", no '
      'category', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDetail(tester, id: 'tx-ck');

    expect(_inDetail(find.text(vi.bookTransferTag)), findsOneWidget);
    for (final (label, value) in [
      (vi.recordFromLabel, 'Techcombank'),
      (vi.recordToLabel, 'MoMo'),
      (
        vi.recordFeeLabel,
        vi.transactionDetailFee(
          formatMoney(const Money(3300, 'VND'), AppLanguage.vi),
          'Phí',
        ),
      ),
      (vi.recordNoteLabel, vi.transactionDetailNoNote),
      (vi.recordTags, vi.transactionDetailNoTags),
    ]) {
      expect(
        find.bySemanticsLabel(vi.recordFieldSemantics(label, value)),
        findsOneWidget,
        reason: label,
      );
    }
    expect(_inDetail(find.text(vi.recordCategoryLabel)), findsNothing);
    expect(
      _inDetail(
        find.text(
          vi.bookRowFee(
            formatSignedMoney(
              const Money(3300, 'VND'),
              AmountTone.expense,
              AppLanguage.vi,
            ),
          ),
        ),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets("a transfer to another member's private fund: Đích never has "
      "the fund's name", (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDetail(
      tester,
      id: 'to-pf',
      ledger: TestLedger(
        bookLedger([
          (bookTransfer as Transfer).copyWith(
            id: 'to-pf',
            to: const AccountRef.privateFundOf('m-lan'),
          ),
        ]),
      ),
    );
    expect(
      find.bySemanticsLabel(
        vi.recordFieldSemantics(vi.recordToLabel, vi.bookOthersPrivateFund),
      ),
      findsOneWidget,
    );
    expect(_inDetail(find.text(vi.bookOthersPrivateFund)), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a transfer without a fee: "Không có phí"', (tester) async {
    await pumpDetail(
      tester,
      id: 'tx-ck',
      ledger: TestLedger(bookLedger([bookTransfer])),
    );
    expect(_inDetail(find.text(vi.recordFeeNone)), findsOneWidget);
  });

  testWidgets('a waiting transaction has the pending pill', (tester) async {
    await pumpDetail(
      tester,
      pending: MemoryPendingChangesRepository()
        ..setPendingIds(testHouseholdId, {'tx-chi'}),
    );
    expect(_inDetail(find.byType(PendingSyncPill)), findsOneWidget);
  });

  testWidgets('deleted on another device while open, or an unknown ID: "Giao '
      'dịch này không còn trong Sổ"', (tester) async {
    final ledger = TestLedger(bookLedger());
    await pumpDetail(tester, ledger: ledger);
    expect(_inDetail(find.text('Ăn uống › Đi chợ')), findsOneWidget);

    ledger.emit(
      bookLedger([
        (bookExpense as Expense).copyWith(
          deletedAt: DateTime.utc(2026, 11, 24),
        ),
        bookIncome,
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text(vi.transactionDetailGone), findsOneWidget);
    expect(find.text(vi.transactionDetailGoneBody), findsOneWidget);
    expect(find.byKey(_edit), findsNothing);

    await pumpDetail(tester, id: 'no-such-id');
    expect(find.text(vi.transactionDetailGone), findsOneWidget);
  });

  testWidgets('while the ledger loads: a skeleton', (tester) async {
    await pumpBook(
      tester,
      location: '/book/transaction/tx-chi',
      ledger: TestLedger(bookLedger(), loaded: false),
      settle: false,
    );
    expect(
      find.descendant(of: _detail, matching: find.byType(BookSkeleton)),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('compact: the route has the back button and the title, the '
      'book tab stays selected', (tester) async {
    await pumpDetail(tester);
    expect(
      find.descendant(
        of: find.byType(AppTopBar),
        matching: find.text(vi.transactionDetailTitle),
      ),
      findsOneWidget,
    );
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byType(TransactionDetailScreen), findsOneWidget);
  });

  testWidgets('expanded, opened from a link: the same content under the page '
      'heading, "Sổ" selected in the sidebar', (tester) async {
    await pumpDetail(tester, size: expandedSize);

    expect(find.text(vi.transactionDetailTitle), findsOneWidget);
    expect(_inDetail(find.text('Ăn uống › Đi chợ')), findsOneWidget);
    expect(
      tester.widget<AppSidebarNav>(find.byType(AppSidebarNav)).selected,
      AppDestination.book,
    );
  });

  testWidgets('Home on compact opens /home/transaction/<id>', (tester) async {
    final router = await pumpBook(tester, location: '/home');
    final row = homeRecentRow('tx-chi');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(currentPath(router), '/home/transaction/tx-chi');
    expect(_inDetail(find.text('Ăn uống › Đi chợ')), findsOneWidget);
  });

  testWidgets('expanded Home: the side panel; the scrim closes it and the '
      'focus goes back to the row', (tester) async {
    await pumpBook(tester, location: '/home', size: expandedSize);
    final row = homeRecentRow('tx-thu');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    final panel = find.byKey(const ValueKey('transaction-detail-panel'));
    expect(find.byType(TransactionDetailPanel), findsOneWidget);
    expect(panel, findsOneWidget);
    expect(tester.getSize(panel).width, transactionDetailPanelWidth);
    expect(tester.getTopRight(panel).dx, expandedSize.width);
    expect(tester.getSize(panel).height, expandedSize.height);

    await tester.tapAt(const Offset(100, 400));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TransactionRow');
  });

  testWidgets('S12 compact light golden: an expense', (tester) async {
    await pumpDetail(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/transaction_detail_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
