import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transfer_side_dto.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/book/transaction_detail.dart';
import 'package:our_money/presentation/common/bottom_action_bar.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';

import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';
import '../../support/sync_issues_fixtures.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const ValueKey<String> _edit = ValueKey('transaction-detail-edit');
const ValueKey<String> _delete = ValueKey('transaction-detail-delete');
const ValueKey<String> _copy = ValueKey('transaction-detail-copy');
const ValueKey<String> _repin = ValueKey('transaction-detail-repin');
const ValueKey<String> _privateReason = ValueKey(
  'transaction-detail-private-reason',
);
const ValueKey<String> _pinPending = ValueKey('transaction-detail-pin-pending');

const ValueKey<String> _installmentBlock = ValueKey(
  'transaction-detail-installment',
);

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

  Future<GoRouter> pumpDetail(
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

  group('Trả góp (Story 7.3)', () {
    final fridge = expense(
      'tx-fridge',
      amount: vnd(12000000),
      categoryId: bookFoodId,
      account: owned('visa'),
      occurredOn: CalendarDay(2026, 11, 10),
      occurredAt: localAt(CalendarDay(2026, 11, 10), 12),
      createdBy: 'test-uid',
    ).copyWith(editedAt: localAt(CalendarDay(2026, 11, 10), 12, 1));
    final visa = account(
      'visa',
      name: 'Visa',
      type: AccountType.creditCard,
      statementDay: 20,
      dueDay: 5,
    );
    final plan = InstallmentPlan(
      id: 'plan-1',
      transactionId: 'tx-fridge',
      cardAccountId: 'visa',
      n: 6,
      startCycle: CalendarDay(2026, 11, 20),
      partAmount: vnd(2000000),
    );

    TestLedger ledgerWith(List<InstallmentPlan> plans) => TestLedger(
      LedgerSnapshot(
        accounts: [...bookAccounts, visa],
        categories: bookCategories,
        transactions: [fridge],
        installmentPlans: plans,
      ),
    );

    testWidgets('an expense with a plan shows the block "đã trả x/n · Còn '
        'lại X trên Y"', (tester) async {
      await pumpBook(
        tester,
        location: '/book/transaction/tx-fridge',
        ledger: ledgerWith([plan]),
      );
      expect(find.byKey(_installmentBlock), findsOneWidget);
      expect(find.text(vi.installmentBlockTitle), findsOneWidget);
      String money(int minor) =>
          formatMoney(Money(minor, 'VND'), AppLanguage.vi);
      expect(
        find.text(
          vi.installmentProgress(1, 6, money(10000000), money(12000000)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('an expense with a deleted plan has no block', (tester) async {
      await pumpBook(
        tester,
        location: '/book/transaction/tx-fridge',
        ledger: ledgerWith([plan.withDeletedAt(DateTime.utc(2026, 11, 11))]),
      );
      expect(find.byKey(_installmentBlock), findsNothing);
    });

    testWidgets('a plan shows "Sửa" and "Tất toán sớm"; its expense has no '
        '"Gắn Trả góp" (Story 7.4)', (tester) async {
      await pumpBook(
        tester,
        location: '/book/transaction/tx-fridge',
        ledger: ledgerWith([plan]),
      );
      expect(
        find.byKey(const ValueKey('installment-edit-plan-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('installment-settle-plan-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('transaction-detail-add-installment')),
        findsNothing,
      );
    });

    testWidgets('a card expense without a plan offers "Gắn Trả góp", which '
        'asks for the months (Story 7.4)', (tester) async {
      await pumpBook(
        tester,
        location: '/book/transaction/tx-fridge',
        ledger: ledgerWith(const []),
      );
      const addKey = ValueKey('transaction-detail-add-installment');
      await tester.ensureVisible(find.byKey(addKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(addKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.installmentAttachTitle), findsOneWidget);
      expect(find.text(vi.installmentAttachBody), findsOneWidget);
      expect(find.text(vi.installmentDialogInvalid), findsOneWidget);
    });

    testWidgets('a viewer sees the block but no Sửa, Tất toán or Gắn Trả '
        'góp (Story 7.4)', (tester) async {
      for (final ledger in [
        ledgerWith([plan]),
        ledgerWith(const []),
      ]) {
        await pumpBook(
          tester,
          location: '/book/transaction/tx-fridge',
          ledger: ledger,
          role: HouseholdRole.viewer,
        );
        expect(
          find.byKey(const ValueKey('installment-edit-plan-1')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('installment-settle-plan-1')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('transaction-detail-add-installment')),
          findsNothing,
        );
      }
    });

    testWidgets('a cash expense has no "Gắn Trả góp" (Story 7.4)', (
      tester,
    ) async {
      await pumpBook(tester, location: '/book/transaction/tx-chi');
      expect(
        find.byKey(const ValueKey('transaction-detail-add-installment')),
        findsNothing,
      );
    });

    testWidgets('an expense without a plan has no block', (tester) async {
      await pumpBook(tester, location: '/book/transaction/tx-chi');
      expect(find.byKey(_installmentBlock), findsNothing);
    });
  });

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
    // The hero card: the kind and the category in its eyebrow.
    expect(
      _inDetail(find.text('${vi.bookKindExpense} · Ăn uống › Đi chợ')),
      findsOneWidget,
    );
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
    expect(_inDetail(find.textContaining(RegExp('^Lan · '))), findsOneWidget);
    expect(_inDetail(find.textContaining(RegExp('^Minh · '))), findsNothing);
    expect(_inDetail(find.text(vi.transactionDetailCreatedBy)), findsOneWidget);
    // Who edited last is in "Lịch sử sửa" only (Story 4.17).
    expect(find.text('Người sửa cuối'), findsNothing);
    expect(_inDetail(find.text(vi.recordFromLabel)), findsNothing);
    semantics.dispose();
  });

  testWidgets('the owner and an editor see "Sửa" and "Xoá", on; a viewer '
      'sees neither', (tester) async {
    for (final role in [HouseholdRole.owner, HouseholdRole.editor]) {
      await pumpDetail(tester, role: role);
      for (final key in [_edit, _delete]) {
        expect(find.byKey(key), findsOneWidget, reason: '$role');
      }
      expect(
        tester.widget<FilledButton>(find.byKey(_edit)).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<DangerTonalButton>(find.byKey(_delete)).onPressed,
        isNotNull,
      );
      // Buttons of the bottom bar, read as "Sửa/Xoá Giao dịch".
      expect(find.text(vi.transactionDetailEdit), findsOneWidget);
      expect(find.text(vi.commonDelete), findsOneWidget);
      expect(find.byType(BottomActionBar), findsOneWidget);
    }

    await pumpDetail(tester, role: HouseholdRole.viewer);
    expect(_detail, findsOneWidget);
    expect(find.byKey(_edit), findsNothing);
    expect(find.byKey(_delete), findsNothing);
  });

  testWidgets('"Sao chép Giao dịch" (Story 11.1): a recorder sees it with a '
      'menu of two choices, a viewer does not; none for a fee', (tester) async {
    for (final role in [HouseholdRole.owner, HouseholdRole.editor]) {
      await pumpDetail(tester, role: role);
      expect(find.byKey(_copy), findsOneWidget, reason: '$role');
      expect(find.byTooltip(vi.transactionDetailCopy), findsOneWidget);
      await tester.tap(find.byKey(_copy));
      await tester.pumpAndSettle();
      expect(find.text(vi.transactionCopyKeepDate), findsOneWidget);
      expect(find.text(vi.transactionCopyToday), findsOneWidget);
    }

    await pumpDetail(tester, role: HouseholdRole.viewer);
    expect(find.byKey(_copy), findsNothing);

    await pumpDetail(tester, id: 'tx-ck-fee');
    expect(find.byKey(_copy), findsNothing);
  });

  testWidgets('"Sao chép" opens S11 as a copy', (tester) async {
    await pumpDetail(tester);
    await tester.tap(find.byKey(_copy));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.transactionCopyKeepDate));
    await tester.pumpAndSettle();
    expect(find.text(vi.recordCopyTitle), findsOneWidget);
  });

  for (final (label, keep) in [
    ('Giữ ngày gốc', true),
    ('Lấy hôm nay', false),
  ]) {
    testWidgets('"$label" pushes a copy location '
        '${keep ? 'with' : 'without'} keepDate=1', (tester) async {
      final router = await pumpDetail(tester);
      await tester.tap(find.byKey(_copy));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(keep ? vi.transactionCopyKeepDate : vi.transactionCopyToday),
      );
      await tester.pumpAndSettle();
      final location = router.state.uri.toString();
      expect(location, contains('copy=tx-chi'));
      expect(location.contains('keepDate=1'), keep);
    });
  }

  testWidgets('a balance adjustment has no copy button', (tester) async {
    await pumpDetail(
      tester,
      id: 'tx-adj',
      ledger: TestLedger(
        bookLedger([
          (_taggedExpense as Expense).copyWith(
            id: 'tx-adj',
            origin: TransactionOrigin.adjustment,
          ),
        ]),
      ),
    );
    expect(find.byKey(_copy), findsNothing);
  });

  testWidgets("a transaction on another member's private fund can be copied "
      'but not changed', (tester) async {
    await pumpDetail(
      tester,
      id: 'to-pf',
      ledger: TestLedger(
        bookLedger([
          (bookTransfer as Transfer).copyWith(
            id: 'to-pf',
            to: const AccountRef.privateFundOf('m-lan'),
            createdBy: 'uid-lan',
          ),
        ]),
      ),
    );
    expect(find.byKey(_copy), findsOneWidget);
    expect(find.byKey(_edit), findsNothing);
    expect(find.byKey(_delete), findsNothing);
  });

  testWidgets('"Sửa Giao dịch" and "Xoá Giao dịch" are in the bottom action '
      'bar (Xoá first, Sửa last), Sao chép in the top bar (Story 19.4)', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpDetail(tester);

    final bar = find.byType(BottomActionBar);
    expect(
      find.descendant(of: bar, matching: find.byKey(_edit)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: bar, matching: find.byKey(_delete)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(AppTopBar), matching: find.byKey(_copy)),
      findsOneWidget,
    );
    for (final key in [_edit, _delete]) {
      expect(
        find.descendant(of: find.byType(AppTopBar), matching: find.byKey(key)),
        findsNothing,
      );
      expect(
        find.descendant(of: _detail, matching: find.byKey(key)),
        findsNothing,
      );
    }
    // Xoá at the start, Sửa after it and wider.
    expect(
      tester.getTopLeft(find.byKey(_delete)).dx,
      lessThan(tester.getTopLeft(find.byKey(_edit)).dx),
    );
    expect(
      tester.getSize(find.byKey(_edit)).width,
      greaterThan(tester.getSize(find.byKey(_delete)).width),
    );
    // The bar sits above the bottom navigation.
    expect(
      tester.getBottomLeft(find.byKey(_edit)).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(AppBottomNav)).dy),
    );
    // Read as "Sửa Giao dịch" and "Xoá Giao dịch".
    expect(
      tester.getSemantics(find.byKey(_delete)),
      matchesSemantics(
        label: vi.transactionDetailDelete,
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
      ),
    );
    expect(find.bySemanticsLabel(vi.transactionDetailEdit), findsOneWidget);
    // Focus order: Sao chép, then the content, then Xoá, then Sửa.
    final copy = tester.getTopLeft(find.byKey(_copy)).dy;
    final delete = tester.getTopLeft(find.byKey(_delete)).dy;
    expect(copy, lessThan(delete));
    semantics.dispose();
  });

  testWidgets('a viewer has no bottom bar and no gap in the top bar', (
    tester,
  ) async {
    await pumpDetail(tester, role: HouseholdRole.viewer);
    expect(find.byType(BottomActionBar), findsNothing);
    expect(tester.getSize(find.byType(TransactionDetailBottomBar)).height, 0);
  });

  testWidgets('at 200% text the two buttons are full width, Sửa above Xoá', (
    tester,
  ) async {
    await pumpBook(
      tester,
      location: '/book/transaction/tx-chi',
      ledger: TestLedger(bookLedger([_taggedExpense])),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final edit = tester.getRect(find.byKey(_edit));
    final delete = tester.getRect(find.byKey(_delete));
    expect(edit.width, delete.width);
    expect(edit.top, lessThan(delete.top));
  });

  testWidgets('a viewer has no gap in the top bar: only the title', (
    tester,
  ) async {
    await pumpDetail(tester, role: HouseholdRole.viewer);
    expect(tester.getSize(find.byType(TransactionDetailActions)), Size.zero);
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

  testWidgets("a transfer to another member's private fund: Đích is "
      '"Tài khoản riêng của Lan", never the fund\'s name; the owner reads why '
      'it '
      'has no actions (Story 6.3)', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDetail(
      tester,
      id: 'to-pf',
      ledger: TestLedger(
        bookLedger([
          (bookTransfer as Transfer).copyWith(
            id: 'to-pf',
            to: const AccountRef.privateFundOf('m-lan'),
            createdBy: 'uid-lan',
          ),
        ]),
      ),
    );
    expect(
      find.bySemanticsLabel(
        vi.recordFieldSemantics(vi.recordToLabel, vi.bookPrivateFundOf('Lan')),
      ),
      findsOneWidget,
    );
    expect(_inDetail(find.text(vi.bookPrivateFundOf('Lan'))), findsOneWidget);
    expect(_inDetail(find.byType(PrivateFundBadge)), findsOneWidget);
    // Another member created it: only they or Lan change it
    // (creatorOrFundHolder).
    expect(find.byKey(_edit), findsNothing);
    expect(find.byKey(_delete), findsNothing);
    expect(find.byKey(_repin), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(_privateReason)).data,
      vi.transactionDetailPrivateFundReason('Lan'),
    );
    semantics.dispose();
  });

  testWidgets("another member's transfer into the user's private funds, not "
      'pinned yet: it waits for the pin, no actions (Story 6.3)', (
    tester,
  ) async {
    await pumpDetail(
      tester,
      id: 'to-me',
      ledger: TestLedger(
        bookLedger([
          (bookTransfer as Transfer).copyWith(
            id: 'to-me',
            to: const AccountRef.privateFundOf(testMembershipId),
            createdBy: 'uid-lan',
          ),
        ]),
      ),
    );
    expect(find.byKey(_edit), findsNothing);
    expect(find.byKey(_privateReason), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(_pinPending)).data,
      vi.transactionDetailPinPending,
    );
  });

  testWidgets('the fund owner has every action on a transfer another member '
      'made into their fund, and moves it to another fund (Story 6.3)', (
    tester,
  ) async {
    final server = bookServer();
    final sidePath = _seedTransferToMe(server);
    await pumpRecord(tester, server, location: '/book/transaction/to-me');

    expect(_inDetail(find.text('Quỹ A')), findsOneWidget);
    expect(find.byKey(_edit), findsOneWidget);
    expect(find.byKey(_delete), findsOneWidget);
    expect(find.byKey(_privateReason), findsNothing);
    await tester.ensureVisible(find.byKey(_repin));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_repin));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account-picker-fund-a')), findsNothing);
    expect(
      find.byKey(const ValueKey('account-picker-$bookBankId')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('account-picker-fund-b')));
    await tester.pumpAndSettle();

    final side = server.document(sidePath)!;
    expect(side['write_op'], 'repin');
    expect(side['fund_id'], 'fund-b');
    expect(side['created_by'], testUser.uid);
    expect(_inDetail(find.text('Quỹ B')), findsOneWidget);
    // Back to the first fund stays possible.
    expect(find.byKey(_repin), findsOneWidget);
  });

  testWidgets(
    '"Đổi Tài khoản riêng" refused: a snackbar says why, the side stays '
    'on its fund and S12 stays',
    (tester) async {
      final server = bookServer();
      final sidePath = _seedTransferToMe(server);
      final router = await pumpRecord(
        tester,
        server,
        location: '/book/transaction/to-me',
        overrides: [
          transactionUseCasesProvider.overrideWithValue(
            TransactionUseCases(_RefusingWriter()),
          ),
        ],
      );
      await tester.ensureVisible(find.byKey(_repin));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_repin));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-picker-fund-b')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('transaction-repin-failed-snackbar')),
        findsOneWidget,
      );
      expect(find.text(vi.failurePermissionDenied), findsOneWidget);
      expect(server.document(sidePath)!['fund_id'], 'fund-a');
      expect(currentPath(router), '/book/transaction/to-me');
    },
  );

  testWidgets('a transfer to the private fund of a member who is gone: the '
      'reason names a former member (Story 6.3)', (tester) async {
    await pumpDetail(
      tester,
      id: 'to-gone',
      ledger: TestLedger(
        bookLedger([
          (bookTransfer as Transfer).copyWith(
            id: 'to-gone',
            to: const AccountRef.privateFundOf('m-gone'),
            createdBy: 'uid-lan',
          ),
        ]),
      ),
    );
    expect(
      tester.widget<Text>(find.byKey(_privateReason)).data,
      vi.transactionDetailPrivateFundReason(vi.bookFormerMember),
    );
  });

  testWidgets("from another member's private fund into the user's: no "
      '"Sửa" or "Xoá", yet the fund owner moves it to another fund '
      '(Story 6.3)', (tester) async {
    final server = bookServer();
    for (final (id, name) in [('fund-a', 'Quỹ A'), ('fund-b', 'Quỹ B')]) {
      seedPrivateAccount(
        server,
        account(
          id,
          name: name,
          type: AccountType.fund,
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
    }
    seedTransaction(
      server,
      transfer(
        'pf-to-me',
        amount: vnd(200000),
        from: const AccountRef.privateFundOf(lanMembershipId),
        to: const AccountRef.privateFundOf(testMembershipId),
        createdBy: 'uid-lan',
      ),
    );
    final sidePath =
        '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
        '$transferSidesCollection/pf-to-me';
    server.serverWrite(
      sidePath,
      TransferSideDto(
        id: 'pf-to-me',
        side: TransferSide.dest,
        fundId: 'fund-a',
        createdBy: testUser.uid,
        createdAt: seededAt,
        stamp: WriteStamp(
          writeOp: WriteOp.create,
          writeId: 'seed-side',
          editedAt: seededAt,
          updatedBy: testUser.uid,
        ),
      ).toMap()..remove(LedgerFields.serverUpdatedAt),
    );
    await pumpRecord(tester, server, location: '/book/transaction/pf-to-me');

    expect(_inDetail(find.text('Quỹ A')), findsOneWidget);
    expect(find.byKey(_edit), findsNothing);
    expect(find.byKey(_delete), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(_privateReason)).data,
      vi.transactionDetailPrivateFundReason('Lan'),
    );
    await tester.ensureVisible(find.byKey(_repin));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_repin));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-picker-fund-b')));
    await tester.pumpAndSettle();

    final side = server.document(sidePath)!;
    expect(side['write_op'], 'repin');
    expect(side['fund_id'], 'fund-b');
    expect(_inDetail(find.text('Quỹ B')), findsOneWidget);
  });

  testWidgets('a transfer with a private fund side created by the user: '
      '"Sửa" and "Xoá"', (tester) async {
    await pumpDetail(
      tester,
      id: 'to-pf',
      ledger: TestLedger(
        bookLedger([
          (bookTransfer as Transfer).copyWith(
            id: 'to-pf',
            to: const AccountRef.privateFundOf('m-lan'),
            createdBy: testUser.uid,
          ),
        ]),
      ),
    );
    expect(find.byKey(_edit), findsOneWidget);
    expect(find.byKey(_delete), findsOneWidget);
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

  testWidgets('deleted on another device while open: "Giao dịch này đã bị '
      'xoá", the days left and "Mở Thùng rác", which opens the trash', (
    tester,
  ) async {
    final ledger = TestLedger(bookLedger());
    final router = await pumpDetail(tester, ledger: ledger);
    expect(_inDetail(find.text('Ăn uống › Đi chợ')), findsOneWidget);

    ledger.emit(
      bookLedger([
        (bookExpense as Expense).copyWith(deletedAt: testNow.toUtc()),
        bookIncome,
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text(vi.transactionDeleted), findsOneWidget);
    expect(find.text(vi.transactionDeletedBody(30)), findsOneWidget);
    expect(find.text(vi.transactionDetailGone), findsNothing);
    expect(find.byKey(_edit), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('transaction-detail-open-trash')),
    );
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/trash');
    expect(find.byKey(const ValueKey('trash-row-tx-chi')), findsOneWidget);
  });

  testWidgets('expanded: "Mở Thùng rác" closes the panel first', (
    tester,
  ) async {
    final ledger = TestLedger(bookLedger());
    final router = await pumpBook(tester, size: expandedSize, ledger: ledger);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('book-table')),
        matching: find.text('Ăn uống › Đi chợ'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TransactionDetailPanel), findsOneWidget);

    ledger.emit(
      bookLedger([
        (bookExpense as Expense).copyWith(deletedAt: testNow.toUtc()),
        bookIncome,
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('transaction-detail-open-trash')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TransactionDetailPanel), findsNothing);
    expect(currentPath(router), '/household/trash');
  });

  testWidgets('deleted more than 30 days ago, or an unknown ID: "Giao dịch '
      'này không còn trong Sổ"', (tester) async {
    await pumpDetail(
      tester,
      ledger: TestLedger(
        bookLedger([
          (bookExpense as Expense).copyWith(
            deletedAt: testNow.toUtc().subtract(const Duration(days: 31)),
          ),
        ]),
      ),
    );
    expect(find.text(vi.transactionDetailGone), findsOneWidget);
    expect(find.text(vi.transactionDetailGoneBody), findsOneWidget);
    expect(
      find.byKey(const ValueKey('transaction-detail-open-trash')),
      findsNothing,
    );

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

  group('delete (Story 3.11)', () {
    const cancel = ValueKey('transaction-delete-cancel');
    const confirm = ValueKey('transaction-delete-confirm');

    testWidgets('"Xoá" asks "Xoá Giao dịch này?" with "Huỷ" focused first; '
        '"Huỷ" writes nothing and S12 stays', (tester) async {
      final server = bookServer();
      final router = await pumpRecord(
        tester,
        server,
        location: '/book/transaction/tx-chi',
      );
      await tester.ensureVisible(find.byKey(_delete));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_delete));
      await tester.pumpAndSettle();

      expect(find.text(vi.transactionDeleteTitle), findsOneWidget);
      expect(find.text(vi.transactionDeleteBody), findsOneWidget);
      expect(hasFocusIn(find.byKey(cancel)), isTrue);
      final delete = tester.widget<TextButton>(find.byKey(confirm));
      expect(
        delete.style!.foregroundColor!.resolve({}),
        Theme.of(tester.element(find.byKey(confirm))).colorScheme.error,
      );

      await tester.tap(find.byKey(cancel));
      await tester.pumpAndSettle();
      expect(find.text(vi.transactionDeleteTitle), findsNothing);
      expect(storedTransaction(server, 'tx-chi')!['deleted_at'], isNull);
      expect(storedTransaction(server, 'tx-chi')!['write_op'], 'create');
      expect(currentPath(router), '/book/transaction/tx-chi');
      expect(_inDetail(find.text('Ăn uống › Đi chợ')), findsOneWidget);
    });

    testWidgets('confirmed: soft-deleted, S12 closes and says "Đã chuyển '
        'Giao dịch vào Thùng rác."', (tester) async {
      final server = bookServer();
      final router = await pumpRecord(
        tester,
        server,
        location: '/book/transaction/tx-chi',
      );
      await deleteFromDetail(tester);

      final doc = storedTransaction(server, 'tx-chi')!;
      expect(doc['deleted_at'], isA<DateTime>());
      expect(doc['write_op'], 'delete');
      expect(currentPath(router), '/book');
      expect(
        find.byKey(const ValueKey('transaction-deleted-snackbar')),
        findsOneWidget,
      );
      expect(find.text(vi.transactionDeletedSnackbar), findsOneWidget);
      expect(bookRow('tx-chi'), findsNothing);
    });

    testWidgets('a transfer with a fee: the body says the fee goes too; both '
        'are deleted in one batch', (tester) async {
      // The fee as the app writes it: its ID comes from the transfer's.
      final feeId = transferFeeId('tx-ck');
      final server = bookServer([
        bookTransfer,
        (bookFee as Expense).copyWith(id: feeId),
      ]);
      await pumpRecord(tester, server, location: '/book/transaction/tx-ck');
      await tester.ensureVisible(find.byKey(_delete));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_delete));
      await tester.pumpAndSettle();
      expect(find.text(vi.transactionDeleteBodyWithFee), findsOneWidget);

      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();
      final transfer = storedTransaction(server, 'tx-ck')!;
      final fee = storedTransaction(server, feeId)!;
      expect(transfer['deleted_at'], isA<DateTime>());
      expect(fee['deleted_at'], transfer['deleted_at']);
      expect(fee['write_id'], transfer['write_id']);
    });

    testWidgets('a failure shows in a snackbar and S12 stays', (tester) async {
      final server = bookServer();
      final router = await pumpRecord(
        tester,
        server,
        location: '/book/transaction/tx-chi',
        overrides: [
          transactionUseCasesProvider.overrideWithValue(
            TransactionUseCases(_RefusingWriter()),
          ),
        ],
      );
      await deleteFromDetail(tester);
      expect(find.text(vi.failurePermissionDenied), findsOneWidget);
      expect(currentPath(router), '/book/transaction/tx-chi');
      expect(storedTransaction(server, 'tx-chi')!['deleted_at'], isNull);
    });

    testWidgets('"Sửa" opens S11 editing it; closing gives the focus back to '
        '"Sửa"', (tester) async {
      final server = bookServer();
      final router = await pumpRecord(
        tester,
        server,
        location: '/book/transaction/tx-chi',
      );
      await tester.ensureVisible(find.byKey(_edit));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_edit));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/transaction/edit/tx-chi');
      expect(find.text(vi.recordEditTitle), findsOneWidget);

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/book/transaction/tx-chi');
      expect(hasFocusIn(find.byKey(_edit)), isTrue);
    });
  });

  group('sync issues (Story 3.12)', () {
    testWidgets('opening S12 of a transaction whose edit was not kept marks '
        'it seen, after the first frame', (tester) async {
      final issues = MemorySyncIssuesRepository(
        issues: SyncIssues(
          rejected: [
            refusedChange(
              'w1',
              reason: RejectReason.olderEdit,
              transactions: [bookExpense],
            ),
          ],
        ),
      );
      await pumpBook(
        tester,
        location: '/book/transaction/tx-chi',
        overrides: [syncIssuesOverride(issues)],
      );
      expect(issues.seen, [(testHouseholdId, 'tx-chi')]);
      // Once: the batch is seen now.
      await tester.pumpAndSettle();
      expect(issues.seen, hasLength(1));
    });

    testWidgets('S12 of a transaction with nothing lost marks nothing', (
      tester,
    ) async {
      final issues = MemorySyncIssuesRepository();
      await pumpBook(
        tester,
        location: '/book/transaction/tx-chi',
        overrides: [syncIssuesOverride(issues)],
      );
      expect(issues.seen, isEmpty);
    });

    testWidgets('a change that could not sync: the reason as field-error and '
        '"Xem thay đổi cần xem lại" to the review', (tester) async {
      final issues = MemorySyncIssuesRepository(
        issues: SyncIssues(
          rejected: [
            refusedChange(
              'w1',
              reason: RejectReason.clockSkew,
              transactions: [bookExpense],
            ),
          ],
        ),
      );
      final router = await pumpBook(
        tester,
        location: '/book/transaction/tx-chi',
        overrides: [syncIssuesOverride(issues)],
      );
      final rejected = find.byKey(
        const ValueKey('transaction-detail-rejected'),
      );
      expect(
        find.descendant(
          of: rejected,
          matching: find.text(vi.syncReasonClockSkewTitle),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('transaction-detail-open-review')),
      );
      await tester.pumpAndSettle();
      expect(currentPath(router), '/sync-review');
      expect(find.text(vi.syncReviewTitle), findsOneWidget);
    });
  });
}

