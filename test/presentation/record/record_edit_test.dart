import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/open_transaction_detail.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/record/open_record_form.dart';

import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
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
    final kind = tester.widget<SegmentedButton<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, {TransactionKind.expense});
    expect(kind.onSelectionChanged, isNull);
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
    final kind = tester.widget<SegmentedButton<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, {TransactionKind.income});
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
        matching: find.text('Ăn uống › Đi chợ'),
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
}
