// S11 opened as a copy of a saved transaction (Story 11.1): what is copied,
// what is not, the date choice, and the transaction a save writes.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/open_record_form.dart';

import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_currency_rates_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

final CalendarDay _oldDay = CalendarDay(2026, 11, 3);

/// The expense to copy: 392.000 ₫ on 03/11 at 10:15 with a note and a tag.
final Transaction _source =
    expense(
      'tx-src',
      amount: vnd(392000),
      categoryId: bookMarketId,
      account: owned(bookWalletId),
      occurredOn: _oldDay,
      occurredAt: localAt(_oldDay, 10, 15),
      note: 'Đổ xăng',
      tags: ['xăng'],
      createdBy: 'uid-lan',
    ).copyWith(
      createdAt: localAt(_oldDay, 10, 16),
      editedAt: localAt(_oldDay, 10, 16),
    );

/// The fee of [bookTransfer] as the app writes it.
final Transaction _fee = (bookFee as Expense).copyWith(
  id: transferFeeId('tx-ck'),
);

String _copyLocation(String id, {bool keepDate = false}) =>
    '/transaction/new/expense?copy=$id${keepDate ? '&keepDate=1' : ''}';

List<Map<String, Object?>> _copies(MemoryLedgerServer server) => [
  for (final doc in storedTransactions(server))
    if (doc['origin'] == 'copy') doc,
];

