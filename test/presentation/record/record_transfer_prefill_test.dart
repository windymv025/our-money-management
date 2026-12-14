// S11 opened with a transfer prefill (Story 7.2, "Trả thẻ"): the sides and
// the amount from the route, the amount still editable.

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/segmented_control.dart';

import '../../support/record_harness.dart';

Future<void> _open(
  WidgetTester tester, {
  String? from = walletId,
  String? to = bankId,
  int? amount,
}) async {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  await pumpRecord(
    tester,
    server,
    location: AppRoutes.newTransaction(
      TransactionKind.transfer,
      fromAccountId: from,
      toAccountId: to,
      amountMinor: amount,
    ),
  );
}

void main() {
  test('the route carries the sides and the amount as query parameters', () {
    final uri = Uri.parse(
      AppRoutes.newTransaction(
        TransactionKind.transfer,
        fromAccountId: 'a',
        toAccountId: 'b',
        amountMinor: 2500000,
      ),
    );
    expect(uri.path, '/transaction/new/transfer');
    expect(uri.queryParameters, {'from': 'a', 'to': 'b', 'amount': '2500000'});
    expect(
      AppRoutes.newTransaction(TransactionKind.expense),
      '/transaction/new/expense',
    );
  });

  testWidgets('opens as a transfer with both accounts and the amount, '
      'ready to save, the keypad closed', (tester) async {
    await _open(tester, amount: 2500000);

    expect(
      tester
          .widget<SegmentedControl<TransactionKind>>(find.byKey(recordKind))
          .selected,
      TransactionKind.transfer,
    );
    expect(
      find.descendant(of: find.byKey(recordFrom), matching: find.text('Ví')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(recordTo),
        matching: find.text('Techcombank'),
      ),
      findsOneWidget,
    );
    expect(saveEnabled(tester), isTrue);
    expect(find.byType(AmountKeypad), findsNothing);
  });

  testWidgets('the amount stays editable', (tester) async {
    await _open(tester, amount: 2500000);

    await tester.tap(find.byKey(recordAmount));
    await tester.pumpAndSettle();
    await typeOnKeypad(tester, '1k');

    expect(saveEnabled(tester), isTrue);
    expect(saveLabel(tester), contains('25.000.001.000'));
  });

  testWidgets('without an amount the keypad opens and Lưu waits for it', (
    tester,
  ) async {
    await _open(tester);

    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
  });
}
