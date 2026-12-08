import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/transactions/transaction.dart';

void main() {
  test('newTransaction with copyOfId: ?copy=<id>, keepDate only when set', () {
    expect(
      AppRoutes.newTransaction(
        TransactionKind.expense,
        copyOfId: 'tx-1',
        keepDate: true,
      ),
      '/transaction/new/expense?copy=tx-1&keepDate=1',
    );
    expect(
      AppRoutes.newTransaction(TransactionKind.expense, copyOfId: 'tx-1'),
      '/transaction/new/expense?copy=tx-1',
    );
    expect(
      AppRoutes.newTransaction(TransactionKind.income, keepDate: true),
      '/transaction/new/income',
    );
  });
}