void main() {
  testWidgets('"Giữ ngày gốc": filled with the original, on its day, not '
      'saved; ✕ closes at once', (tester) async {
    final server = bookServer([_source]);
    final router = await pumpRecord(
      tester,
      server,
      location: _copyLocation('tx-src', keepDate: true),
    );

    expect(find.text(_vi.recordCopyTitle), findsOneWidget);
    expect(saveLabel(tester), _vi.recordSaveAmount(_vnd(392000)));
    expect(saveEnabled(tester), isTrue);
    expect(find.text('Ăn uống › Đi chợ'), findsOneWidget);
    expect(find.text('Ví'), findsOneWidget);
    expect(find.textContaining('xăng'), findsWidgets);
    expect(
      tester.widget<TextField>(find.byKey(recordNote)).controller!.text,
      'Đổ xăng',
    );
    expect(find.textContaining('03/11/2026'), findsWidgets);
    expect(storedTransactions(server), hasLength(1));

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text(_vi.recordDiscardTitle), findsNothing);
    expect(currentPath(router), isNot(startsWith('/transaction/new')));
  });

  testWidgets('"Lưu" writes a new independent transaction with origin copy '
      'by the copier; the original stays', (tester) async {
    final server = bookServer([_source]);
    await pumpRecord(
      tester,
      server,
      location: _copyLocation('tx-src', keepDate: true),
    );
    await tapShown(tester, find.byKey(recordSave));

    final copies = _copies(server);
    expect(copies, hasLength(1));
    final copy = copies.single;
    expect(copy['id'], isNot('tx-src'));
    expect(copy['amount'], 392000);
    expect(copy['kind'], 'expense');
    expect(copy['category_id'], bookMarketId);
    expect(copy['note'], 'Đổ xăng');
    expect(copy['tags'], ['xăng']);
    expect(copy['occurred_on'], _oldDay.iso);
    expect(copy['created_by'], testUser.uid);
    final original = storedTransaction(server, 'tx-src')!;
    expect(original['origin'], 'normal');
    expect(original['created_by'], 'uid-lan');
    expect(original['write_op'], 'create');
  });

  testWidgets('"Lấy hôm nay": today, the other fields as the original', (
    tester,
  ) async {
    final server = bookServer([_source]);
    await pumpRecord(tester, server, location: _copyLocation('tx-src'));
    expect(saveLabel(tester), _vi.recordSaveAmount(_vnd(392000)));
    await tapShown(tester, find.byKey(recordSave));

    final copy = _copies(server).single;
    expect(copy['occurred_on'], bookToday.iso);
    expect(copy['amount'], 392000);
    expect(copy['note'], 'Đổ xăng');
  });

  testWidgets('a transfer: both sides, the fee and the note are copied; saved '
      'as a transfer with origin copy and its own fee', (tester) async {
    final server = bookServer([bookTransfer, _fee]);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer?copy=tx-ck&keepDate=1',
    );
    expect(find.text(_vi.recordCopyTitle), findsOneWidget);
    expect(find.text('Techcombank'), findsWidgets);
    expect(find.text('MoMo'), findsWidgets);
    expect(saveEnabled(tester), isTrue);
    await tapShown(tester, find.byKey(recordSave));

    final transferCopy = _copies(server)
        .singleWhere((doc) => doc['kind'] == 'transfer');
    expect(transferCopy['id'], isNot('tx-ck'));
    expect(transferCopy['amount'], 2000000);
    expect(transferCopy['created_by'], testUser.uid);
    expect(
      storedTransactions(server)
          .where((doc) => doc['fee_of'] == transferCopy['id']),
      hasLength(1),
    );
  });

  testWidgets("a transfer into another member's private fund: Đích is "
      'blank and "Lưu" is off', (tester) async {
    final server = bookServer([
      (bookTransfer as Transfer).copyWith(
        id: 'to-pf',
        to: const AccountRef.privateFundOf('m-lan'),
        createdBy: 'uid-lan',
      ),
    ]);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer?copy=to-pf',
    );
    expect(find.text(_vi.recordCopyTitle), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
    expect(find.text(_vi.bookPrivateFundOf('Lan')), findsNothing);
  });

  testWidgets('an account that is gone: the account is blank, "Lưu" is '
      'off', (tester) async {
    final server = bookServer([_source]);
    seedAccount(server, account(bookWalletId, name: 'Ví', deletedAt: seededAt));
    await pumpRecord(tester, server, location: _copyLocation('tx-src'));
    expect(saveEnabled(tester), isFalse);
    expect(find.text('Ví'), findsNothing);
  });

  testWidgets('an original that is gone: the form opens empty, as a new '
      'transaction', (tester) async {
    final server = bookServer([_source]);
    await pumpRecord(tester, server, location: _copyLocation('no-such-id'));
    expect(find.text(_vi.recordFormTitle), findsOneWidget);
    expect(find.text(_vi.recordCopyTitle), findsNothing);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('a fee is not copied: the form opens empty', (tester) async {
    final server = bookServer([bookTransfer, _fee]);
    await pumpRecord(
      tester,
      server,
      location: _copyLocation(transferFeeId('tx-ck')),
    );
    expect(find.text(_vi.recordCopyTitle), findsNothing);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('a viewer opening the route cannot save', (tester) async {
    final server = bookServer([_source]);
    await pumpRecord(
      tester,
      server,
      role: HouseholdRole.viewer,
      location: _copyLocation('tx-src'),
    );
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('"Giữ ngày gốc" keeps the hour and minute of the original', (
    tester,
  ) async {
    final server = bookServer([_source]);
    await pumpRecord(
      tester,
      server,
      location: _copyLocation('tx-src', keepDate: true),
    );
    await tapShown(tester, find.byKey(recordSave));
    final at = (_copies(server).single['occurred_at']! as DateTime).toLocal();
    expect((at.hour, at.minute), (10, 15));
  });

  testWidgets('a soft-deleted source opens an empty form', (tester) async {
    final server = bookServer([_source.copyWith(deletedAt: seededAt)]);
    await pumpRecord(tester, server, location: _copyLocation('tx-src'));
    expect(find.text(_vi.recordCopyTitle), findsNothing);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('a balance adjustment source opens an empty form', (
    tester,
  ) async {
    final server = bookServer([
      (_source as Expense).copyWith(
        id: 'tx-adj',
        origin: TransactionOrigin.adjustment,
      ),
    ]);
    await pumpRecord(tester, server, location: _copyLocation('tx-adj'));
    expect(find.text(_vi.recordCopyTitle), findsNothing);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('a draft on the device is not opened over a copy and is left '
      'untouched after an edit and close', (tester) async {
    final server = bookServer([_source]);
    final draft = RecordDraft(
      kind: TransactionKind.income,
      expression: '77000',
      occurredOn: CalendarDay(2026, 11, 24),
      minuteOfDay: 600,
    );
    final drafts = MemoryRecordDraftRepository();
    drafts.stored['${testUser.uid}/$testHouseholdId'] = draft;
    await pumpRecord(
      tester,
      server,
      location: _copyLocation('tx-src'),
      drafts: drafts,
    );
    expect(find.text(_vi.recordCopyTitle), findsOneWidget);
    expect(saveLabel(tester), _vi.recordSaveAmount(_vnd(392000)));
    await tester.ensureVisible(find.byKey(recordNote));
    await tester.enterText(find.byKey(recordNote), 'Đổi ghi chú');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_vi.discardChangesDiscard));
    await tester.pumpAndSettle();
    expect(drafts.stored['${testUser.uid}/$testHouseholdId'], draft);
  });

  testWidgets('a copied transfer keeps the fee amount and category; the fee '
      'belongs to the new copy', (tester) async {
    final server = bookServer([bookTransfer, _fee]);
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer?copy=tx-ck&keepDate=1',
    );
    await tapShown(tester, find.byKey(recordSave));
    final copy = _copies(server).single;
    final fee = storedTransactions(server)
        .singleWhere((doc) => doc['fee_of'] == copy['id']);
    expect(fee['amount'], 3300);
    expect(fee['category_id'], bookFeeCategoryId);
    expect(fee['origin'], 'fee');
  });

  testWidgets('a copied transfer across currencies keeps what the other '
      'side receives', (tester) async {
    final server = bookServer([]);
    seedAccount(
      server,
      account('acc-usd', name: 'Chase', initialBalance: const Money(0, 'USD')),
    );
    seedTransaction(
      server,
      transfer(
        'tx-x',
        amount: vnd(2500000),
        toAmount: usd(9000),
        from: owned(bookBankId),
        to: owned('acc-usd'),
        toFxToMain: '27777.78',
        createdBy: 'uid-lan',
      ),
    );
    await pumpRecord(
      tester,
      server,
      location: '/transaction/new/transfer?copy=tx-x',
      overrides: [
        currencyRatesRepositoryProvider.overrideWithValue(
          FakeCurrencyRatesRepository({'USD': '25000'}),
        ),
      ],
    );
    expect(find.text(_vi.recordCopyTitle), findsOneWidget);
    expect(saveEnabled(tester), isTrue);
    await tapShown(tester, find.byKey(recordSave));
    expect(_copies(server).single['to_amount'], 9000);
  });

  testWidgets('switching the kind tab before saving gives origin normal', (
    tester,
  ) async {
    final server = bookServer([_source]);
    await pumpRecord(tester, server, location: _copyLocation('tx-src'));
    await tester.tap(
      find.descendant(
        of: find.byKey(recordKind),
        matching: find.text(_vi.categoryKindIncome),
      ),
    );
    await tester.pumpAndSettle();
    await tapShown(tester, find.byKey(recordCategory));
    await tester.tap(find.byKey(const ValueKey('category-picker-cat-salary')));
    await tester.pumpAndSettle();
    await tapShown(tester, find.byKey(recordSave));
    final created = storedTransactions(server)
        .singleWhere((doc) => doc['id'] != 'tx-src');
    expect(created['kind'], 'income');
    expect(created['origin'], 'normal');
  });

  testWidgets('expanded: the copy opens in the panel, filled as a copy', (
    tester,
  ) async {
    final server = bookServer([_source]);
    await pumpRecord(
      tester,
      server,
      location: '/book/transaction/tx-src',
      size: expandedSize,
    );
    await tester.tap(find.byKey(const ValueKey('transaction-detail-copy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transaction-copy-today')));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormPanel), findsOneWidget);
    expect(find.bySemanticsLabel(_vi.recordCopyTitle), findsWidgets);
    expect(saveLabel(tester), _vi.recordSaveAmount(_vnd(392000)));
    await tapShown(tester, find.byKey(recordSave));
    expect(find.byType(RecordFormPanel), findsNothing);
    expect(_copies(server), hasLength(1));
  });
}
