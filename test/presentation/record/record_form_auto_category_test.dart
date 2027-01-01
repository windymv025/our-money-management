import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/record/record_pickers.dart';

import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

// The category picker that opens by itself once the amount is typed
// (Story 4.17).

const ValueKey<String> _done = recordHideKeypad;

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

Finder get _picker => find.byType(CategoryPickerSheet);

void main() {
  late AppLocalizations vi;
  late MemoryLedgerServer server;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
    seedLastUsed(server, walletId);
  });

  Future<void> openForm(WidgetTester tester, {String? location}) async {
    await pumpRecord(tester, server, location: location ?? '/book');
    if (location == null) await openWithFab(tester);
  }

  testWidgets('"Xong" hides the keypad and opens the category picker; a '
      'choice moves the focus to "Lưu" (the account is there)', (tester) async {
    await openForm(tester);
    await typeOnKeypad(tester, '350k');
    expect(_picker, findsNothing);
    await tester.tap(find.byKey(_done));
    await tester.pumpAndSettle();

    expect(find.byType(AmountKeypad), findsNothing);
    expect(_picker, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('category-picker-$travelId')));
    await tester.pumpAndSettle();

    expect(_picker, findsNothing);
    expect(find.text('Đi lại'), findsOneWidget);
    expect(_focused([recordSave]), recordSave);
  });

  testWidgets('a choice with no account yet moves the focus to '
      '"Tài khoản tiền"', (tester) async {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
    await openForm(tester);
    await typeOnKeypad(tester, '5k');
    await tester.tap(find.byKey(_done));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-picker-$travelId')));
    await tester.pumpAndSettle();

    expect(_focused([recordAccount, recordSave]), recordAccount);
  });

  testWidgets('closed without a choice: the focus is on "Danh mục" and it '
      'never opens by itself again', (tester) async {
    await openForm(tester);
    await typeOnKeypad(tester, '350k');
    await tester.tap(find.byKey(_done));
    await tester.pumpAndSettle();
    expect(_picker, findsOneWidget);

    await tester.tap(find.text(vi.commonClose));
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(_focused([recordCategory]), recordCategory);

    // The amount again, "Xong" again: nothing opens.
    await tapShown(tester, find.byKey(recordAmount));
    await tester.tap(find.byKey(_done));
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
  });

  testWidgets('Enter in the amount field opens it, once; with a category '
      'Enter saves as before', (tester) async {
    await openForm(tester);
    await typeOnKeypad(tester, '350k');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_picker, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('category-picker-$travelId')));
    await tester.pumpAndSettle();

    await tapShown(tester, find.byKey(recordAmount));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(storedTransactions(server), hasLength(2));
  });

  testWidgets('Tab in the amount field opens it', (tester) async {
    await openForm(tester);
    await typeOnKeypad(tester, '350k');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_picker, findsOneWidget);

    await tester.tap(find.text(vi.commonClose));
    await tester.pumpAndSettle();
    expect(_focused([recordCategory]), recordCategory);
  });

  group('does not open', () {
    testWidgets('with a category already chosen', (tester) async {
      await openForm(tester);
      await tapShown(tester, find.byKey(recordCategory));
      await tester.tap(find.byKey(const ValueKey('category-picker-$travelId')));
      await tester.pumpAndSettle();
      await tapShown(tester, find.byKey(recordAmount));
      await typeOnKeypad(tester, '350k');
      await tester.tap(find.byKey(_done));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
      expect(find.byType(AmountKeypad), findsNothing);
    });

    testWidgets('while the amount is empty or 0', (tester) async {
      await openForm(tester);
      await tester.tap(find.byKey(_done));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);

      await tapShown(tester, find.byKey(recordAmount));
      await typeOnKeypad(tester, '0');
      await tester.tap(find.byKey(_done));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
    });

    testWidgets('while the amount is not complete', (tester) async {
      await openForm(tester);
      await typeOnKeypad(tester, '35+');
      await tester.tap(find.byKey(_done));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
    });

    testWidgets('on a transfer', (tester) async {
      await openForm(tester, location: '/transaction/new/transfer');
      await typeOnKeypad(tester, '350k');
      await tester.tap(find.byKey(_done));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
      expect(find.byType(AmountKeypad), findsNothing);
    });

    testWidgets('after another field was used', (tester) async {
      await openForm(tester);
      await tapShown(tester, find.byKey(recordNote));
      await tapShown(tester, find.byKey(recordAmount));
      await typeOnKeypad(tester, '350k');
      await tester.tap(find.byKey(_done));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
    });

    testWidgets('when a screen reader is on', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await openForm(tester);
      await typeOnKeypad(tester, '350k');
      await tester.tap(find.byKey(_done));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
      expect(find.byType(AmountKeypad), findsNothing);
    });
  });

  testWidgets('changing the type and back does not count as using a '
      'field', (tester) async {
    await openForm(tester);
    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.categoryKindExpense));
    await tester.pumpAndSettle();
    await tapShown(tester, find.byKey(recordAmount));
    await typeOnKeypad(tester, '350k');
    await tester.tap(find.byKey(_done));
    await tester.pumpAndSettle();
    expect(_picker, findsOneWidget);
  });

  testWidgets('expanded panel: Enter opens it', (tester) async {
    await pumpRecord(tester, server, size: expandedSize);
    await openNewRecord(tester, TransactionKind.expense);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_picker, findsOneWidget);
  });
}
