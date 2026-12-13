import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/home/quick_record.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/theme/app_colors.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

/// Passes writes on to [_inner] once [_hold] completes, counting them.
final class _HeldWriter implements LedgerWriter {
  new(this._inner, this._hold, this._onWrite);

  final LedgerWriter _inner;
  final Future<void> _hold;
  final void Function() _onWrite;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    _onWrite();
    await _hold;
    return await _inner.write(operations);
  }
}

/// [minor] VND as the app shows it in Vietnamese.
String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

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

/// Fills an expense of 392.000 ₫ on "Ăn uống" (alone) from "Ví".
Future<void> _fillExpense(WidgetTester tester) async {
  await typeOnKeypad(tester, '350k+42k');
  await chooseParentOnly(tester, foodId);
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  late MemoryLedgerServer server;

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
  });

  testWidgets('[+] opens S11: ✕, no bottom bar, the fields in order with '
      'their fixed labels, now and the last used account', (tester) async {
    seedLastUsed(server, walletId);
    final router = await pumpRecord(tester, server);
    await openWithFab(tester);

    expect(currentPath(router), '/transaction/new/expense');
    expect(find.text(vi.recordFormTitle), findsOneWidget);
    expect(find.byType(CloseButton), findsOneWidget);
    expect(find.byType(AppBottomNav), findsNothing);
    expect(find.byType(WriteAccessGate), findsOneWidget);
    expect(find.byType(AmountKeypad), findsOneWidget);
    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.expense);
    double top(Key key) => tester.getTopLeft(find.byKey(key)).dy;
    final order = [
      recordKind,
      recordAmount,
      recordCategory,
      recordAccount,
      recordNote,
      recordTags,
      recordDate,
    ];
    for (var i = 1; i < order.length; i++) {
      expect(top(order[i]), greaterThan(top(order[i - 1])), reason: '$i');
    }
    // The Save bar sits right above the keypad.
    expect(
      tester.getTopLeft(find.byType(AmountKeypad)).dy,
      greaterThan(top(recordSave)),
    );
    for (final label in [
      vi.amountInputLabel,
      vi.recordCategoryLabel,
      vi.recordAccountLabel,
      vi.recordDateLabel,
      vi.recordNoteLabel,
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text(vi.recordPickCategory), findsWidgets);
    expect(find.text('Ví'), findsOneWidget);
    expect(find.text(vi.recordDateToday('10:16')), findsOneWidget);
    expect(find.text(vi.recordTags), findsOneWidget);
    // Nothing typed: "Lưu" is off and says why.
    expect(saveEnabled(tester), isFalse);
    expect(saveLabel(tester), vi.commonSave);
    expect(find.text(vi.amountErrorEmpty), findsOneWidget);
    expect(_focused([recordAmount]), recordAmount);
  });

  testWidgets('Tab goes amount → Danh mục → Tài khoản tiền → Ghi chú → Tag → '
      'Đám tiệc → Ảnh → Ngày giờ → Lưu; Shift+Tab from the amount reaches '
      'the type', (tester) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await _fillExpense(tester);
    // Back on the amount field.
    await tapShown(tester, find.byKey(recordAmount));

    const keys = [
      recordKind,
      recordAmount,
      recordCategory,
      recordAccount,
      recordNote,
      recordTags,
      recordEvent,
      recordPhotos,
      recordDatePrev,
      recordDate,
      recordDateNext,
      recordSave,
    ];
    final seen = <Key?>[_focused(keys)];
    for (var i = 0; i < 10; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      seen.add(_focused(keys));
    }
    expect(seen, [
      recordAmount,
      recordCategory,
      recordAccount,
      recordNote,
      recordTags,
      recordEvent,
      recordPhotos,
      recordDatePrev,
      recordDate,
      recordDateNext,
      recordSave,
    ]);
    await tapShown(tester, find.byKey(recordAmount));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(_focused(keys), recordKind);
  });

  testWidgets('saves an expense (UJ-2): the document on the server, the '
      'form closes, the snackbar says and reads it, the focus is back on '
      '[+]', (tester) async {
    final semantics = tester.ensureSemantics();
    seedLastUsed(server, walletId);
    final router = await pumpRecord(tester, server);
    await openWithFab(tester);
    await _fillExpense(tester);

    expect(find.text('Ăn uống'), findsOneWidget);
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(392000)));
    expect(
      tester.getSemantics(find.byKey(recordSave)),
      isSemantics(
        label: vi.recordSaveSpoken('Chi 392.000 đồng'),
        isButton: true,
        isEnabled: true,
      ),
    );
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    expect(currentPath(router), '/home');
    final created = storedTransactions(server)
        .where((doc) => doc['id'] != 'tx-before')
        .single;
    expect(created['kind'], 'expense');
    expect(created['amount'], 392000);
    expect(created['currency'], 'VND');
    expect(created['category_id'], foodId);
    expect(created['account_id'], walletId);
    expect(created['occurred_on'], '2026-11-24');
    expect(created['created_by'], testUser.uid);
    expect(created['origin'], 'normal');
    expect(created['note'], '');
    expect(created['tags'], isEmpty);
    expect(created['write_op'], 'create');
    expect(created['id'], matches(RegExp(r'^[0-9a-f-]{36}$')));

    final text = _snackText(tester);
    expect(text.data, vi.recordSaved('Chi', _vnd(392000)));
    expect(text.semanticsLabel, vi.recordSavedSpoken('Chi 392.000 đồng'));
    expect(
      tester.widget<FabRecord>(find.byType(FabRecord)).focusNode!.hasFocus,
      isTrue,
    );
    // It hides by itself after 4 seconds.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    semantics.dispose();
  });

  testWidgets('Home "Thu" opens S11 on the income tab, with the income '
      'categories', (tester) async {
    await pumpRecord(tester, server);
    expect(find.text(vi.homeQuickRecordHeading), findsOneWidget);
    await tapShown(tester, find.byKey(quickIncome));

    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.income);
    await tapShown(tester, find.byKey(recordCategory));
    expect(find.text('Lương'), findsOneWidget);
    expect(find.text('Ăn uống'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('category-picker-$salaryId')));
    await tester.pumpAndSettle();
    await typeOnKeypad(tester, '5000k');
    await chooseAccount(tester, bankId);
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    final created = storedTransactions(server).single;
    expect(created['kind'], 'income');
    expect(created['amount'], 5000000);
    expect(created['category_id'], salaryId);
    expect(created['account_id'], bankId);
    expect(_snackText(tester).data, vi.recordSaved('Thu', _vnd(5000000)));
    final button = tester.widget<QuickEntryTile>(find.byKey(quickIncome));
    expect(button.focusNode!.hasFocus, isTrue);
  });

  testWidgets('offline: saved on the device at once, the offline snackbar, '
      '"Lưu" stays on with only the offline banner', (tester) async {
    seedLastUsed(server, walletId);
    final connectivity = FakeConnectivityService.offline();
    await pumpRecord(tester, server, connectivity: connectivity);
    server.reachable = false;
    await openWithFab(tester);
    expect(find.byType(OfflineBanner), findsOneWidget);
    await _fillExpense(tester);
    expect(saveEnabled(tester), isTrue);

    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    final text = _snackText(tester);
    expect(text.data, vi.recordSavedOffline);
    expect(
      text.semanticsLabel,
      vi.recordSavedOfflineSpoken('Chi 392.000 đồng'),
    );
    expect(storedTransactions(server), hasLength(1));
    // Home already counts it: "Ví" 240.000 − 392.000.
    expect(find.text(_vnd(-152000)), findsWidgets);
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(storedTransactions(server), hasLength(2));
  });

  testWidgets('a negative expense is a refund: "Lưu · −25.000 ₫", read '
      '"Lưu Hoàn tiền 25.000 đồng", stored as −25000', (tester) async {
    final semantics = tester.ensureSemantics();
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await typeOnKeypad(tester, '−25k');
    await chooseCategory(tester, travelId);

    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(-25000)));
    expect(
      tester.getSemantics(find.byKey(recordSave)),
      isSemantics(
        label: vi.recordSaveSpoken('Hoàn tiền 25.000 đồng'),
        isButton: true,
      ),
    );
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();
    final created = storedTransactions(server)
        .where((doc) => doc['id'] != 'tx-before')
        .single;
    expect(created['amount'], -25000);
    expect(created['category_id'], travelId);
    semantics.dispose();
  });

  testWidgets('"Lưu" is off with its reason, the first that applies, also '
      'read as its hint', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpRecord(tester, server);
    await openWithFab(tester);

    void expectReason(String reason) {
      expect(saveEnabled(tester), isFalse, reason: reason);
      expect(tester.widget<Text>(find.byKey(recordSaveReason)).data, reason);
      expect(
        tester.getSemantics(find.byKey(recordSave)).getSemanticsData().hint,
        reason,
      );
    }

    expectReason(vi.amountErrorEmpty);
    await typeOnKeypad(tester, '350k+');
    expectReason(vi.amountErrorIncomplete('+'));
    await typeOnKeypad(tester, '42k');
    expectReason(vi.recordPickCategory);
    await chooseCategory(tester, travelId);
    // No transaction of this user yet: no account chosen for them.
    expect(find.text(vi.recordPickAccount), findsWidgets);
    expectReason(vi.recordPickAccount);
    await chooseAccount(tester, walletId);
    expect(saveEnabled(tester), isTrue);
    expect(find.byKey(recordSaveReason), findsNothing);
    semantics.dispose();
  });

  testWidgets('switching Chi → Thu keeps the amount, account, date, note '
      'and tags; drops the expense category', (tester) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await _fillExpense(tester);
    await tester.tap(find.byKey(recordDatePrev));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(recordNote), 'Chợ sáng');
    await tester.pumpAndSettle();

    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();

    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(392000)));
    expect(find.text('Ví'), findsOneWidget);
    expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);
    expect(find.text('Chợ sáng'), findsOneWidget);
    expect(find.text('Ăn uống'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(recordSaveReason)).data,
      vi.recordPickCategory,
    );
  });

  testWidgets('‹ moves a day back keeping the time; the saved day and '
      'moment follow it', (tester) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await _fillExpense(tester);
    await tester.tap(find.byKey(recordDatePrev));
    await tester.pumpAndSettle();
    expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);
    await tester.tap(find.byKey(recordDateNext));
    await tester.tap(find.byKey(recordDateNext));
    await tester.pumpAndSettle();
    expect(find.text(vi.recordDateTomorrow('10:16')), findsOneWidget);
    await tester.tap(find.byKey(recordDatePrev));
    await tester.tap(find.byKey(recordDatePrev));
    await tester.tap(find.byKey(recordDatePrev));
    await tester.pumpAndSettle();
    expect(
      find.text(vi.recordDateOther('22/11/2026', '10:16')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(recordDateNext));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();
    final created = storedTransactions(server)
        .where((doc) => doc['id'] != 'tx-before')
        .single;
    expect(created['occurred_on'], '2026-11-23');
    expect(created['occurred_at'], DateTime(2026, 11, 23, 10, 16).toUtc());
  });

  testWidgets('tapping the date opens the date then the time picker; a '
      'cancelled time keeps the time', (tester) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await tapShown(tester, find.byKey(recordDate));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    final material = MaterialLocalizations.of(
      tester.element(find.byType(DatePickerDialog)),
    );
    await tester.tap(find.text('20'));
    await tester.tap(find.text(material.okButtonLabel));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(find.text(material.cancelButtonLabel));
    await tester.pumpAndSettle();
    expect(
      find.text(vi.recordDateOther('20/11/2026', '10:16')),
      findsOneWidget,
    );
  });

  testWidgets('tags: typed, trimmed, without repeats, from the ones used '
      'before, removed; "Xong" keeps them and they are saved', (tester) async {
    seedLastUsed(server, walletId);
    seedTransaction(
      server,
      Transaction.expense(
        id: 'tx-tagged',
        amount: const Money(5000, 'VND'),
        occurredOn: CalendarDay(2026, 11, 2),
        occurredAt: DateTime.utc(2026, 11, 2),
        account: const AccountRef.owned(bankId),
        categoryId: travelId,
        createdBy: 'other',
        createdAt: DateTime.utc(2026, 11, 2),
        updatedBy: 'other',
        editedAt: DateTime.utc(2026, 11, 2),
        tags: const ['Tết', 'cà phê'],
      ),
    );
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await _fillExpense(tester);
    await tapShown(tester, find.byKey(recordTags));

    await tester.enterText(
      find.byKey(const ValueKey('record-tags-input')),
      '  du lịch ',
    );
    await tester.tap(find.byKey(const ValueKey('record-tags-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('record-tags-input')),
      'du lịch',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('record-tags-input')),
      '   ',
    );
    await tester.tap(find.byKey(const ValueKey('record-tags-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('record-tag-du lịch')), findsOneWidget);
    // The tags used before, sorted without regard to case.
    expect(
      tester.getTopLeft(find.text('cà phê')).dx,
      lessThan(tester.getTopLeft(find.text('Tết')).dx),
    );
    await tester.tap(find.byKey(const ValueKey('record-tag-suggestion-Tết')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('record-tag-suggestion-cà phê')),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip(vi.recordTagRemove('cà phê')), findsOneWidget);
    await tester.tap(find.byTooltip(vi.recordTagRemove('cà phê')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record-tags-done')));
    await tester.pumpAndSettle();
    expect(find.text(vi.recordTagsCount(2)), findsOneWidget);

    await tester.enterText(find.byKey(recordNote), '  Chợ sáng  ');
    await tapShown(tester, find.byKey(recordSave));
    final created = storedTransactions(server)
        .singleWhere((doc) => doc['amount'] == 392000);
    expect(created['tags'], ['du lịch', 'Tết']);
    expect(created['note'], 'Chợ sáng');
  });

  group('Enter in the amount field', () {
    testWidgets('on a valid form it saves once and shows the snackbar', (
      tester,
    ) async {
      seedLastUsed(server, walletId);
      final router = await pumpRecord(tester, server);
      await openWithFab(tester);
      await _fillExpense(tester);
      await tapShown(tester, find.byKey(recordAmount));
      expect(_focused([recordAmount]), recordAmount);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(currentPath(router), '/home');
      expect(
        storedTransactions(server).where((doc) => doc['id'] != 'tx-before'),
        hasLength(1),
      );
      expect(_snackText(tester).data, vi.recordSaved('Chi', _vnd(392000)));
    });

    testWidgets('with no category chosen it writes nothing', (tester) async {
      seedLastUsed(server, walletId);
      await pumpRecord(tester, server);
      await openWithFab(tester);
      await typeOnKeypad(tester, '5k');
      expect(_focused([recordAmount]), recordAmount);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(storedTransactions(server), hasLength(1));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a viewer who opened the form by link writes nothing', (
      tester,
    ) async {
      seedLastUsed(server, walletId);
      await pumpRecord(
        tester,
        server,
        role: HouseholdRole.viewer,
        location: '/transaction/new/expense',
      );
      await typeOnKeypad(tester, '5k');
      await chooseCategory(tester, travelId);
      await tapShown(tester, find.byKey(recordAmount));
      expect(_focused([recordAmount]), recordAmount);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(storedTransactions(server), hasLength(1));
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  testWidgets('two quick taps on "Lưu" while the first save runs save '
      'once', (tester) async {
    seedLastUsed(server, walletId);
    final hold = Completer<void>();
    var writes = 0;
    await pumpRecord(
      tester,
      server,
      overrides: [
        transactionUseCasesProvider.overrideWith((ref) {
          final writer = ref.watch(ledgerWriterProvider);
          if (writer == null) return null;
          return TransactionUseCases(
            _HeldWriter(writer, hold.future, () => writes++),
          );
        }),
      ],
    );
    await openWithFab(tester);
    await _fillExpense(tester);

    await tester.tap(find.byKey(recordSave));
    await tester.tap(find.byKey(recordSave));
    hold.complete();
    await tester.pumpAndSettle();

    expect(writes, 1);
    expect(
      storedTransactions(server).where((doc) => doc['id'] != 'tx-before'),
      hasLength(1),
    );
  });

  group('closing', () {
    testWidgets('an empty form closes at once', (tester) async {
      final router = await pumpRecord(tester, server);
      await openWithFab(tester);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmDialog), findsNothing);
      expect(currentPath(router), '/home');
    });

    testWidgets('with an amount, ✕ asks "Bỏ Giao dịch này?"; "Tiếp tục sửa" '
        'stays, "Bỏ" closes', (tester) async {
      final router = await pumpRecord(tester, server);
      await openWithFab(tester);
      await typeOnKeypad(tester, '5');
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text(vi.recordDiscardTitle), findsOneWidget);
      await tester.tap(find.text(vi.discardChangesKeepEditing));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(saveLabel(tester), vi.recordSaveAmount(_vnd(5)));

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.discardChangesDiscard));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/home');
      expect(storedTransactions(server), isEmpty);
    });

    testWidgets('the system back asks too', (tester) async {
      await pumpRecord(tester, server);
      await openWithFab(tester);
      await typeOnKeypad(tester, '5');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(vi.recordDiscardTitle), findsOneWidget);
    });

    testWidgets('Esc asks too; Esc in the dialog closes only the dialog', (
      tester,
    ) async {
      await pumpRecord(tester, server);
      await openWithFab(tester);
      await typeOnKeypad(tester, '5');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(vi.recordDiscardTitle), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(vi.recordDiscardTitle), findsNothing);
      expect(find.byType(RecordFormScreen), findsOneWidget);
    });

    testWidgets('Esc on an open picker closes the picker first', (
      tester,
    ) async {
      await pumpRecord(tester, server);
      await openWithFab(tester);
      await typeOnKeypad(tester, '5');
      await tapShown(tester, find.byKey(recordCategory));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('category-picker-$foodId')),
        findsNothing,
      );
      expect(find.text(vi.recordDiscardTitle), findsNothing);
    });
  });

  group('numeric keypad', () {
    testWidgets('open with the amount; closed by "Ghi chú" or "Ẩn bàn phím '
        'số"; a picker keeps it as it is; a tap on the amount opens it', (
      tester,
    ) async {
      await pumpRecord(tester, server);
      await openWithFab(tester);
      expect(find.byType(AmountKeypad), findsOneWidget);
      await tapShown(tester, find.byKey(recordNote));
      expect(find.byType(AmountKeypad), findsNothing);
      await tapShown(tester, find.byKey(recordAmount));
      expect(find.byType(AmountKeypad), findsOneWidget);
      // The hide button sits right above the keys.
      expect(
        tester.getBottomLeft(find.byKey(recordHideKeypad)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(AmountKeypad)).dy),
      );
      await tester.tap(find.byKey(recordHideKeypad));
      await tester.pumpAndSettle();
      expect(find.byType(AmountKeypad), findsNothing);
      await tapShown(tester, find.byKey(recordCategory));
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.byType(AmountKeypad), findsNothing);
      await tapShown(tester, find.byKey(recordAmount));
      expect(find.byType(AmountKeypad), findsOneWidget);
    });
  });

  testWidgets('expanded: "Chi" on Home opens the record-form-panel dialog '
      'without keypad; saving closes it and gives the focus back', (
    tester,
  ) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server, size: expandedSize);
    await tapShown(tester, find.byKey(quickExpense));

    expect(find.byType(RecordFormPanel), findsOneWidget);
    expect(find.byType(AmountKeypad), findsNothing);
    expect(
      tester.getSize(find.byType(RecordFormPanel)).width,
      lessThanOrEqualTo(expandedSize.width),
    );
    final panel = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getSize(panel.first).width, recordFormPanelMaxWidth);
    // A hardware keyboard types the amount.
    for (final (key, character) in [
      (LogicalKeyboardKey.digit5, '5'),
      (LogicalKeyboardKey.digit0, '0'),
      (LogicalKeyboardKey.digit0, '0'),
      (LogicalKeyboardKey.digit0, '0'),
    ]) {
      await tester.sendKeyDownEvent(key, character: character);
      await tester.sendKeyUpEvent(key);
    }
    await tester.pumpAndSettle();
    await chooseCategory(tester, travelId);
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(5000)));
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    expect(find.byType(RecordFormPanel), findsNothing);
    expect(_snackText(tester).data, vi.recordSaved('Chi', _vnd(5000)));
    final button = tester.widget<QuickEntryTile>(find.byKey(quickExpense));
    expect(button.focusNode!.hasFocus, isTrue);
  });

  testWidgets('expanded: closing an empty panel with ✕', (tester) async {
    await pumpRecord(tester, server, size: expandedSize);
    await tapShown(tester, find.byKey(quickIncome));
    await tester.tap(find.byKey(const ValueKey('record-form-panel-close')));
    await tester.pumpAndSettle();
    expect(find.byType(RecordFormPanel), findsNothing);
  });

  group('access', () {
    testWidgets('an editor who becomes a viewer keeps the form, with the '
        'band, and cannot save', (tester) async {
      seedLastUsed(server, walletId);
      final households = FakeHouseholdRepository.owner(
        testHousehold(role: HouseholdRole.editor),
      );
      await pumpRecord(tester, server, households: households);
      await openWithFab(tester);
      await _fillExpense(tester);
      expect(saveEnabled(tester), isTrue);

      households.emit([testHousehold(role: HouseholdRole.viewer)]);
      await tester.pumpAndSettle();
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(saveLabel(tester), vi.recordSaveAmount(_vnd(392000)));
      expect(saveEnabled(tester), isFalse);
    });

    testWidgets('a viewer has no [+] and no "Ghi nhanh"; opened by link, '
        'the form cannot save', (tester) async {
      await pumpRecord(tester, server, role: HouseholdRole.viewer);
      expect(find.byType(FabRecord), findsNothing);
      expect(find.text(vi.homeQuickRecordHeading), findsNothing);
      expect(find.byType(QuickRecordPanel), findsNothing);

      await pumpRecord(
        tester,
        server,
        role: HouseholdRole.viewer,
        location: '/transaction/new/income',
      );
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      expect(saveEnabled(tester), isFalse);
    });

    testWidgets('a failure shows under the fields and the form stays', (
      tester,
    ) async {
      seedLastUsed(server, walletId);
      await pumpRecord(tester, server);
      await openWithFab(tester);
      await _fillExpense(tester);
      // The owner hides "Ăn uống" on another device meanwhile.
      seedCategory(server, category(foodId, name: 'Ăn uống', hidden: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(recordSave));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(find.text(vi.failureInvalidData), findsOneWidget);
    });
  });

  testWidgets('a link with an unknown kind opens the expense tab', (
    tester,
  ) async {
    await pumpRecord(tester, server, location: '/transaction/new/gift');
    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.expense);
  });

  testWidgets('from 175% text, "Lưu" drops the amount but still reads it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server, textScale: 1.75);
    await openWithFab(tester);
    await _fillExpense(tester);
    expect(saveLabel(tester), vi.commonSave);
    expect(
      tester.getSemantics(find.byKey(recordSave)),
      isSemantics(label: vi.recordSaveSpoken('Chi 392.000 đồng')),
    );
    semantics.dispose();
  });

  testWidgets('200% text at 360, in both languages, with a reason under '
      '"Lưu": no overflow', (tester) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/expense',
        textScale: 2,
        locale: locale,
      );
      expect(tester.takeException(), isNull, reason: '$locale');
      expect(find.byKey(recordSaveReason), findsOneWidget);
      await tapShown(tester, find.byKey(recordHideKeypad));
      expect(tester.takeException(), isNull, reason: '$locale');
    }
    expect(en.recordFormTitle, isNotEmpty);
  });

  testWidgets('S11: the kind is a segmented control above one white card '
      'that holds the fields in their fixed order (Story 19.4)', (
    tester,
  ) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);

    expect(find.byType(SegmentedControl<TransactionKind>), findsOneWidget);
    final card = find.byKey(const ValueKey('record-form-fields-card'));
    expect(card, findsOneWidget);
    for (final key in const [
      'record-form-amount',
      'record-form-category',
      'record-form-account',
    ]) {
      expect(
        find.descendant(of: card, matching: find.byKey(ValueKey(key))),
        findsOneWidget,
        reason: key,
      );
    }
    // The kind is outside the card, above it; fields stack, never side by
    // side.
    expect(
      find.descendant(of: card, matching: find.byKey(recordKind)),
      findsNothing,
    );
    final tops = [
      for (final key in const [
        'record-form-amount',
        'record-form-category',
        'record-form-account',
      ])
        tester.getTopLeft(find.byKey(ValueKey(key))).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(tops.toSet(), hasLength(3));
    expect(
      tester.getTopLeft(find.byKey(recordKind)).dy,
      lessThan(tester.getTopLeft(card).dy),
    );
    final decoration =
        tester.widget<DecoratedBox>(card).decoration as BoxDecoration;
    expect(decoration.color, AppColors.defaultLight.surfaceContainerLowest);
  });

  testWidgets('S11 compact light golden: an expense filled in', (tester) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server);
    await openWithFab(tester);
    await _fillExpense(tester);
    await tester.ensureVisible(find.byKey(recordKind));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/record_form_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S11 expanded light golden: the panel', (tester) async {
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server, size: expandedSize);
    await tapShown(tester, find.byKey(quickExpense));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/record_form_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
