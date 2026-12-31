import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transfer_side_dto.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/balance_adjustment.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_fields.dart';

import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

const ValueKey<String> _edit = ValueKey('transaction-detail-edit');
const ValueKey<String> _kindLocked = ValueKey('record-form-kind-locked');

/// The fee of [bookTransfer] as the app writes it (its ID comes from the
/// transfer's).
final Transaction _fee = (bookFee as Expense).copyWith(
  id: transferFeeId('tx-ck'),
);

/// The text of the "Lưu" reason line.
String _reason(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(recordSaveReason)).data!;

/// Clears the amount (a long press on ⌫) and types [text].
Future<void> _retypeAmount(WidgetTester tester, String text) async {
  final backspace = find.byKey(const ValueKey('keypad-key-backspace'));
  await tester.ensureVisible(backspace);
  await tester.longPress(backspace);
  await tester.pump();
  await typeOnKeypad(tester, text);
}

/// Replaces the note with [text].
Future<void> _retypeNote(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.byKey(recordNote));
  await tester.enterText(find.byKey(recordNote), text);
  await tester.pumpAndSettle();
}

/// The private fund "Tài khoản riêng A" of the user (Story 6.1).
const String _fundA = 'acc-fund-a';

/// The private fund "Tài khoản riêng B" of the user.
const String _fundB = 'acc-fund-b';

