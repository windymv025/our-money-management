// S11 opened from a transaction template (Story 3.14): the form filled from
// the template, the focus and the keypad, and the measured path "tap the
// template → type the amount → Lưu" in at most 3 actions (FR-21, UX-DR396).

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/template_dto.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _chip(String id) => find.byKey(ValueKey('template-chip-$id'));

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

/// The web on a phone, as CI runs the automation tests.
const Size _webPhoneSize = Size(390, 844);

/// The record ledger, a deleted account "Cũ", and the templates "Đi chợ"
/// (no amount, "Đi chợ" on Ví, a note and a tag), "Cà phê" (45.000 ₫ on
/// Ví), the transfer "Rút tiền" (Techcombank → Ví, 2.000.000 ₫), and
/// "Hỏng" (the hidden category "Quà", the deleted account).
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  seedAccount(server, account('acc-old', name: 'Cũ', deletedAt: seededAt));
  for (final t in [
    template(
      'market',
      name: 'Đi chợ',
      accountId: walletId,
      categoryId: marketId,
      note: 'Chợ sáng',
      tags: ['chợ'],
    ),
    template(
      'coffee',
      name: 'Cà phê',
      amount: vnd(45000),
      accountId: walletId,
      categoryId: travelId,
      sortOrder: 1,
    ),
    template(
      'withdraw',
      name: 'Rút tiền',
      kind: TransactionKind.transfer,
      amount: vnd(2000000),
      accountId: bankId,
      toAccountId: walletId,
      sortOrder: 2,
    ),
    template(
      'broken',
      name: 'Hỏng',
      amount: vnd(1000),
      accountId: 'acc-old',
      categoryId: giftId,
      sortOrder: 3,
    ),
  ]) {
    seedTemplate(server, t);
  }
  return server;
}

/// Opens a new transaction with "+", then taps the template [id] on top of
/// the form.
Future<void> _tapChip(WidgetTester tester, String id) async {
  if (_chip(id).evaluate().isEmpty) {
    await openNewRecord(tester, TransactionKind.expense);
  }
  await tester.ensureVisible(_chip(id));
  await tester.pumpAndSettle();
  await tester.tap(_chip(id));
  await tester.pumpAndSettle();
}

/// Whether the amount field holds the primary focus.
bool _amountFocused() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var found = context.widget.key == recordAmount;
  context.visitAncestorElements((element) {
    if (element.widget.key == recordAmount) found = true;
    return !found;
  });
  return found;
}

String? _reasonText(WidgetTester tester) {
  final finder = find.byKey(recordSaveReason);
  return finder.evaluate().isEmpty ? null : tester.widget<Text>(finder).data;
}

/// Counts the user's actions on the way to a saved transaction: a tap is
/// one, typing an expression on the keypad is one (UX UJ-2).
final class _Steps {
  int count = 0;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    count++;
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String expression) async {
    count++;
    await typeOnKeypad(tester, expression);
  }
}

