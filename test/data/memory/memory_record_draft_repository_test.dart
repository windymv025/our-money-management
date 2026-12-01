import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';

void main() {
  final draft = RecordDraft(
    kind: TransactionKind.expense,
    expression: '5000',
    occurredOn: CalendarDay(2026, 11, 30),
    minuteOfDay: 600,
  );

  test('one draft per user and household; clear and clearAll', () async {
    final repository = MemoryRecordDraftRepository();
    expect(await repository.read('u1', 'h1'), isNull);
    await repository.save('u1', 'h1', draft);
    await repository.save('u1', 'h2', draft);
    expect(await repository.read('u1', 'h1'), draft);
    expect(await repository.read('u2', 'h1'), isNull);

    final other = RecordDraft(
      kind: TransactionKind.income,
      expression: '1',
      occurredOn: CalendarDay(2026, 11, 30),
      minuteOfDay: 0,
    );
    await repository.save('u1', 'h1', other);
    expect(await repository.read('u1', 'h1'), other);

    await repository.clear('u1', 'h1');
    expect(await repository.read('u1', 'h1'), isNull);
    expect(await repository.read('u1', 'h2'), draft);
    await repository.clearAll();
    expect(repository.stored, isEmpty);
  });
}