/// A writer the server always refuses.
/// Seeds the user's private funds "Quỹ A" and "Quỹ B" and the transfer
/// "to-me" Lan made from "Techcombank" into the user's private funds,
/// pinned to "Quỹ A" (Story 6.3); returns the path of its transfer side.
String _seedTransferToMe(MemoryLedgerServer server) {
  for (final (id, name) in [('fund-a', 'Quỹ A'), ('fund-b', 'Quỹ B')]) {
    seedPrivateAccount(
      server,
      account(
        id,
        name: name,
        type: AccountType.fund,
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
  }
  seedTransaction(
    server,
    transfer(
      'to-me',
      amount: vnd(200000),
      from: owned(bookBankId),
      to: const AccountRef.privateFundOf(testMembershipId),
      createdBy: 'uid-lan',
    ),
  );
  final sidePath =
      '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
      '$transferSidesCollection/to-me';
  server.serverWrite(
    sidePath,
    TransferSideDto(
      id: 'to-me',
      side: TransferSide.dest,
      fundId: 'fund-a',
      createdBy: testUser.uid,
      createdAt: seededAt,
      stamp: WriteStamp(
        writeOp: WriteOp.create,
        writeId: 'seed-side',
        editedAt: seededAt,
        updatedBy: testUser.uid,
      ),
    ).toMap()..remove(LedgerFields.serverUpdatedAt),
  );
  return sidePath;
}

final class _RefusingWriter implements LedgerWriter {
  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => const Err(PermissionDeniedFailure());
}
