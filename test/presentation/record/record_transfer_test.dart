import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/home/quick_record.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/record/record_pickers.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

/// [minor] VND as the app shows it in Vietnamese.
String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

/// The value (or placeholder) of the picker field [key].
String _fieldValue(WidgetTester tester, Key key) {
  final field = tester.widget<RecordPickerField>(find.byKey(key));
  return field.value ?? field.placeholder;
}

/// The key of the widget holding the primary focus, among [keys].
Key? _focused(List<Key> keys) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  if (keys.contains(context.widget.key)) return context.widget.key;
  Key? found;
  context.visitAncestorElements((element) {
    if (keys.contains(element.widget.key)) {
      found = element.widget.key;
      return false;
    }
    return true;
  });
  return found;
}

/// The text of the snackbar shown now.
Text _snackText(WidgetTester tester) => tester.widget<Text>(
  find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)),
);

/// The segment [label] of the type selector.
Finder _segment(String label) =>
    find.descendant(of: find.byKey(recordKind), matching: find.text(label));

/// The row of account [id] in the open account picker.
Finder _accountRow(String id) => find.byKey(ValueKey('account-picker-$id'));

/// The text of the "Lưu" reason line.
String _reason(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(recordSaveReason)).data!;

/// Opens "Phí" when it is closed.
Future<void> _openFee(WidgetTester tester) async {
  if (find.byKey(recordFeeAmount).evaluate().isEmpty) {
    await tapShown(tester, find.byKey(recordFee));
  }
}

/// Types [text] in "Số tiền phí", opening "Phí" first.
Future<void> _typeFee(WidgetTester tester, String text) async {
  await _openFee(tester);
  await tester.ensureVisible(find.byKey(recordFeeAmount));
  await tester.enterText(find.byKey(recordFeeAmount), text);
  await tester.pumpAndSettle();
}

