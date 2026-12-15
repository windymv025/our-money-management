import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/home/home_balances.dart';
import 'package:our_money/presentation/home/period_card.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';

/// A window tall enough to build three days of ten rows.
const Size _tall = Size(360, 4000);

final List<CalendarDay> _days = [
  bookToday,
  bookYesterday,
  CalendarDay(2026, 11, 22),
];

/// Three days with ten expenses each: `tx-<day>-<n>`.
List<Transaction> _transactions({String? changedNote, int changed = 3}) => [
  for (final (d, day) in _days.indexed)
    for (var n = 0; n < 10; n++)
      bookExpenseAt('tx-$d-$n', day, 8 + n).copyWith(
        note: changedNote != null && d == 0 && n == changed
            ? changedNote
            : 'Ghi chú $d-$n',
      ),
];

LedgerSnapshot _ledger({String? changedNote, int changed = 3}) =>
    bookLedger(_transactions(changedNote: changedNote, changed: changed));

/// Counts the elements rebuilt, by the type of their widget, since [reset].
final class _Rebuilds {
  final List<Element> _elements = [];

  void start() => debugOnRebuildDirtyWidget = (element, _) {
    _elements.add(element);
  };

  void stop() => debugOnRebuildDirtyWidget = null;

  void reset() => _elements.clear();

  /// How many [TransactionRow]s were rebuilt, by transaction ID.
  Map<String, int> rows() {
    final counts = <String, int>{};
    for (final element in _elements) {
      final widget = element.widget;
      if (widget is TransactionRow) {
        final id = widget.entry.transaction.id;
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }
    return counts;
  }

  int of(Type type) =>
      _elements.where((element) => element.widget.runtimeType == type).length;
}

void main() {
  late _Rebuilds rebuilds;

  setUp(() {
    rebuilds = _Rebuilds()..start();
  });

  tearDown(() => rebuilds.stop());

  testWidgets('editing the note of a transaction of one day rebuilds no row of '
      'the other days', (tester) async {
    final ledger = TestLedger(_ledger());
    await pumpBook(tester, ledger: ledger, size: _tall);
    expect(find.byType(TransactionRow), findsNWidgets(30));

    rebuilds.reset();
    ledger.emit(_ledger(changedNote: 'Đã sửa'));
    await tester.pumpAndSettle();

    expect(find.text('Đã sửa'), findsOneWidget);
    final rows = rebuilds.rows();
    for (final id in rows.keys) {
      expect(id, startsWith('tx-0-'), reason: 'only the first day: $id');
    }
    expect(rows.values.fold<int>(0, (a, b) => a + b), lessThanOrEqualTo(10));
  });

  testWidgets('a transaction that changes its pending state rebuilds only '
      'its own row', (tester) async {
    final pending = MemoryPendingChangesRepository(
      householdId: testHouseholdId,
    );
    await pumpBook(
      tester,
      ledger: TestLedger(_ledger()),
      size: _tall,
      pending: pending,
    );

    rebuilds.reset();
    pending.setPendingIds(testHouseholdId, {'tx-1-4'});
    await tester.pumpAndSettle();

    expect(rebuilds.rows().keys, {'tx-1-4'});
  });

  testWidgets('a members stream that repeats the same names rebuilds no '
      'row', (tester) async {
    final members = FakeMembersRepository();
    await pumpBook(
      tester,
      ledger: TestLedger(_ledger()),
      size: _tall,
      members: members,
    );

    rebuilds.reset();
    members.emitMembers([...testMembers]);
    await tester.pumpAndSettle();

    expect(rebuilds.rows(), isEmpty);
  });

  testWidgets('Home: editing a note rebuilds neither the Period card nor '
      'the balances', (tester) async {
    final ledger = TestLedger(_ledger());
    await pumpBook(tester, ledger: ledger, location: '/home', size: _tall);
    expect(find.byType(PeriodCard), findsOneWidget);

    rebuilds.reset();
    // The newest row of Home's recent transactions.
    ledger.emit(_ledger(changedNote: 'Đã sửa', changed: 9));
    await tester.pumpAndSettle();

    expect(find.text('Đã sửa'), findsOneWidget);
    expect(rebuilds.of(PeriodCard), 0);
    expect(rebuilds.of(HomeBalances), 0);
  });
}
