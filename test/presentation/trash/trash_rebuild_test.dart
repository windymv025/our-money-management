import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/trash/trash_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';

Transaction _deleted(String id, int hour, {String? note}) =>
    switch (bookExpenseAt(id, bookToday, hour)) {
      final Expense tx => tx.copyWith(
        note: note ?? tx.note,
        deletedAt: testNow.toUtc().subtract(const Duration(hours: 1)),
      ),
      final other => other,
    };

void main() {
  testWidgets('changing one deleted transaction rebuilds no other card of '
      'the trash', (tester) async {
    final ledger = TestLedger(
      bookLedger([_deleted('a', 8), _deleted('b', 9), _deleted('c', 10)]),
    );
    await pumpBook(tester, location: '/household/trash', ledger: ledger);
    expect(find.byType(TrashRow), findsNWidgets(3));

    final rebuilt = <String>[];
    debugOnRebuildDirtyWidget = (element, _) {
      final widget = element.widget;
      if (widget is TrashRow) rebuilt.add(widget.entry.transaction.id);
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    ledger.emit(
      bookLedger([
        _deleted('a', 8),
        _deleted('b', 9, note: 'Đã sửa'),
        _deleted('c', 10),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Đã sửa'), findsOneWidget);
    expect(rebuilt.toSet(), {'b'});
  });
}