/// Seeds the user's private funds [_fundA] and [_fundB].
void _seedFunds(MemoryLedgerServer server) {
  for (final (id, name) in [
    (_fundA, 'Tài khoản riêng A'),
    (_fundB, 'Tài khoản riêng B'),
  ]) {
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
}

/// Seeds the transfer "tx-to-fund", 100.000 ₫ "Techcombank" → [_fundA],
/// as the app writes it: the shared-book transfer with the `pf:` alias
/// and its side in the private zone of the user (AD-4).
void _seedTransferToFund(MemoryLedgerServer server) {
  const id = 'tx-to-fund';
  seedTransaction(
    server,
    transfer(
      id,
      amount: vnd(100000),
      from: owned(bookBankId),
      to: const AccountRef.privateFundOf(testMembershipId),
      createdBy: testUser.uid,
    ),
  );
  server.serverWrite(
    '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
    '$transferSidesCollection/$id',
    TransferSideDto(
      id: id,
      side: TransferSide.dest,
      fundId: _fundA,
      createdBy: testUser.uid,
      createdAt: seededAt,
      // The same write as the transfer's seed.
      stamp: WriteStamp(
        writeOp: WriteOp.create,
        writeId: 'seed-$id',
        editedAt: seededAt,
        updatedBy: 'owner-uid',
      ),
    ).toMap()..remove(LedgerFields.serverUpdatedAt),
  );
}

Finder _accountRow(String id) => find.byKey(ValueKey('account-picker-$id'));

/// The ⇄ button of the form.
IconButton _swapButton(WidgetTester tester) => tester.widget<IconButton>(
  find.descendant(
    of: find.byKey(recordSwap),
    matching: find.byType(IconButton),
  ),
);

/// Opens S12 of [id] in the book, then "Sửa".
Future<void> _openEdit(WidgetTester tester, String id) async {
  await tester.ensureVisible(find.byKey(_edit));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(_edit));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('an expense: "Sửa Giao dịch" filled with its values, the kind '
      'shown but locked, not dirty: ✕ closes at once', (tester) async {
    final server = bookServer();
    final router = await pumpRecord(
      tester,
      server,
      location: '/book/transaction/tx-chi',
    );
    await _openEdit(tester, 'tx-chi');

    expect(currentPath(router), '/transaction/edit/tx-chi');
    expect(find.text(vi.recordEditTitle), findsOneWidget);
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(392000)));
    expect(saveEnabled(tester), isTrue);
    expect(find.text('Ăn uống › Đi chợ'), findsOneWidget);
    expect(find.text('Ví'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(recordNote)).controller!.text,
      'Chợ',
    );
    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.expense);
    expect(kind.onSelected, isNull);
    expect(find.byKey(_kindLocked), findsOneWidget);
    expect(find.text(vi.recordEditKindLocked), findsOneWidget);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmDialog), findsNothing);
    expect(currentPath(router), '/book/transaction/tx-chi');
  });

  testWidgets('a change, then ✕: "Bỏ thay đổi?"; "Bỏ" closes, nothing '
      'written', (tester) async {
    final server = bookServer();
    final router = await pumpRecord(
      tester,
      server,
      location: '/transaction/edit/tx-chi',
    );
    await _retypeNote(tester, 'Chợ sáng');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text(vi.recordEditDiscardTitle), findsOneWidget);
    expect(find.text(vi.discardChangesBody), findsOneWidget);
    expect(find.text(vi.recordDiscardTitle), findsNothing);

    await tester.tap(find.text(vi.discardChangesDiscard));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/home');
    expect(storedTransaction(server, 'tx-chi')!['note'], 'Chợ');
    expect(storedTransaction(server, 'tx-chi')!['write_op'], 'create');
  });

  testWidgets('"Lưu" writes an update by the user, keeps the creator; S12 '
      'shows the new amount and the last editor; the snackbar says it; the '
      'focus is back on "Sửa"; the draft of a new transaction stays', (
    tester,
  ) async {
    final server = bookServer();
    final draft = RecordDraft(
      kind: TransactionKind.income,
      expression: '77000',
      occurredOn: CalendarDay(2026, 11, 24),
      minuteOfDay: 600,
    );
    final drafts = MemoryRecordDraftRepository();
    final router = await pumpRecord(
      tester,
      server,
      location: '/book/transaction/tx-chi',
      drafts: drafts,
    );
    // A draft of a new transaction left on the device.
    drafts.stored['${testUser.uid}/$testHouseholdId'] = draft;
    await _openEdit(tester, 'tx-chi');

    await _retypeAmount(tester, '400k');
    await _retypeNote(tester, 'Chợ sáng');
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(400000)));
    await tapShown(tester, find.byKey(recordSave));

    final doc = storedTransaction(server, 'tx-chi')!;
    expect(doc['write_op'], 'update');
    expect(doc['amount'], 400000);
    expect(doc['note'], 'Chợ sáng');
    expect(doc['kind'], 'expense');
    expect(doc['updated_by'], testUser.uid);
    expect(doc['created_by'], 'uid-lan');
    expect(doc['created_at'], bookExpense.createdAt);
    expect(currentPath(router), '/book/transaction/tx-chi');
    expect(find.text(vi.recordSaved('Chi', _vnd(400000))), findsOneWidget);
    expect(find.text('Chợ sáng'), findsWidgets);
    expect(hasFocusIn(find.byKey(_edit)), isTrue);
    expect(drafts.stored['${testUser.uid}/$testHouseholdId'], draft);
  });

  testWidgets('a day and time left as they were keep the stored day and '
      'moment, even when the moment falls on another local day', (
    tester,
  ) async {
    final day = CalendarDay(2026, 11, 24);
    final moment = DateTime(2026, 11, 25, 0, 30).toUtc();
    final server = bookServer([
      (bookExpense as Expense).copyWith(occurredOn: day, occurredAt: moment),
    ]);
    await pumpRecord(tester, server, location: '/transaction/edit/tx-chi');
    await _retypeNote(tester, 'Chỉ đổi ghi chú');
    await tapShown(tester, find.byKey(recordSave));

    final doc = storedTransaction(server, 'tx-chi')!;
    expect(doc['write_op'], 'update');
    expect(doc['occurred_on'], '2026-11-24');
    expect(doc['occurred_at'], moment);
  });

  testWidgets('a day moved back while editing is written: the new day and '
      'moment', (tester) async {
    final server = bookServer();
    await pumpRecord(tester, server, location: '/transaction/edit/tx-chi');
    await tapShown(tester, find.byKey(recordDatePrev));
    await tapShown(tester, find.byKey(recordSave));

    final doc = storedTransaction(server, 'tx-chi')!;
    expect(doc['write_op'], 'update');
    expect(doc['occurred_on'], '2026-11-23');
    expect(doc['occurred_at'], localAt(CalendarDay(2026, 11, 23), 20, 5));
  });

  testWidgets('a hidden category and a hidden account it is on stay in the '
      'form and save', (tester) async {
    final server = bookServer([
      expense(
        'tx-hidden',
        amount: vnd(50000),
        categoryId: 'cat-hidden',
        account: owned('acc-hidden'),
        createdBy: testUser.uid,
      ),
    ]);
    seedAccount(server, account('acc-hidden', name: 'Ví cũ', hidden: true));
    seedCategory(
      server,
      category('cat-hidden', name: 'Quà cũ', hidden: true, sortOrder: 9),
    );
    await pumpRecord(tester, server, location: '/transaction/edit/tx-hidden');
    expect(find.text('Quà cũ'), findsOneWidget);
    expect(find.text('Ví cũ'), findsOneWidget);
    expect(saveEnabled(tester), isTrue);

    await _retypeNote(tester, 'Hoa');
    await tapShown(tester, find.byKey(recordSave));
    final doc = storedTransaction(server, 'tx-hidden')!;
    expect(doc['write_op'], 'update');
    expect(doc['category_id'], 'cat-hidden');
    expect(doc['account_id'], 'acc-hidden');
    expect(doc['note'], 'Hoa');
  });

  testWidgets('an income is filled as an income', (tester) async {
    final server = bookServer();
    await pumpRecord(tester, server, location: '/transaction/edit/tx-thu');
    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.income);
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(5000000)));
    expect(find.text('Lương'), findsOneWidget);
    expect(find.text('Techcombank'), findsOneWidget);
  });

  group('a transfer with a fee', () {
    testWidgets('filled with its sides and fee; a new fee updates the fee in '
        'the same batch', (tester) async {
      final server = bookServer([bookTransfer, _fee]);
      await pumpRecord(tester, server, location: '/transaction/edit/tx-ck');
      expect(saveLabel(tester), vi.recordSaveAmount(_vnd(2000000)));
      expect(find.text('Techcombank'), findsOneWidget);
      expect(find.text('MoMo'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(recordFeeAmount)).controller!.text,
        '3.300',
      );
      expect(find.byKey(_kindLocked), findsOneWidget);

      await tester.ensureVisible(find.byKey(recordFeeAmount));
      await tester.enterText(find.byKey(recordFeeAmount), '5.000');
      await tester.pumpAndSettle();
      await tapShown(tester, find.byKey(recordSave));

      final transfer = storedTransaction(server, 'tx-ck')!;
      final fee = storedTransaction(server, _fee.id)!;
      expect(transfer['write_op'], 'update');
      expect(fee['write_op'], 'update');
      expect(fee['amount'], 5000);
      expect(fee['write_id'], transfer['write_id']);
    });

    testWidgets('an emptied fee deletes it in the same batch', (tester) async {
      final server = bookServer([bookTransfer, _fee]);
      await pumpRecord(tester, server, location: '/transaction/edit/tx-ck');
      await tester.ensureVisible(find.byKey(recordFeeAmount));
      await tester.enterText(find.byKey(recordFeeAmount), '');
      await tester.pumpAndSettle();
      await tapShown(tester, find.byKey(recordSave));

      final transfer = storedTransaction(server, 'tx-ck')!;
      final fee = storedTransaction(server, _fee.id)!;
      expect(transfer['write_op'], 'update');
      expect(fee['write_op'], 'delete');
      expect(fee['deleted_at'], isA<DateTime>());
    });

    testWidgets('a fee removed by an earlier edit: no fee in the form; one '
        'typed is added back in the same batch', (tester) async {
      final server = bookServer([
        bookTransfer,
        (_fee as Expense).copyWith(deletedAt: testNow.toUtc()),
      ]);
      await pumpRecord(tester, server, location: '/transaction/edit/tx-ck');
      expect(find.byKey(recordFeeAmount), findsNothing);
      expect(saveEnabled(tester), isTrue);

      await tapShown(tester, find.byKey(recordFee));
      await tester.ensureVisible(find.byKey(recordFeeAmount));
      await tester.enterText(find.byKey(recordFeeAmount), '3.300');
      await tester.pumpAndSettle();
      expect(saveEnabled(tester), isTrue);
      await tapShown(tester, find.byKey(recordSave));

      final transfer = storedTransaction(server, 'tx-ck')!;
      final fee = storedTransaction(server, _fee.id)!;
      expect(fee['write_op'], 'create');
      expect(fee['write_id'], transfer['write_id']);
      expect(fee['deleted_at'], isNull);
      expect(fee['amount'], 3300);
    });
  });

  testWidgets('deleted on another device while the form is open: "Lưu" off, '
      '"Giao dịch này đã bị xoá"', (tester) async {
    final server = bookServer();
    await pumpRecord(tester, server, location: '/transaction/edit/tx-chi');
    expect(saveEnabled(tester), isTrue);

    const path = 'households/$testHouseholdId/transactions/tx-chi';
    server.serverWrite(path, {
      ...server.document(path)!,
      'deleted_at': testNow.toUtc(),
      'write_op': 'delete',
      'edited_at': testNow.toUtc(),
    });
    await tester.pumpAndSettle();
    expect(saveEnabled(tester), isFalse);
    expect(_reason(tester), vi.transactionDeleted);
  });

  testWidgets('expanded: the panel "Sửa Giao dịch" over S12; "Lưu" closes '
      'it and the focus is back on "Sửa"', (tester) async {
    final server = bookServer();
    await pumpRecord(tester, server, location: '/book', size: expandedSize);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('book-table')),
        matching: find.textContaining('Đi chợ'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TransactionDetailPanel), findsOneWidget);
    await _openEdit(tester, 'tx-chi');

    expect(find.byType(RecordFormPanel), findsOneWidget);
    expect(find.bySemanticsLabel(vi.recordEditTitle), findsWidgets);
    await _retypeNote(tester, 'Chợ chiều');
    await tapShown(tester, find.byKey(recordSave));

    expect(find.byType(RecordFormPanel), findsNothing);
    expect(find.byType(TransactionDetailPanel), findsOneWidget);
    expect(storedTransaction(server, 'tx-chi')!['note'], 'Chợ chiều');
    expect(hasFocusIn(find.byKey(_edit)), isTrue);
  });

  group('an edit keeps the zone (Story 6.2) or moves it (Story 6.5)', () {
    testWidgets('a shared-book expense: the account picker has no private '
        'fund of the user', (tester) async {
      final server = bookServer();
      _seedFunds(server);
      await pumpRecord(tester, server, location: '/transaction/edit/tx-chi');
      await tapShown(tester, find.byKey(recordAccount));

      expect(_accountRow(bookWalletId), findsOneWidget);
      expect(_accountRow(bookBankId), findsOneWidget);
      expect(_accountRow(_fundA), findsNothing);
      expect(_accountRow(_fundB), findsNothing);
    });

    testWidgets('a transfer to a private fund: Đích offers only that fund, '
        'Nguồn only shared accounts; ⇄ is off and says why', (tester) async {
      final handle = tester.ensureSemantics();
      final server = bookServer();
      _seedFunds(server);
      _seedTransferToFund(server);
      await pumpRecord(
        tester,
        server,
        location: '/transaction/edit/tx-to-fund',
      );
      expect(find.text('Techcombank'), findsOneWidget);
      expect(find.text('Tài khoản riêng A'), findsOneWidget);

      final swap = _swapButton(tester);
      expect(swap.onPressed, isNull);
      expect(swap.tooltip, vi.recordSwapKeepsZone);
      expect(find.byTooltip(vi.recordSwapKeepsZone), findsOneWidget);
      expect(find.byTooltip(vi.recordSwap), findsNothing);
      expect(
        tester
            .getSemantics(
              find.descendant(
                of: find.byKey(recordSwap),
                matching: find.byType(IconButton),
              ),
            )
            .tooltip,
        vi.recordSwapKeepsZone,
      );

      await tapShown(tester, find.byKey(recordTo));
      expect(_accountRow(_fundA), findsOneWidget);
      expect(_accountRow(_fundB), findsNothing);
      expect(_accountRow(bookWalletId), findsNothing);
      expect(_accountRow(bookMomoId), findsNothing);
      expect(_accountRow(bookBankId), findsNothing);
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();

      // Nguồn: the shared accounts keep it; the user's other fund moves
      // it into their private zone (Story 6.5); its own fund is Đích.
      await tapShown(tester, find.byKey(recordFrom));
      expect(_accountRow(bookWalletId), findsOneWidget);
      expect(_accountRow(bookBankId), findsOneWidget);
      expect(_accountRow(_fundA), findsNothing);
      expect(_accountRow(_fundB), findsOneWidget);
      await tapShown(tester, _accountRow(bookWalletId));
      await tapShown(tester, find.byKey(recordSave));

      final doc = storedTransaction(server, 'tx-to-fund')!;
      expect(doc['write_op'], 'update');
      expect(doc['account_id'], bookWalletId);
      expect(doc['to_account_id'], 'pf:$testMembershipId');
      handle.dispose();
    });

    testWidgets('an income the user recorded moves into their private fund '
        'and back: a tombstone where it was, the same ID where it goes '
        '(Story 6.5)', (tester) async {
      final server = bookServer();
      _seedFunds(server);
      final zone =
          '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
          '$transactionsCollection/tx-thu';
      await pumpRecord(tester, server, location: '/transaction/edit/tx-thu');
      await tapShown(tester, find.byKey(recordAccount));
      // The user's funds, next to the shared accounts.
      expect(_accountRow(bookBankId), findsOneWidget);
      expect(_accountRow(_fundA), findsOneWidget);
      expect(_accountRow(_fundB), findsOneWidget);
      await tapShown(tester, _accountRow(_fundA));
      await tapShown(tester, find.byKey(recordSave));

      final tombstone = storedTransaction(server, 'tx-thu')!;
      expect(tombstone['write_op'], 'move_out');
      expect(tombstone['moved'], isTrue);
      expect(tombstone.containsKey('amount'), isFalse);
      expect(tombstone.containsKey('account_id'), isFalse);
      final moved = server.document(zone)!;
      expect(moved['write_op'], 'create');
      expect(moved['account_id'], _fundA);
      expect(moved['amount'], 5000000);

      await pumpRecord(tester, server, location: '/transaction/edit/tx-thu');
      await tapShown(tester, find.byKey(recordAccount));
      await tapShown(tester, _accountRow(bookBankId));
      await tapShown(tester, find.byKey(recordSave));

      final back = storedTransaction(server, 'tx-thu')!;
      expect(back['write_op'], 'move_in');
      expect(back['account_id'], bookBankId);
      expect(back.containsKey('moved'), isFalse);
      expect(server.document(zone)!['moved'], isTrue);
    });

    testWidgets("an editor's adjustment of their own fund, whose adjustment "
        'category has no document: the category field says "Điều chỉnh số '
        'dư"', (tester) async {
      final server = bookServer();
      _seedFunds(server);
      const id = 'tx-own-adjust';
      final adjustment = income(
        id,
        amount: vnd(50000),
        categoryId: adjustmentCategoryId(testHouseholdId, CategoryKind.income),
        account: owned(_fundA),
        createdBy: testUser.uid,
        origin: TransactionOrigin.adjustment,
      );
      server.serverWrite(
        '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
        '$transactionsCollection/$id',
        TransactionDto.fromTransaction(
          adjustment,
          accountId: _fundA,
          toAccountId: null,
          stamp: WriteStamp(
            writeOp: WriteOp.create,
            writeId: 'seed-$id',
            editedAt: seededAt,
            updatedBy: testUser.uid,
          ),
        ).toMap()..remove(LedgerFields.serverUpdatedAt),
      );
      await pumpRecord(
        tester,
        server,
        role: HouseholdRole.editor,
        location: '/transaction/edit/$id',
      );

      expect(
        find.descendant(
          of: find.byKey(recordCategory),
          matching: find.text(vi.balanceAdjustmentCategoryName),
        ),
        findsOneWidget,
      );
      expect(find.text(vi.recordPickCategory), findsNothing);
    });

    testWidgets("a transfer to another member's private funds, by the user: "
        'Đích stays locked on "Tài khoản riêng của Lan", ⇄ is off; the amount '
        'and '
        'Nguồn change (Story 6.3)', (tester) async {
      final handle = tester.ensureSemantics();
      final server = bookServer();
      seedTransaction(
        server,
        transfer(
          'tx-to-lan',
          amount: vnd(200000),
          from: owned(bookBankId),
          to: const AccountRef.privateFundOf(lanMembershipId),
          createdBy: testUser.uid,
        ),
      );
      await pumpRecord(tester, server, location: '/transaction/edit/tx-to-lan');
      final to = tester.widget<RecordPickerField>(find.byKey(recordTo));
      expect(to.value, vi.bookPrivateFundOf('Lan'));
      expect(to.locked, isTrue);
      expect(to.onTap, isNull);
      expect(to.hint, vi.recordToMemberFundLocked);
      expect(
        tester.getSemantics(find.byKey(recordTo)).hint,
        vi.recordToMemberFundLocked,
      );
      final swap = _swapButton(tester);
      expect(swap.onPressed, isNull);
      expect(swap.tooltip, vi.recordSwapMemberFund);

      await _retypeAmount(tester, '250k');
      await tapShown(tester, find.byKey(recordFrom));
      await tapShown(tester, _accountRow(bookWalletId));
      await tapShown(tester, find.byKey(recordSave));

      final doc = storedTransaction(server, 'tx-to-lan')!;
      expect(doc['write_op'], 'update');
      expect(doc['amount'], 250000);
      expect(doc['account_id'], bookWalletId);
      expect(doc['to_account_id'], 'pf:$lanMembershipId');
      handle.dispose();
    });

    testWidgets('a transfer between shared accounts: ⇄ stays on', (
      tester,
    ) async {
      final server = bookServer();
      _seedFunds(server);
      await pumpRecord(tester, server, location: '/transaction/edit/tx-ck');

      final swap = _swapButton(tester);
      expect(swap.onPressed, isNotNull);
      expect(swap.tooltip, vi.recordSwap);
      await tapShown(tester, find.byKey(recordTo));
      expect(_accountRow(bookWalletId), findsOneWidget);
      expect(_accountRow(_fundA), findsOneWidget);
    });

    testWidgets('a transfer between shared accounts the user recorded moves '
        'into their private zone with an own fund on each side; "Lưu" is '
        'off half way (Story 6.5)', (tester) async {
      final server = bookServer();
      _seedFunds(server);
      await pumpRecord(tester, server, location: '/transaction/edit/tx-ck');

      await tapShown(tester, find.byKey(recordFrom));
      expect(_accountRow(_fundA), findsOneWidget);
      expect(_accountRow(_fundB), findsOneWidget);
      await tapShown(tester, _accountRow(_fundA));
      expect(_reason(tester), vi.recordTransferZonePair);

      await tapShown(tester, find.byKey(recordTo));
      expect(_accountRow(_fundB), findsOneWidget);
      await tapShown(tester, _accountRow(_fundB));
      expect(find.byKey(recordSaveReason), findsNothing);
      await tapShown(tester, find.byKey(recordSave));

      expect(storedTransaction(server, 'tx-ck')!['moved'], isTrue);
      final moved = server.document(
        '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
        '$transactionsCollection/tx-ck',
      )!;
      expect(moved['account_id'], _fundA);
      expect(moved['to_account_id'], _fundB);
    });
  });
}
