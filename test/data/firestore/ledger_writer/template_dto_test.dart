import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/template_dto.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../../support/ledger_fixtures.dart';

final DateTime _edited = DateTime.utc(2026, 12, 2, 4, 5, 6, 7);

WriteStamp _stamp({WriteOp op = WriteOp.create}) =>
    WriteStamp(writeOp: op, writeId: 'w1', editedAt: _edited, updatedBy: 'u1');

T _ok<T>(Result<T, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  final coffee = template(
    'T',
    name: 'Cà phê',
    amount: vnd(45000),
    categoryId: 'food',
    note: 'sáng',
    tags: ['quán'],
    sortOrder: 3,
  );
  final market = template('M', name: 'Đi chợ');
  final withdraw = template(
    'W',
    name: 'Rút tiền',
    kind: TransactionKind.transfer,
    accountId: 'bank',
    toAccountId: 'wallet',
    amount: vnd(2000000),
  );

  test('writes every field, created_by and created_at only when known', () {
    final created = TemplateDto.fromTemplate(
      coffee,
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: _edited,
    ).toMap();
    expect(created, {
      'id': 'T',
      'name': 'Cà phê',
      'kind': 'expense',
      'amount': 45000,
      'currency': 'VND',
      'account_id': 'wallet',
      'to_account_id': null,
      'category_id': 'food',
      'note': 'sáng',
      'tags': ['quán'],
      'sort_order': 3,
      'deleted_at': null,
      'created_by': 'u1',
      'created_at': _edited,
      ..._stamp().toMap(),
    });
    final updated = TemplateDto.fromTemplate(
      coffee,
      stamp: _stamp(op: WriteOp.update),
    ).toMap();
    expect(updated.containsKey('created_by'), isFalse);
    expect(updated.containsKey('created_at'), isFalse);
  });

  test('a template without an amount writes both amount and currency as '
      'null, so a merged update clears them', () {
    final map = TemplateDto.fromTemplate(market, stamp: _stamp()).toMap();
    expect(map['amount'], isNull);
    expect(map['currency'], isNull);
    expect(map.containsKey('amount'), isTrue);
    expect(map.containsKey('currency'), isTrue);
  });

  test('reads back what it writes, every kind, and keeps unknown fields', () {
    for (final t in [coffee, market, withdraw]) {
      final map = {
        ...TemplateDto.fromTemplate(
          t,
          stamp: _stamp(),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
        'icon': 'cart',
      };
      final read = _ok(TemplateDto.fromMap(map));
      expect(read.extra, {'icon': 'cart'});
      expect(read.toMap(), map);
      expect(read.toTemplate(), t);
    }
  });

  test('a missing amount, note, tags or sort_order reads as none', () {
    final map = TemplateDto.fromTemplate(coffee, stamp: _stamp()).toMap()
      ..remove('amount')
      ..remove('currency')
      ..remove('note')
      ..remove('tags')
      ..remove('sort_order')
      ..remove('to_account_id');
    final read = _ok(TemplateDto.fromMap(map)).toTemplate();
    expect(read.amount, isNull);
    expect(read.note, '');
    expect(read.tags, isEmpty);
    expect(read.sortOrder, 0);
    expect(read.toAccountId, isNull);
  });

  test('refuses a missing or wrong field, an unknown kind, and an amount '
      'without its currency', () {
    final map = TemplateDto.fromTemplate(coffee, stamp: _stamp()).toMap();
    for (final broken in [
      {...map, 'name': 3},
      {...map, 'kind': 'loan'},
      {...map, 'amount': '45000'},
      {...map, 'currency': null},
      {...map, 'amount': null},
      {...map, 'account_id': null},
      {...map, 'tags': 'quán'},
      {...map, 'sort_order': 'first'},
      {...map, 'id': null},
      {...map}..remove(LedgerFields.writeId),
    ]) {
      expect(
        TemplateDto.fromMap(broken),
        const Err<TemplateDto, Failure>(InvalidDataFailure()),
        reason: '$broken',
      );
    }
  });
}
