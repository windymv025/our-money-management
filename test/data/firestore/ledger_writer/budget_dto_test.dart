import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/budget_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';

final DateTime _edited = DateTime.utc(2026, 12, 2, 4, 5, 6, 7);

WriteStamp _stamp({WriteOp op = WriteOp.create}) =>
    WriteStamp(writeOp: op, writeId: 'w1', editedAt: _edited, updatedBy: 'u1');

T _ok<T>(Result<T, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  const budget = Budget(
    id: 'B',
    categoryId: 'food',
    periodLabel: '2026-12',
    amount: Money(5000000, 'VND'),
  );

  test('writes every field, created_by and created_at only when known', () {
    final created = BudgetDto.fromBudget(
      budget,
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: _edited,
    ).toMap();
    expect(created, {
      'id': 'B',
      'category_id': 'food',
      'period_label': '2026-12',
      'amount': 5000000,
      'currency': 'VND',
      'deleted_at': null,
      'created_by': 'u1',
      'created_at': _edited,
      ..._stamp().toMap(),
    });
    final updated = BudgetDto.fromBudget(
      budget,
      stamp: _stamp(op: WriteOp.update),
    ).toMap();
    expect(updated.containsKey('created_by'), isFalse);
    expect(updated.containsKey('created_at'), isFalse);
  });

  test('reads back what it writes and keeps unknown fields', () {
    final map = {
      ...BudgetDto.fromBudget(
        budget,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap(),
      'later_field': 'x',
    };
    final read = _ok(BudgetDto.fromMap(map));
    expect(read.extra, {'later_field': 'x'});
    expect(read.toMap(), map);
    expect(read.toBudget(), budget);
  });

  test('a deleted budget keeps its deleted_at', () {
    final deleted = budget.withDeletedAt(_edited);
    final map = BudgetDto.fromBudget(deleted, stamp: _stamp()).toMap();
    expect(map['deleted_at'], _edited);
    expect(_ok(BudgetDto.fromMap(map)).toBudget(), deleted);
  });

  test('refuses a missing or wrong field and a label that is no period', () {
    final map = BudgetDto.fromBudget(budget, stamp: _stamp()).toMap();
    for (final broken in [
      {...map, 'amount': '5'},
      {...map, 'amount': null},
      {...map, 'amount': 1.5},
      {...map, 'amount': 0},
      {...map, 'amount': -100},
      {...map, 'currency': null},
      {...map, 'category_id': null},
      {...map, 'category_id': 3},
      {...map, 'period_label': null},
      {...map, 'period_label': '2026-13'},
      {...map, 'period_label': 'soon'},
      {...map, 'id': null},
      {...map}..remove(LedgerFields.writeId),
    ]) {
      expect(
        BudgetDto.fromMap(broken),
        const Err<BudgetDto, Failure>(InvalidDataFailure()),
        reason: '$broken',
      );
    }
  });
}
