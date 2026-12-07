import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/recurring_rule_dto.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../../support/ledger_fixtures.dart';

final DateTime _edited = DateTime.utc(2026, 12, 7, 4, 5, 6, 7);

WriteStamp _stamp({WriteOp op = WriteOp.create}) =>
    WriteStamp(writeOp: op, writeId: 'w1', editedAt: _edited, updatedBy: 'u1');

T _ok<T>(Result<T, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  final tuition = recurringRule(
    'R',
    note: 'học phí',
    tags: ['trường'],
    interval: 2,
    unit: RecurrenceUnit.week,
    startOn: CalendarDay(2026, 1, 5),
    showMode: RecurrenceShowMode.fromPeriodStart,
    effectiveFrom: CalendarDay(2026, 12, 7),
    version: 3,
  );
  final withdraw = recurringRule(
    'W',
    kind: TransactionKind.transfer,
    accountId: 'bank',
    toAccountId: 'wallet',
  );

  test('writes every field, created_by and created_at only when known', () {
    final created = RecurringRuleDto.fromRule(
      tuition,
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: _edited,
    ).toMap();
    expect(created, {
      'id': 'R',
      'kind': 'expense',
      'amount': 2000000,
      'currency': 'VND',
      'account_id': 'wallet',
      'to_account_id': null,
      'category_id': 'food',
      'note': 'học phí',
      'tags': ['trường'],
      'interval': 2,
      'unit': 'week',
      'start_on': '2026-01-05',
      'show_mode': 'from_period_start',
      'effective_from': '2026-12-07',
      'version': 3,
      'deleted_at': null,
      'created_by': 'u1',
      'created_at': _edited,
      ..._stamp().toMap(),
    });
    final updated = RecurringRuleDto.fromRule(
      tuition,
      stamp: _stamp(op: WriteOp.update),
    ).toMap();
    expect(updated.containsKey('created_by'), isFalse);
    expect(updated.containsKey('created_at'), isFalse);
  });

  test('reads back what it writes, every kind, and keeps unknown fields', () {
    for (final rule in [tuition, withdraw]) {
      final map = {
        ...RecurringRuleDto.fromRule(
          rule,
          stamp: _stamp(),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
        'future_field': 'kept',
      };
      final read = _ok(RecurringRuleDto.fromMap(map));
      expect(read.extra, {'future_field': 'kept'});
      expect(read.toMap(), map);
      expect(read.toRule(), rule);
    }
  });

  test('a missing note or tags reads as none', () {
    final map = RecurringRuleDto.fromRule(tuition, stamp: _stamp()).toMap()
      ..remove('note')
      ..remove('tags');
    final read = _ok(RecurringRuleDto.fromMap(map)).toRule();
    expect(read.note, '');
    expect(read.tags, isEmpty);
  });

  test('refuses a missing or wrong field, an unknown kind, unit or show '
      'mode, and a day that is not a day', () {
    final map = RecurringRuleDto.fromRule(tuition, stamp: _stamp()).toMap();
    for (final broken in [
      {...map, 'kind': 'loan'},
      {...map, 'unit': 'decade'},
      {...map, 'show_mode': 'never'},
      {...map, 'amount': '2000000'},
      {...map, 'amount': null},
      {...map, 'currency': null},
      {...map, 'account_id': null},
      {...map, 'interval': '2'},
      {...map, 'interval': null},
      {...map, 'version': null},
      {...map, 'start_on': '2026-02-30'},
      {...map, 'start_on': '5/1/2026'},
      {...map, 'start_on': null},
      {...map, 'effective_from': 'today'},
      {...map, 'tags': 'trường'},
      {...map, 'id': null},
      {...map}..remove(LedgerFields.writeId),
    ]) {
      expect(
        RecurringRuleDto.fromMap(broken),
        const Err<RecurringRuleDto, Failure>(InvalidDataFailure()),
        reason: '$broken',
      );
    }
  });
}