/// Lets the queued draft writes run.
Future<void> _settleDrafts(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

/// Stops the app: its whole tree, providers included, goes away.
Future<void> _stopApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

/// The draft of [testUser] in the test household.
RecordDraft? _draftOf(MemoryRecordDraftRepository drafts) =>
    drafts.stored['${testUser.uid}/$testHouseholdId'];

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  late MemoryLedgerServer server;

  setUp(() {
    server = MemoryLedgerServer();
    seedTransferLedger(server);
  });

  testWidgets('Home "Chuyển khoản" opens S11 on the transfer tab: amount → '
      'Nguồn → ⇄ → Đích → Ghi chú → Tag → Ngày giờ → Phí, no category; '
      'Nguồn is the last account used, Đích empty, no fee', (tester) async {
    seedLastUsed(server, bankId);
    final router = await pumpRecord(tester, server);
    expect(find.byKey(quickTransfer), findsOneWidget);
    await tapQuickRecord(tester, quickTransfer);

    expect(currentPath(router), '/transaction/new/transfer');
    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.transfer);
    expect(kind.values, [
      TransactionKind.expense,
      TransactionKind.income,
      TransactionKind.transfer,
    ]);
    expect(
      tester.widget<AmountInput>(find.byKey(recordAmount)).tone,
      AmountTone.transfer,
    );
    expect(find.byKey(recordCategory), findsNothing);
    expect(find.byKey(recordAccount), findsNothing);
    double top(Key key) => tester.getTopLeft(find.byKey(key)).dy;
    final order = [
      recordKind,
      recordAmount,
      recordFrom,
      recordSwap,
      recordTo,
      recordNote,
      recordTags,
      recordDate,
      recordFee,
    ];
    for (var i = 1; i < order.length; i++) {
      expect(top(order[i]), greaterThan(top(order[i - 1])), reason: '$i');
    }
    // ⇄ sits centred between the two rows.
    expect(
      tester.getCenter(find.byKey(recordSwap)).dx,
      moreOrLessEquals(tester.getCenter(find.byKey(recordFrom)).dx),
    );
    expect(find.text(vi.recordFromLabel), findsOneWidget);
    expect(find.text(vi.recordToLabel), findsOneWidget);
    expect(_fieldValue(tester, recordFrom), 'Techcombank');
    expect(_fieldValue(tester, recordTo), vi.recordPickTo);
    expect(
      tester.widget<Text>(find.byKey(recordFeeSummary)).data,
      vi.recordFeeNone,
    );
    expect(find.byKey(recordFeeAmount), findsNothing);
    expect(find.byType(AmountKeypad), findsOneWidget);
  });

  testWidgets('Tab goes amount → Nguồn → ⇄ → Đích → Ghi chú → Tag → Ảnh → '
      'Ngày giờ → Phí → Số tiền phí → Danh mục phí → Lưu', (tester) async {
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await typeOnKeypad(tester, '2000k');
    await chooseTo(tester, momoId);
    await _openFee(tester);
    await tapShown(tester, find.byKey(recordAmount));

    const keys = [
      recordKind,
      recordAmount,
      recordFrom,
      recordSwap,
      recordTo,
      recordNote,
      recordTags,
      recordPhotos,
      recordDatePrev,
      recordDate,
      recordDateNext,
      recordFee,
      recordFeeAmount,
      recordFeeCategory,
      recordSave,
    ];
    final seen = <Key?>[_focused(keys)];
    for (var i = 0; i < 13; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      seen.add(_focused(keys));
    }
    expect(seen, keys.sublist(1));
  });

  testWidgets('saves a transfer with a fee (UJ-3): the transfer and the fee '
      'expense in one batch, the snackbar says and reads it, the focus is '
      'back on the button', (tester) async {
    final semantics = tester.ensureSemantics();
    seedLastUsed(server, bankId);
    final router = await pumpRecord(tester, server);
    await tapQuickRecord(tester, quickTransfer);
    await typeOnKeypad(tester, '2000k');
    await chooseTo(tester, momoId);
    await _typeFee(tester, '3300');

    expect(
      tester.widget<Text>(find.byKey(recordFeeSummary)).data,
      vi.recordFeeSummary(_vnd(3300), 'Phí'),
    );
    expect(_fieldValue(tester, recordFeeCategory), 'Phí');
    expect(
      tester.widget<Text>(find.byKey(recordFeeCaption)).data,
      vi.recordFeeCaption('Techcombank'),
    );
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(2000000)));
    expect(
      tester.getSemantics(find.byKey(recordSave)),
      isSemantics(
        label: vi.recordSaveSpoken('Chuyển khoản 2.000.000 đồng'),
        isButton: true,
        isEnabled: true,
      ),
    );
    await tapShown(tester, find.byKey(recordSave));

    expect(currentPath(router), '/home');
    final docs = storedTransactions(server)
        .where((doc) => doc['id'] != 'tx-before')
        .toList();
    expect(docs, hasLength(2));
    final transferDoc = docs.singleWhere((doc) => doc['kind'] == 'transfer');
    final feeDoc = docs.singleWhere((doc) => doc['kind'] == 'expense');
    expect(transferDoc['amount'], 2000000);
    expect(transferDoc['account_id'], bankId);
    expect(transferDoc['to_account_id'], momoId);
    expect(transferDoc['category_id'], isNull);
    expect(transferDoc['created_by'], testUser.uid);
    expect(feeDoc['id'], transferFeeId(transferDoc['id']! as String));
    expect(feeDoc['fee_of'], transferDoc['id']);
    expect(feeDoc['origin'], 'fee');
    expect(feeDoc['amount'], 3300);
    expect(feeDoc['account_id'], bankId);
    expect(feeDoc['category_id'], feeCategoryId);
    expect(feeDoc['write_id'], transferDoc['write_id']);

    final text = _snackText(tester);
    expect(text.data, vi.recordSaved(vi.recordKindTransfer, _vnd(2000000)));
    expect(
      text.semanticsLabel,
      vi.recordSavedSpoken('Chuyển khoản 2.000.000 đồng'),
    );
    final button = tester.widget<QuickEntryTile>(find.byKey(quickTransfer));
    expect(button.focusNode!.hasFocus, isTrue);
    // Home: Techcombank 1.000.000 − 10.000 − 2.000.000 − 3.300; MoMo
    // 2.000.000.
    expect(find.text(_vnd(-1013300)), findsWidgets);
    expect(find.text(_vnd(2000000)), findsWidgets);
    semantics.dispose();
  });

  testWidgets('no fee: an empty or 0 fee writes only the transfer', (
    tester,
  ) async {
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await typeOnKeypad(tester, '50k');
    await chooseTo(tester, walletId);
    await _typeFee(tester, '0');
    expect(saveEnabled(tester), isTrue);
    expect(
      tester.widget<Text>(find.byKey(recordFeeSummary)).data,
      vi.recordFeeNone,
    );
    await tapShown(tester, find.byKey(recordSave));
    final docs = storedTransactions(server)
        .where((doc) => doc['id'] != 'tx-before')
        .toList();
    expect(docs.single['kind'], 'transfer');
    expect(docs.single['to_account_id'], walletId);
  });

  testWidgets('⇄ swaps Nguồn and Đích in one tap, even with one empty; the '
      'fee caption follows the new source', (tester) async {
    final semantics = tester.ensureSemantics();
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    expect(find.byTooltip(vi.recordSwap), findsOneWidget);
    expect(
      tester.getSize(find.byKey(recordSwap)).height,
      greaterThanOrEqualTo(48),
    );
    await chooseTo(tester, momoId);
    await _openFee(tester);
    await tapShown(tester, find.byKey(recordSwap));
    expect(_fieldValue(tester, recordFrom), 'MoMo');
    expect(_fieldValue(tester, recordTo), 'Techcombank');
    expect(
      tester.widget<Text>(find.byKey(recordFeeCaption)).data,
      vi.recordFeeCaption('MoMo'),
    );

    // Đích emptied by choosing it as Nguồn, then ⇄: Nguồn empty.
    await chooseFrom(tester, bankId);
    expect(_fieldValue(tester, recordTo), vi.recordPickTo);
    await tapShown(tester, find.byKey(recordSwap));
    expect(_fieldValue(tester, recordFrom), vi.recordPickFrom);
    expect(_fieldValue(tester, recordTo), 'Techcombank');
    expect(
      tester.widget<Text>(find.byKey(recordFeeCaption)).data,
      vi.recordFeeCaptionNoSource,
    );
    semantics.dispose();
  });

  testWidgets('a new transfer offers the private funds of the user on both '
      'sides, and ⇄ stays on with one chosen (Story 6.2)', (tester) async {
    seedPrivateAccount(
      server,
      account(
        'acc-private',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await tapShown(tester, find.byKey(recordFrom));
    expect(_accountRow('acc-private'), findsOneWidget);
    await tester.tap(find.text(vi.commonClose));
    await tester.pumpAndSettle();

    await chooseTo(tester, 'acc-private');
    expect(_fieldValue(tester, recordTo), 'Tiết kiệm');
    expect(find.byTooltip(vi.recordSwap), findsOneWidget);
    expect(find.byTooltip(vi.recordSwapKeepsZone), findsNothing);
    await tapShown(tester, find.byKey(recordSwap));
    expect(_fieldValue(tester, recordFrom), 'Tiết kiệm');
    expect(_fieldValue(tester, recordTo), 'Techcombank');
  });

  group("another member's private funds (Story 6.3)", () {
    final memberRow = find.byKey(
      const ValueKey('account-picker-member-$lanMembershipId'),
    );

    testWidgets('the Đích picker of a new transfer has the last group "Quỹ '
        'riêng của Thành viên khác": one row per member who takes them, '
        'with a lock and no balance; Nguồn and Chi have none', (tester) async {
      final semantics = tester.ensureSemantics();
      seedLastUsed(server, bankId);
      await pumpRecord(tester, server, location: '/transaction/new/transfer');
      await tapShown(tester, find.byKey(recordTo));
      expect(find.text(vi.recordMemberFundsSection), findsOneWidget);
      expect(memberRow, findsOneWidget);
      // Only Lan: the user, a member who left and a viewer who does not
      // take them are not there.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'account-picker-member-',
              ) &&
              widget is PickerRow,
        ),
        findsOneWidget,
      );
      final row = tester.widget<PickerRow>(memberRow);
      expect(row.title, vi.bookPrivateFundOf('Lan'));
      expect(row.subtitle, vi.recordMemberFundSubtitle);
      expect(row.trailing, isNull);
      expect(row.semanticsLabel, vi.recordMemberFundSpoken('Lan'));
      expect(
        find.descendant(
          of: memberRow,
          matching: find.byIcon(Symbols.lock_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: memberRow, matching: find.byType(MoneyText)),
        findsNothing,
      );
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();

      await tapShown(tester, find.byKey(recordFrom));
      expect(find.text(vi.recordMemberFundsSection), findsNothing);
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      await tapShown(tester, _segment(vi.categoryKindExpense));
      await tapShown(tester, find.byKey(recordAccount));
      expect(find.text(vi.recordMemberFundsSection), findsNothing);
      semantics.dispose();
    });

    testWidgets('saves to Lan, offline too: the shared book has the pf: '
        'alias; ⇄ is off and says why', (tester) async {
      seedLastUsed(server, bankId);
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/transfer',
        connectivity: FakeConnectivityService.offline(),
      );
      server.reachable = false;
      await typeOnKeypad(tester, '200k');
      await tapShown(tester, find.byKey(recordTo));
      await tapShown(tester, memberRow);

      expect(_fieldValue(tester, recordTo), vi.bookPrivateFundOf('Lan'));
      expect(
        tester.widget<RecordPickerField>(find.byKey(recordTo)).locked,
        isTrue,
      );
      expect(find.byTooltip(vi.recordSwapMemberFund), findsOneWidget);
      final swap = tester.widget<IconButton>(
        find.descendant(
          of: find.byKey(recordSwap),
          matching: find.byType(IconButton),
        ),
      );
      expect(swap.onPressed, isNull);
      expect(saveEnabled(tester), isTrue);
      await tapShown(tester, find.byKey(recordSave));
      expect(_snackText(tester).data, vi.recordSavedOffline);

      server.reachable = true;
      await tester.pumpAndSettle();
      final doc = storedTransactions(server)
          .singleWhere((doc) => doc['kind'] == 'transfer');
      expect(doc['account_id'], bankId);
      expect(doc['to_account_id'], 'pf:$lanMembershipId');
      expect(doc['amount'], 200000);
      expect(
        server.paths.where((path) => path.contains('transfer_sides')),
        isEmpty,
      );
    });

    testWidgets('a member fund in another currency than Nguồn: "Lưu" is off '
        'with its reason', (tester) async {
      seedLastUsed(server, bankId);
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/transfer',
        members: FakeMembersRepository(
          members: [
            testOwnerMember,
            const HouseholdMember(
              uid: 'uid-lan',
              displayName: 'Lan',
              role: HouseholdRole.editor,
              status: MemberStatus.active,
              membershipId: lanMembershipId,
              acceptsPrivateTransfers: true,
              privateReceivingCurrency: 'USD',
            ),
          ],
        ),
      );
      await typeOnKeypad(tester, '200k');
      await tapShown(tester, find.byKey(recordTo));
      await tapShown(tester, memberRow);
      expect(saveEnabled(tester), isFalse);
      expect(_reason(tester), vi.recordTransferSameCurrency);
    });

    testWidgets('the member stops taking transfers after being chosen: '
        '"Lưu" is off, asking for a Đích', (tester) async {
      final members = FakeMembersRepository();
      seedLastUsed(server, bankId);
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/transfer',
        members: members,
      );
      await typeOnKeypad(tester, '200k');
      await tapShown(tester, find.byKey(recordTo));
      await tapShown(tester, memberRow);
      expect(saveEnabled(tester), isTrue);

      members.emitMembers([
        testOwnerMember,
        const HouseholdMember(
          uid: 'uid-lan',
          displayName: 'Lan',
          role: HouseholdRole.editor,
          status: MemberStatus.active,
          membershipId: lanMembershipId,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(saveEnabled(tester), isFalse);
      expect(_reason(tester), vi.recordPickTo);
    });
  });

  testWidgets('the Đích picker shows Nguồn off, read "Đang là Nguồn"; a tap '
      'chooses nothing', (tester) async {
    final semantics = tester.ensureSemantics();
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await tapShown(tester, find.byKey(recordTo));

    expect(find.text(vi.recordPickTo), findsWidgets);
    final row = _accountRow(bankId);
    expect(row, findsOneWidget);
    expect(tester.widget<PickerRow>(row).enabled, isFalse);
    expect(
      find.descendant(of: row, matching: find.text(vi.recordToIsFrom)),
      findsOneWidget,
    );
    final data = tester.getSemantics(row).getSemanticsData();
    expect(data.label, contains('Techcombank'));
    expect(data.label, contains(vi.recordToIsFrom));
    expect(
      tester.getSemantics(row),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    expect(tester.widget<PickerRow>(_accountRow(walletId)).enabled, isTrue);
    expect(
      find.byKey(const ValueKey('account-picker-needs-another')),
      findsNothing,
    );

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(AccountPickerSheet), findsOneWidget);
    await tester.tap(_accountRow(walletId));
    await tester.pumpAndSettle();
    expect(_fieldValue(tester, recordTo), 'Ví');
    semantics.dispose();
  });

  group('a household with one account', () {
    late MemoryLedgerServer single;

    setUp(() {
      single = MemoryLedgerServer();
      seedAccount(
        single,
        account(walletId, name: 'Ví', type: AccountType.cash),
      );
      seedCategory(single, category(travelId, name: 'Đi lại'));
      seedCategory(single, category(feeCategoryId, name: 'Phí'));
      seedLastUsed(single, walletId);
    });

    // Nobody else takes private transfers, so no other destination.
    final alone = FakeMembersRepository(members: const [testOwnerMember]);

    testWidgets('the owner reads that a transfer needs another account, '
        'creates one on S25 and comes back with it as Đích', (tester) async {
      await pumpRecord(
        tester,
        single,
        location: '/transaction/new/transfer',
        members: alone,
      );
      await tapShown(tester, find.byKey(recordTo));
      expect(tester.widget<PickerRow>(_accountRow(walletId)).enabled, isFalse);
      expect(find.text(vi.recordToNeedsAnother), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('account-picker-create')));
      await tester.pumpAndSettle();

      expect(find.byType(AccountFormScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('account-form-name')),
        'MoMo',
      );
      await tester.tap(find.byKey(const ValueKey('account-form-save')));
      await tester.pumpAndSettle();

      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(_fieldValue(tester, recordFrom), 'Ví');
      expect(_fieldValue(tester, recordTo), 'MoMo');
    });

    testWidgets('an editor reads the sentence, with no button', (tester) async {
      await pumpRecord(
        tester,
        single,
        role: HouseholdRole.editor,
        location: '/transaction/new/transfer',
        members: alone,
      );
      await tapShown(tester, find.byKey(recordTo));
      expect(find.text(vi.recordToNeedsAnother), findsOneWidget);
      expect(find.byKey(const ValueKey('account-picker-create')), findsNothing);
    });
  });

  testWidgets('choosing as Nguồn the account that is Đích empties Đích', (
    tester,
  ) async {
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await chooseTo(tester, momoId);
    await chooseFrom(tester, momoId);
    expect(_fieldValue(tester, recordFrom), 'MoMo');
    expect(_fieldValue(tester, recordTo), vi.recordPickTo);
  });

  group('the fee category', () {
    testWidgets('"Phí" is chosen to start with; another one can be picked', (
      tester,
    ) async {
      seedLastUsed(server, bankId);
      await pumpRecord(tester, server, location: '/transaction/new/transfer');
      await _openFee(tester);
      expect(_fieldValue(tester, recordFeeCategory), 'Phí');
      await tapShown(tester, find.byKey(recordFeeCategory));
      // Only expense categories.
      expect(find.text('Lương'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('category-picker-$travelId')));
      await tester.pumpAndSettle();
      expect(_fieldValue(tester, recordFeeCategory), 'Đi lại');
    });

    testWidgets('no "Phí" (renamed or hidden): empty, and a fee waits for '
        'one', (tester) async {
      final renamed = MemoryLedgerServer();
      seedTransferLedger(renamed, withFeeCategory: false);
      seedCategory(renamed, category(feeCategoryId, name: 'Phí ngân hàng'));
      seedLastUsed(renamed, bankId);
      await pumpRecord(tester, renamed, location: '/transaction/new/transfer');
      await typeOnKeypad(tester, '2000k');
      await chooseTo(tester, momoId);
      await _typeFee(tester, '3300');
      expect(_fieldValue(tester, recordFeeCategory), vi.recordPickFeeCategory);
      expect(
        tester.widget<Text>(find.byKey(recordFeeSummary)).data,
        vi.recordFeeSummaryAmount(_vnd(3300)),
      );
      expect(saveEnabled(tester), isFalse);
      expect(_reason(tester), vi.recordPickFeeCategory);
      await tapShown(tester, find.byKey(recordFeeCategory));
      await tester.tap(
        find.byKey(const ValueKey('category-picker-$feeCategoryId')),
      );
      await tester.pumpAndSettle();
      expect(saveEnabled(tester), isTrue);
    });
  });

  testWidgets('the fee field: its header reads its state and opens without '
      'moving the focus; its amount closes the numeric keypad', (tester) async {
    final semantics = tester.ensureSemantics();
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(
      tester.getSize(find.byKey(recordFee)).height,
      greaterThanOrEqualTo(48),
    );
    final header = find.byKey(recordFee);
    expect(
      tester.getSemantics(header),
      isSemantics(
        label: vi.recordFieldSemantics(vi.recordFeeLabel, vi.recordFeeNone),
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    final focusedBefore = FocusManager.instance.primaryFocus;
    await tester.ensureVisible(header);
    await tester.pumpAndSettle();
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, focusedBefore);
    expect(
      tester.getSemantics(header),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    expect(find.byKey(recordFeeAmount), findsOneWidget);
    expect(find.byType(AmountKeypad), findsOneWidget);

    await tapShown(tester, find.byKey(recordFeeAmount));
    expect(find.byType(AmountKeypad), findsNothing);
    final field = tester.widget<TextField>(find.byKey(recordFeeAmount));
    expect(field.keyboardType, TextInputType.number);
    await tapShown(tester, header);
    expect(find.byKey(recordFeeAmount), findsNothing);
    semantics.dispose();
  });

  testWidgets('"Lưu" is off with its reason, the first that applies', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpRecord(tester, server, location: '/transaction/new/transfer');

    void expectReason(String reason) {
      expect(saveEnabled(tester), isFalse, reason: reason);
      expect(_reason(tester), reason);
      expect(
        tester.getSemantics(find.byKey(recordSave)).getSemanticsData().hint,
        reason,
      );
    }

    expectReason(vi.amountErrorEmpty);
    await typeOnKeypad(tester, '−50k');
    expectReason(vi.recordTransferAmountPositive);
    await tester.tap(find.byKey(const ValueKey('keypad-key-backspace')));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const ValueKey('keypad-key-backspace')));
      await tester.pump();
    }
    await typeOnKeypad(tester, '50k');
    // No transaction of this user yet: no source chosen for them.
    expectReason(vi.recordPickFrom);
    await chooseFrom(tester, bankId);
    expectReason(vi.recordPickTo);
    await chooseTo(tester, walletId);
    expect(saveEnabled(tester), isTrue);
    await _typeFee(tester, '1-2');
    expectReason(vi.accountFormAmountInvalid);
    await _typeFee(tester, '−1000');
    expectReason(vi.recordFeeNegative);
    await _typeFee(tester, '1000');
    expect(saveEnabled(tester), isTrue);
    expect(find.byKey(recordSaveReason), findsNothing);
    semantics.dispose();
  });

  testWidgets('a Đích in another currency than Nguồn: "Lưu" is off with its '
      'reason', (tester) async {
    seedAccount(
      server,
      account('acc-usd', name: 'Chase', initialBalance: const Money(0, 'USD')),
    );
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await typeOnKeypad(tester, '50k');
    await chooseTo(tester, 'acc-usd');
    // Across currencies needs a rate (Story 7.9): none is set here.
    expect(saveEnabled(tester), isFalse);
    expect(_reason(tester), vi.recordRateInvalid);
    await chooseTo(tester, momoId);
    expect(saveEnabled(tester), isTrue);
  });

  testWidgets('the closed "Phí" says what was typed when it is negative or '
      'not an amount', (tester) async {
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    Future<String> summaryAfter(String text) async {
      await _typeFee(tester, text);
      await tapShown(tester, find.byKey(recordFee));
      return tester.widget<Text>(find.byKey(recordFeeSummary)).data!;
    }

    expect(
      await summaryAfter('−1000'),
      vi.recordFeeSummary(_vnd(-1000), 'Phí'),
    );
    expect(await summaryAfter('1-2'), vi.recordFeeSummaryAmount('1-2'));
    expect(await summaryAfter(''), vi.recordFeeNone);
  });

  group(
    'Enter in the amount field of an unfinished transfer writes nothing',
    () {
      late int before;

      Future<void> pressEnter(WidgetTester tester) async {
        await tapShown(tester, find.byKey(recordAmount));
        expect(_focused([recordAmount]), recordAmount);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(RecordFormScreen), findsOneWidget);
        expect(storedTransactions(server), hasLength(before));
        expect(find.byType(SnackBar), findsNothing);
      }

      Future<void> start(WidgetTester tester, MemoryLedgerServer ledger) async {
        seedLastUsed(ledger, bankId);
        before = storedTransactions(ledger).length;
        await pumpRecord(tester, ledger, location: '/transaction/new/transfer');
        await typeOnKeypad(tester, '50k');
      }

      testWidgets('no Đích', (tester) async {
        await start(tester, server);
        await pressEnter(tester);
      });

      testWidgets('a Đích in another currency', (tester) async {
        seedAccount(
          server,
          account(
            'acc-usd',
            name: 'Chase',
            initialBalance: const Money(0, 'USD'),
          ),
        );
        await start(tester, server);
        await chooseTo(tester, 'acc-usd');
        await pressEnter(tester);
      });

      for (final fee in ['1-2', '−1000']) {
        testWidgets('a fee of "$fee"', (tester) async {
          await start(tester, server);
          await chooseTo(tester, momoId);
          await _typeFee(tester, fee);
          await pressEnter(tester);
        });
      }

      testWidgets('a fee without a fee category', (tester) async {
        server = MemoryLedgerServer();
        seedTransferLedger(server, withFeeCategory: false);
        await start(tester, server);
        await chooseTo(tester, momoId);
        await _typeFee(tester, '3300');
        await pressEnter(tester);
      });
    },
  );

  testWidgets('switching Chi → Chuyển khoản → Chi: the account is Nguồn, the '
      'category goes; the amount, account, date and note stay', (tester) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await typeOnKeypad(tester, '350k+42k');
    await chooseCategory(tester, travelId);
    await tester.tap(find.byKey(recordDatePrev));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(recordNote), 'Chợ sáng');
    await tester.pumpAndSettle();

    await tester.tap(_segment(vi.recordKindTransfer));
    await tester.pumpAndSettle();
    expect(find.byKey(recordCategory), findsNothing);
    expect(_fieldValue(tester, recordFrom), 'Ví');
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(392000)));
    await chooseTo(tester, bankId);

    await tester.tap(_segment(vi.categoryKindExpense));
    await tester.pumpAndSettle();
    expect(_fieldValue(tester, recordCategory), vi.recordPickCategory);
    expect(_fieldValue(tester, recordAccount), 'Ví');
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(392000)));
    expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);
    expect(find.text('Chợ sáng'), findsOneWidget);
    expect(_reason(tester), vi.recordPickCategory);

    // Back on the transfer tab, Đích is still there.
    await tester.tap(_segment(vi.recordKindTransfer));
    await tester.pumpAndSettle();
    expect(_fieldValue(tester, recordTo), 'Techcombank');
  });

  testWidgets('offline: saved on the device, the offline snackbar reads the '
      'transfer', (tester) async {
    seedLastUsed(server, bankId);
    await pumpRecord(
      tester,
      server,
      connectivity: FakeConnectivityService.offline(),
    );
    server.reachable = false;
    await tapQuickRecord(tester, quickTransfer);
    await typeOnKeypad(tester, '2000k');
    await chooseTo(tester, momoId);
    await _typeFee(tester, '3300');
    expect(saveEnabled(tester), isTrue);
    await tapShown(tester, find.byKey(recordSave));

    final text = _snackText(tester);
    expect(text.data, vi.recordSavedOffline);
    expect(
      text.semanticsLabel,
      vi.recordSavedOfflineSpoken('Chuyển khoản 2.000.000 đồng'),
    );
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(storedTransactions(server), hasLength(3));
  });

  group('draft', () {
    late MemoryRecordDraftRepository drafts;

    setUp(() => drafts = MemoryRecordDraftRepository());

    testWidgets('keeps Đích, the fee and its category; the next run opens '
        'the transfer tab with them', (tester) async {
      seedLastUsed(server, bankId);
      await pumpRecord(tester, server, drafts: drafts);
      await tapQuickRecord(tester, quickTransfer);
      await typeOnKeypad(tester, '2000k');
      await chooseTo(tester, momoId);
      await _typeFee(tester, '3.300');
      await _settleDrafts(tester);
      final kept = _draftOf(drafts)!;
      expect(kept.kind, TransactionKind.transfer);
      expect(kept.accountId, bankId);
      expect(kept.toAccountId, momoId);
      expect(kept.feeText, '3.300');
      expect(kept.feeCategoryId, feeCategoryId);

      await _stopApp(tester);
      final router = await pumpRecord(tester, server, drafts: drafts);
      expect(currentPath(router), '/transaction/new/transfer');
      expect(find.byKey(recordRestored), findsOneWidget);
      final kind = tester.widget<SegmentedControl<TransactionKind>>(
        find.byKey(recordKind),
      );
      expect(kind.selected, TransactionKind.transfer);
      expect(saveLabel(tester), vi.recordSaveAmount(_vnd(2000000)));
      expect(_fieldValue(tester, recordFrom), 'Techcombank');
      expect(_fieldValue(tester, recordTo), 'MoMo');
      expect(
        tester.widget<TextField>(find.byKey(recordFeeAmount)).controller!.text,
        '3.300',
      );
      expect(_fieldValue(tester, recordFeeCategory), 'Phí');
      await tapShown(tester, find.byKey(recordSave));
      await _settleDrafts(tester);
      expect(_draftOf(drafts), isNull);
      expect(
        storedTransactions(server).where((doc) => doc['amount'] == 3300),
        hasLength(1),
      );
    });

    testWidgets('a Đích or fee category that cannot be picked any more is '
        'dropped', (tester) async {
      seedAccount(server, account('acc-old', name: 'Cũ', hidden: true));
      await drafts.save(
        testUser.uid,
        testHouseholdId,
        RecordDraft(
          kind: TransactionKind.transfer,
          expression: '5000',
          accountId: bankId,
          toAccountId: 'acc-old',
          feeText: '100',
          feeCategoryId: giftId,
          occurredOn: CalendarDay(2026, 11, 24),
          minuteOfDay: 600,
        ),
      );
      await pumpRecord(tester, server, drafts: drafts);
      expect(_fieldValue(tester, recordFrom), 'Techcombank');
      expect(_fieldValue(tester, recordTo), vi.recordPickTo);
      // The default fee category instead of the hidden "Quà".
      expect(_fieldValue(tester, recordFeeCategory), 'Phí');
    });

    testWidgets("keeps another member's private funds as Đích (Story 6.3); "
        'the next run opens with them and saves to the pf: alias', (
      tester,
    ) async {
      seedLastUsed(server, bankId);
      await pumpRecord(tester, server, drafts: drafts);
      await tapQuickRecord(tester, quickTransfer);
      await typeOnKeypad(tester, '200k');
      await tapShown(tester, find.byKey(recordTo));
      await tapShown(
        tester,
        find.byKey(const ValueKey('account-picker-member-$lanMembershipId')),
      );
      await _settleDrafts(tester);
      expect(memberFundOf(_draftOf(drafts)!.toAccountId), lanMembershipId);

      await _stopApp(tester);
      await pumpRecord(tester, server, drafts: drafts);
      expect(find.byKey(recordRestored), findsOneWidget);
      expect(_fieldValue(tester, recordTo), vi.bookPrivateFundOf('Lan'));
      await tapShown(tester, find.byKey(recordSave));
      await tester.pumpAndSettle();
      final doc = storedTransactions(server)
          .singleWhere((doc) => doc['kind'] == 'transfer');
      expect(doc['to_account_id'], 'pf:$lanMembershipId');
    });

    testWidgets("drops another member's private funds that no longer take "
        'transfers', (tester) async {
      await drafts.save(
        testUser.uid,
        testHouseholdId,
        RecordDraft(
          kind: TransactionKind.transfer,
          expression: '5000',
          accountId: bankId,
          toAccountId: memberFundChoice('m-gone'),
          occurredOn: CalendarDay(2026, 11, 24),
          minuteOfDay: 600,
        ),
      );
      await pumpRecord(tester, server, drafts: drafts);
      expect(_fieldValue(tester, recordTo), vi.recordPickTo);
    });
  });

  testWidgets('expanded: "Chuyển khoản" on Home opens the panel on the '
      'transfer tab, without keypad', (tester) async {
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, size: expandedSize);
    await tapQuickRecord(tester, quickTransfer);
    expect(find.byType(RecordFormPanel), findsOneWidget);
    expect(find.byType(AmountKeypad), findsNothing);
    expect(find.byKey(recordFrom), findsOneWidget);
    expect(find.byKey(recordSwap), findsOneWidget);
  });

  testWidgets('a viewer has no "Chuyển khoản" on Home', (tester) async {
    await pumpRecord(tester, server, role: HouseholdRole.viewer);
    expect(find.byKey(quickTransfer), findsNothing);
  });

  testWidgets('200% text at 360, in both languages: the transfer tab with '
      'the fee open and the Đích picker do not overflow', (tester) async {
    seedLastUsed(server, bankId);
    for (final locale in AppLocalizations.supportedLocales) {
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/transfer',
        textScale: 2,
        locale: locale,
      );
      expect(tester.takeException(), isNull, reason: '$locale');
      await tapShown(tester, find.byKey(recordHideKeypad));
      await _openFee(tester);
      expect(tester.takeException(), isNull, reason: '$locale');
      await tapShown(tester, find.byKey(recordTo));
      expect(tester.takeException(), isNull, reason: '$locale');
    }
  });

  testWidgets('S11 transfer light golden: a transfer with its fee open', (
    tester,
  ) async {
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await typeOnKeypad(tester, '2000k');
    await chooseTo(tester, momoId);
    await tapShown(tester, find.byKey(recordHideKeypad));
    await _typeFee(tester, '3300');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(recordFeeCaption));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/record_form_transfer.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('Đích picker light golden: Nguồn shows off', (tester) async {
    seedLastUsed(server, bankId);
    await pumpRecord(tester, server, location: '/transaction/new/transfer');
    await chooseTo(tester, momoId);
    await tapShown(tester, find.byKey(recordTo));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/record_to_picker.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
