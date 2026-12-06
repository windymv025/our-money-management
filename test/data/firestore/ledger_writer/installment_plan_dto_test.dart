import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/installment_plan_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

final DateTime _edited = DateTime.utc(2026, 12, 2, 4, 5, 6, 7);

WriteStamp _stamp({WriteOp op = WriteOp.create}) =>
    WriteStamp(writeOp: op, writeId: 'w1', editedAt: _edited, updatedBy: 'u1');

T _ok<T>(Result<T, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  final plan = InstallmentPlan(
    id: 'P',
    transactionId: 'fridge',
    cardAccountId: 'visa',
    n: 6,
    startCycle: CalendarDay(2027, 3, 20),
    partAmount: const Money(2000000, 'VND'),
  );

  test('writes every field, created_by and created_at only when known', () {
    final created = InstallmentPlanDto.fromPlan(
      plan,
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: _edited,
    ).toMap();
    expect(created, {
      'id': 'P',
      'transaction_id': 'fridge',
      'card_account_id': 'visa',
      'n': 6,
      'start_cycle': '2027-03-20',
      'part_amount': 2000000,
      'currency': 'VND',
      'settle_cycle': null,
      'deleted_at': null,
      'created_by': 'u1',
      'created_at': _edited,
      ..._stamp().toMap(),
    });
    final updated = InstallmentPlanDto.fromPlan(
      plan,
      stamp: _stamp(op: WriteOp.update),
    ).toMap();
    expect(updated.containsKey('created_by'), isFalse);
    expect(updated.containsKey('created_at'), isFalse);
  });

  test('reads back what it writes and keeps unknown fields', () {
    final map = {
      ...InstallmentPlanDto.fromPlan(
        plan,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap(),
      'later_field': 'x',
    };
    final read = _ok(InstallmentPlanDto.fromMap(map));
    expect(read.extra, {'later_field': 'x'});
    expect(read.toMap(), map);
    expect(read.toPlan(), plan);
  });

  test('a deleted plan keeps its deleted_at', () {
    final deleted = plan.withDeletedAt(_edited);
    final map = InstallmentPlanDto.fromPlan(deleted, stamp: _stamp()).toMap();
    expect(map['deleted_at'], _edited);
    expect(_ok(InstallmentPlanDto.fromMap(map)).toPlan(), deleted);
  });

  test('an early settlement is written as settle_cycle and read back', () {
    final settled = plan.withSchedule(
      n: 6,
      partAmount: const Money(2000000, 'VND'),
      settleCycle: CalendarDay(2027, 4, 20),
    );
    final map = InstallmentPlanDto.fromPlan(settled, stamp: _stamp()).toMap();
    expect(map['settle_cycle'], '2027-04-20');
    expect(_ok(InstallmentPlanDto.fromMap(map)).toPlan(), settled);
  });

  test('refuses a missing or wrong field and a start_cycle that is no day', () {
    final map = InstallmentPlanDto.fromPlan(plan, stamp: _stamp()).toMap();
    for (final broken in [
      {...map, 'n': '6'},
      {...map, 'n': null},
      {...map, 'part_amount': 'x'},
      {...map, 'currency': null},
      {...map, 'transaction_id': null},
      {...map, 'card_account_id': 3},
      {...map, 'start_cycle': '2027-02-30'},
      {...map, 'start_cycle': 'soon'},
      {...map, 'settle_cycle': 'soon'},
      {...map, 'settle_cycle': 5},
      {...map, 'id': null},
      {...map}..remove(LedgerFields.writeId),
    ]) {
      expect(
        InstallmentPlanDto.fromMap(broken),
        const Err<InstallmentPlanDto, Failure>(InvalidDataFailure()),
        reason: '$broken',
      );
    }
  });
}