void main() {
  testWidgets("a template on the editor's own private fund (Story 6.2): its "
      'chip shows on Home, and recording from it writes the transaction into '
      "the editor's private zone", (tester) async {
    final server = MemoryLedgerServer();
    seedRecordLedger(server);
    seedPrivateAccount(
      server,
      account(
        'fund-own',
        name: 'Tài khoản riêng',
        type: AccountType.fund,
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    final zone = ledgerZonePath(testHouseholdId, testMembershipId);
    server.serverWrite(
      '$zone/$templatesCollection/own-coffee',
      TemplateDto.fromTemplate(
        template(
          'own-coffee',
          name: 'Cà phê riêng',
          amount: vnd(45000),
          accountId: 'fund-own',
          categoryId: travelId,
        ),
        stamp: WriteStamp(
          writeOp: WriteOp.create,
          writeId: 'seed-own-coffee',
          editedAt: seededAt,
          updatedBy: 'test-uid',
        ),
        createdBy: 'test-uid',
        createdAt: seededAt,
      ).toMap()..remove(LedgerFields.serverUpdatedAt),
    );
    await pumpRecord(tester, server, role: HouseholdRole.editor);

    await _tapChip(tester, 'own-coffee');
    expect(
      find.descendant(
        of: find.byKey(recordAccount),
        matching: find.text('Tài khoản riêng'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    expect(storedTransactions(server), isEmpty);
    final private = [
      for (final path in server.paths)
        if (path.startsWith('$zone/$transactionsCollection/'))
          server.document(path)!,
    ];
    expect(private, hasLength(1));
    expect(private.single['account_id'], 'fund-own');
    expect(private.single['amount'], 45000);
  });

  testWidgets('offline: recorded from a template on the device at once, the '
      'offline snackbar, the row on Home at once', (tester) async {
    final server = _seeded();
    await pumpRecord(
      tester,
      server,
      connectivity: FakeConnectivityService.offline(),
    );
    server.reachable = false;

    await _tapChip(tester, 'market');
    await typeOnKeypad(tester, '350000+42000');
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    final snack = tester.widget<Text>(
      find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)),
    );
    expect(snack.data, _vi.recordSavedOffline);
    // Not on the server yet, but on Home at once, waiting to sync.
    expect(storedTransactions(server), isEmpty);
    // The pill itself comes from the outbox (transaction_row_test).
    expect(
      find.descendant(
        of: find.byType(TransactionRow),
        matching: find.text('Chợ sáng'),
      ),
      findsOneWidget,
    );
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(storedTransactions(server).single['category_id'], marketId);
  });

  testWidgets('a template without an amount: "Mẫu: Đi chợ", every value '
      'filled, the amount focused with the keypad open', (tester) async {
    await pumpRecord(tester, _seeded());
    await _tapChip(tester, 'market');

    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(find.text(_vi.recordFromTemplateTitle('Đi chợ')), findsOneWidget);
    expect(
      tester
          .widget<SegmentedControl<TransactionKind>>(find.byKey(recordKind))
          .selected,
      TransactionKind.expense,
    );
    expect(find.text('Ăn uống › Đi chợ'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(recordAccount), matching: find.text('Ví')),
      findsOneWidget,
    );
    expect(find.text('Chợ sáng'), findsOneWidget);
    expect(find.text('Tag · 1'), findsOneWidget);
    expect(find.textContaining('Hôm nay'), findsOneWidget);
    expect(_amountFocused(), isTrue);
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
    expect(_reasonText(tester), _vi.amountErrorEmpty);
  });

  testWidgets('a template with an amount: "Lưu · 45.000 ₫" is on at once; '
      'nothing has the focus, the keypad is closed', (tester) async {
    await pumpRecord(tester, _seeded());
    await _tapChip(tester, 'coffee');

    expect(saveEnabled(tester), isTrue);
    expect(saveLabel(tester), _vi.recordSaveAmount(_vnd(45000)));
    expect(_amountFocused(), isFalse);
    expect(find.byType(AmountKeypad), findsNothing);
  });

  testWidgets('a transfer template opens on Chuyển khoản with the source and '
      'the destination, no category', (tester) async {
    await pumpRecord(tester, _seeded());
    await _tapChip(tester, 'withdraw');

    expect(
      tester
          .widget<SegmentedControl<TransactionKind>>(find.byKey(recordKind))
          .selected,
      TransactionKind.transfer,
    );
    expect(
      find.descendant(
        of: find.byKey(recordFrom),
        matching: find.text('Techcombank'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(recordTo), matching: find.text('Ví')),
      findsOneWidget,
    );
    expect(find.byKey(recordCategory), findsNothing);
    expect(saveEnabled(tester), isTrue);
  });

  testWidgets('a hidden category and a deleted account stay empty, with the '
      'reason; the amount goes with the account', (tester) async {
    await pumpRecord(tester, _seeded());
    await _tapChip(tester, 'broken');

    expect(find.text('Quà'), findsNothing);
    expect(_reasonText(tester), _vi.amountErrorEmpty);
    await typeOnKeypad(tester, '1k');
    expect(_reasonText(tester), _vi.recordPickCategory);
    await chooseCategory(tester, travelId);
    expect(_reasonText(tester), _vi.recordPickAccount);
  });

  testWidgets('✕ with nothing changed closes at once', (tester) async {
    await pumpRecord(tester, _seeded());
    await _tapChip(tester, 'coffee');
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text(_vi.recordDiscardTitle), findsNothing);
    expect(find.byType(RecordFormScreen), findsNothing);
  });

  testWidgets('✕ after a template keeps no draft: the next form is empty', (
    tester,
  ) async {
    final drafts = MemoryRecordDraftRepository();
    await pumpRecord(tester, _seeded(), drafts: drafts);
    await _tapChip(tester, 'coffee');
    expect(find.text(_vi.recordFromTemplateTitle('Cà phê')), findsOneWidget);
    expect(drafts.stored, isEmpty);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormScreen), findsNothing);
    expect(drafts.stored, isEmpty);
  });

  testWidgets(
    'a template over a restored draft keeps the note typed before, and '
    'a save clears the draft',
    (tester) async {
      final drafts = MemoryRecordDraftRepository();
      final server = _seeded();
      await pumpRecord(tester, server, drafts: drafts);
      // Kept after the start, so the form is not opened again by itself.
      await drafts.save(
        testUser.uid,
        testHouseholdId,
        RecordDraft(
          kind: TransactionKind.income,
          expression: '777',
          occurredOn: CalendarDay(2026, 11, 20),
          minuteOfDay: 600,
          note: 'nháp cũ',
        ),
      );
      await _tapChip(tester, 'coffee');

      expect(find.byKey(recordRestored), findsNothing);
      expect(find.text('nháp cũ'), findsOneWidget);
      await tester.enterText(find.byKey(recordNote), 'mới');
      await tester.pumpAndSettle();
      expect(drafts.stored.values.single.note, 'mới');

      await tapShown(tester, find.byKey(recordSave));
      expect(drafts.stored, isEmpty);
      final saved = storedTransactions(server).single;
      expect(saved['amount'], 45000);
      expect(saved['note'], 'mới');
      expect(saved['origin'], 'normal');
    },
  );

  testWidgets('a template that is gone opens the usual new form of its kind', (
    tester,
  ) async {
    await pumpRecord(
      tester,
      _seeded(),
      location: '/transaction/new/income?template=nope',
    );
    expect(find.text(_vi.recordFormTitle), findsOneWidget);
    expect(
      tester
          .widget<SegmentedControl<TransactionKind>>(find.byKey(recordKind))
          .selected,
      TransactionKind.income,
    );
    expect(find.byKey(recordRestored), findsNothing);
  });

  testWidgets('expanded: a chip opens the record-form-panel filled in', (
    tester,
  ) async {
    await pumpRecord(tester, _seeded(), size: expandedSize);
    await _tapChip(tester, 'coffee');

    expect(find.byType(RecordFormPanel), findsOneWidget);
    expect(find.text(_vi.recordFromTemplateTitle('Cà phê')), findsOneWidget);
    expect(find.byType(AmountKeypad), findsNothing);
    expect(saveEnabled(tester), isTrue);
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormPanel), findsNothing);
  });

  group(
    'the path "[+] → tap the template → type the amount → Lưu" (FR-21)',
    () {
      for (final (name, size, platform) in [
        ('Android, 360 × 800', compactSize, TargetPlatform.android),
        ('a web phone, 390 × 844', _webPhoneSize, null),
      ]) {
        testWidgets('$name: at most 4 actions, the expense saved right', (
          tester,
        ) async {
          if (platform != null) debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          final server = _seeded();
          await pumpRecord(tester, server, size: size);
          final steps = _Steps();
          await steps.tap(tester, find.byKey(fabRecordKey));
          // The chip is on screen and takes a tap, no scroll needed (a scroll
          // would be one more action).
          expect(_chip('market').hitTestable(), findsOneWidget);
          await steps.tap(tester, _chip('market'));
          expect(_amountFocused(), isTrue);
          expect(find.byType(AmountKeypad), findsOneWidget);
          await steps.type(tester, '350000+42000');
          expect(saveEnabled(tester), isTrue);
          await steps.tap(tester, find.byKey(recordSave));

          expect(steps.count, lessThanOrEqualTo(4));
          expect(find.byType(RecordFormScreen), findsNothing);
          final saved = storedTransactions(server).single;
          expect(saved['kind'], 'expense');
          expect(saved['amount'], 392000);
          expect(saved['currency'], 'VND');
          expect(saved['category_id'], marketId);
          expect(saved['account_id'], walletId);
          expect(saved['note'], 'Chợ sáng');
          expect(saved['tags'], ['chợ']);
          expect(saved['origin'], 'normal');
          expect(saved['occurred_on'], CalendarDay.localDateOf(testNow).iso);
          debugDefaultTargetPlatformOverride = null;
        });
      }
    },
  );
}
