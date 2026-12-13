import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/account_group_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/category_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/history_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transfer_side_dto.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../../support/ledger_fixtures.dart';

final DateTime _edited = DateTime.utc(2026, 11, 30, 4, 5, 6, 7);
final DateTime _server = DateTime.utc(2026, 11, 30, 4, 5, 7);

WriteStamp _stamp({WriteOp op = WriteOp.create, DateTime? serverUpdatedAt}) =>
    WriteStamp(
      writeOp: op,
      writeId: 'w1',
      editedAt: _edited,
      updatedBy: 'u1',
      serverUpdatedAt: serverUpdatedAt,
    );

/// The value of [result], failing the test on an [Err].
T _ok<T>(Result<T, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  group('WriteStamp', () {
    test('writes every protocol field, the server time as a placeholder', () {
      expect(_stamp().toMap(), {
        'write_op': 'create',
        'write_id': 'w1',
        'edited_at': _edited,
        'updated_by': 'u1',
        'schema_version': ledgerSchemaVersion,
        'server_updated_at': serverTime,
      });
      expect(ledgerSchemaVersion, 1);
    });

    test('reads a stored stamp, a pending server time as null', () {
      final stored = _ok(
        WriteStamp.fromMap(
          _stamp(op: WriteOp.update, serverUpdatedAt: _server).toMap(),
        ),
      );
      expect(stored.writeOp, WriteOp.update);
      expect(stored.serverUpdatedAt, _server);
      final pending = _ok(
        WriteStamp.fromMap({..._stamp().toMap(), 'server_updated_at': null}),
      );
      expect(pending.serverUpdatedAt, isNull);
    });

    test('refuses an unknown write_op or a missing field', () {
      expect(
        WriteStamp.fromMap({..._stamp().toMap(), 'write_op': 'merge'}),
        const Err<WriteStamp, Failure>(InvalidDataFailure()),
      );
      expect(
        WriteStamp.fromMap(_stamp().toMap()..remove('edited_at')),
        const Err<WriteStamp, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('WriteOp', () {
    test('reads back every wire name', () {
      for (final op in WriteOp.values) {
        expect(WriteOp.fromWire(op.wireName), op);
      }
      expect(WriteOp.moveOut.wireName, 'move_out');
      expect(WriteOp.moveIn.wireName, 'move_in');
      expect(WriteOp.fromWire('merge'), isNull);
    });
  });

  group('TransactionDto', () {
    final expenseDto = TransactionDto.fromTransaction(
      expense('t1', amount: vnd(-50000), tags: const ['lunch']),
      accountId: 'A',
      toAccountId: null,
      stamp: _stamp(),
    );

    test('writes the fields of an expense, unused ones as null', () {
      expect(expenseDto.toMap(), {
        'id': 't1',
        'kind': 'expense',
        'amount': -50000,
        'currency': 'VND',
        'occurred_on': '2026-11-30',
        'occurred_at': fixedMoment,
        'account_id': 'A',
        'to_account_id': null,
        'category_id': 'food',
        'note': '',
        'tags': ['lunch'],
        'origin': 'normal',
        'fx_to_main': null,
        'fee_of': null,
        'to_amount': null,
        'to_currency': null,
        'to_fx_to_main': null,
        'rule_id': null,
        'rule_version': null,
        'generated_by': null,
        'import_batch_id': null,
        'proposal_id': null,
        'event_id': null,
        'deleted_at': null,
        'created_by': 'u1',
        'created_at': fixedMoment,
        ..._stamp().toMap(),
      });
    });

    test('a transaction from a recurring rule writes and reads back its '
        'rule fields, of every kind (Story 8.2)', () {
      for (final kind in TransactionKind.values) {
        final transaction = switch (kind) {
          TransactionKind.income => income(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.recurring,
          ),
          TransactionKind.expense => expense(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.recurring,
          ),
          TransactionKind.transfer => transfer(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.recurring,
          ),
        }.copyWith(ruleId: 'r1', ruleVersion: 4, generatedBy: 'u2');
        final dto = TransactionDto.fromTransaction(
          transaction,
          accountId: 'A',
          toAccountId: kind == TransactionKind.transfer ? 'B' : null,
          stamp: _stamp(),
        );
        final map = dto.toMap();
        expect(map['origin'], 'recurring');
        expect(map['rule_id'], 'r1');
        expect(map['rule_version'], 4);
        expect(map['generated_by'], 'u2');
        final read = _ok(TransactionDto.fromMap(map));
        expect(read.extra, isEmpty, reason: 'the fields are known');
        final back = _ok(read.toTransaction(AccountRef.owned));
        expect(back.origin, TransactionOrigin.recurring);
        final (ruleId, ruleVersion, generatedBy) = switch (back) {
          Income(:final ruleId, :final ruleVersion, :final generatedBy) ||
          Expense(:final ruleId, :final ruleVersion, :final generatedBy) ||
          Transfer(
            :final ruleId,
            :final ruleVersion,
            :final generatedBy,
          ) => (ruleId, ruleVersion, generatedBy),
        };
        expect((ruleId, ruleVersion, generatedBy), ('r1', 4, 'u2'));
      }
    });

    test('writes and reads the import batch of an imported transaction', () {
      for (final kind in TransactionKind.values) {
        final transaction = switch (kind) {
          TransactionKind.income => income(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.import,
          ),
          TransactionKind.expense => expense(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.import,
          ),
          TransactionKind.transfer => transfer(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.import,
          ),
        }.copyWith(importBatchId: 'batch-1');
        final map = TransactionDto.fromTransaction(
          transaction,
          accountId: 'A',
          toAccountId: kind == TransactionKind.transfer ? 'B' : null,
          stamp: _stamp(),
        ).toMap();
        expect(map['origin'], 'import');
        expect(map['import_batch_id'], 'batch-1');
        final read = _ok(TransactionDto.fromMap(map));
        expect(read.extra, isEmpty, reason: 'the field is known');
        final back = _ok(read.toTransaction(AccountRef.owned));
        expect(back.importBatchId, 'batch-1');
      }
      expect(
        _ok(
          TransactionDto.fromMap(
            {...expenseDto.toMap()}..remove('import_batch_id'),
          ),
        ).importBatchId,
        isNull,
      );
      expect(
        TransactionDto.fromMap({...expenseDto.toMap(), 'import_batch_id': 7}),
        isA<Err<TransactionDto, Failure>>(),
      );
    });

    test('an AI transaction keeps its origin and proposal_id (Story 14.4)', () {
      for (final kind in TransactionKind.values) {
        final transaction = switch (kind) {
          TransactionKind.income => income(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.ai,
          ),
          TransactionKind.expense => expense(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.ai,
          ),
          TransactionKind.transfer => transfer(
            't',
            amount: vnd(5),
            origin: TransactionOrigin.ai,
          ),
        }.copyWith(proposalId: 'p-1');
        final map = TransactionDto.fromTransaction(
          transaction,
          accountId: 'A',
          toAccountId: kind == TransactionKind.transfer ? 'B' : null,
          stamp: _stamp(),
        ).toMap();
        expect(map['origin'], 'ai');
        expect(map['proposal_id'], 'p-1');
        final read = _ok(TransactionDto.fromMap(map));
        expect(read.extra, isEmpty, reason: 'the field is known');
        final back = _ok(read.toTransaction(AccountRef.owned));
        expect(back.origin, TransactionOrigin.ai);
        expect(back.proposalId, 'p-1');
      }
      expect(
        TransactionDto.fromMap({...expenseDto.toMap(), 'proposal_id': 7}),
        isA<Err<TransactionDto, Failure>>(),
      );
    });

    test('a document without rule fields reads them as null; a wrong type is '
        'refused', () {
      final map = {...expenseDto.toMap()}
        ..remove('rule_id')
        ..remove('rule_version')
        ..remove('generated_by');
      final read = _ok(TransactionDto.fromMap(map));
      expect(read.ruleId, isNull);
      expect(read.ruleVersion, isNull);
      expect(read.generatedBy, isNull);
      expect(
        TransactionDto.fromMap({...map, 'rule_version': '2'}),
        isA<Err<TransactionDto, Failure>>(),
      );
      expect(
        TransactionDto.fromMap({...map, 'rule_id': 5}),
        isA<Err<TransactionDto, Failure>>(),
      );
    });

    test('writes a transfer with the stored (aliased) sides', () {
      final dto = TransactionDto.fromTransaction(
        transfer('t2', amount: vnd(100), toAmount: usd(4), toFxToMain: '25000'),
        accountId: 'pf:m1',
        toAccountId: 'B',
        stamp: _stamp(),
      );
      final map = dto.toMap();
      expect(map['kind'], 'transfer');
      expect(map['account_id'], 'pf:m1');
      expect(map['to_account_id'], 'B');
      expect(map['category_id'], isNull);
      expect(map['to_amount'], 4);
      expect(map['to_currency'], 'USD');
      expect(map['to_fx_to_main'], '25000');
    });

    test('the content has no protocol field', () {
      final content = expenseDto.content();
      for (final key in LedgerFields.protocol) {
        expect(content.containsKey(key), isFalse, reason: key);
      }
      expect(content['created_by'], 'u1');
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {
        ...expenseDto.toMap(),
        'server_updated_at': _server,
        'future_field': {'a': 1},
      };
      final read = _ok(TransactionDto.fromMap(map));
      expect(read.extra, {
        'future_field': {'a': 1},
      });
      expect(read.toMap(), map);
      expect(read.stamp.serverUpdatedAt, _server);
      expect(
        _ok(TransactionDto.fromMap(expenseDto.toMap())).toMap(),
        expenseDto.toMap(),
      );
    });

    test('writes initial_fx_to_main and reads a missing one as null '
        '(Story 7.8)', () {
      final dollars = account(
        'U',
        initialBalance: usd(5000),
        initialFxToMain: '25000.5',
      );
      final map = AccountDto.fromAccount(dollars, stamp: _stamp()).toMap();
      expect(map['initial_fx_to_main'], '25000.5');
      expect(
        _ok(AccountDto.fromMap(map)).toAccount(dollars.visibility),
        dollars,
      );
      final old = {...map}..remove('initial_fx_to_main');
      expect(_ok(AccountDto.fromMap(old)).initialFxToMain, isNull);
    });

    test('refuses a missing or wrong field', () {
      final map = expenseDto.toMap();
      for (final broken in [
        {...map, 'kind': 'gift'},
        {...map, 'amount': '5'},
        {...map, 'occurred_on': '2026-02-30'},
        {
          ...map,
          'tags': [1],
        },
        {...map, 'origin': 'magic'},
        {...map, 'occurred_at': '2026-11-30'},
        {...map}..remove('account_id'),
        {...map}..remove('write_id'),
      ]) {
        expect(
          TransactionDto.fromMap(broken),
          const Err<TransactionDto, Failure>(InvalidDataFailure()),
        );
      }
    });
  });

  group('AccountDto', () {
    final fund = account(
      'F',
      type: AccountType.fund,
      initialBalance: usd(150),
      visibility: const AccountVisibility.private('m1'),
      hidden: true,
    );

    test('writes created_by and created_at only when known', () {
      final created = AccountDto.fromAccount(
        fund,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap();
      expect(created, {
        'id': 'F',
        'name': 'Account F',
        'type': 'fund',
        'initial_balance': 150,
        'currency': 'USD',
        'group_id': null,
        'linked_account_id': null,
        'paying_account_id': null,
        'statement_day': null,
        'due_day': null,
        'include_in_total': true,
        'transfer_as_expense': false,
        'initial_fx_to_main': null,
        'hidden': true,
        'sort_order': 0,
        'deleted_at': null,
        'created_by': 'u1',
        'created_at': _edited,
        ..._stamp().toMap(),
      });
      final updated = AccountDto.fromAccount(
        fund,
        stamp: _stamp(op: WriteOp.update),
      ).toMap();
      expect(updated.containsKey('created_by'), isFalse);
      expect(updated.containsKey('created_at'), isFalse);
      expect(updated.containsKey('visibility'), isFalse);
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {
        ...AccountDto.fromAccount(
          fund,
          stamp: _stamp(),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
        'color': 'teal',
      };
      final read = _ok(AccountDto.fromMap(map));
      expect(read.extra, {'color': 'teal'});
      expect(read.toMap(), map);
    });

    test('writes transfer_as_expense and reads a missing one as false '
        '(Story 7.7)', () {
      final insurance = account(
        'I',
        type: AccountType.insurance,
        transferAsExpense: true,
      );
      final map = AccountDto.fromAccount(insurance, stamp: _stamp()).toMap();
      expect(map['transfer_as_expense'], isTrue);
      expect(
        _ok(AccountDto.fromMap(map)).toAccount(insurance.visibility),
        insurance,
      );
      final old = {...map}..remove('transfer_as_expense');
      expect(_ok(AccountDto.fromMap(old)).transferAsExpense, isFalse);
    });

    test('refuses a missing or wrong field', () {
      final map = AccountDto.fromAccount(fund, stamp: _stamp()).toMap();
      for (final broken in [
        {...map, 'type': 'platinum'},
        {...map, 'hidden': 'no'},
        {...map, 'sort_order': 'first'},
        {...map}..remove('name'),
      ]) {
        expect(
          AccountDto.fromMap(broken),
          const Err<AccountDto, Failure>(InvalidDataFailure()),
        );
      }
    });

    test('writes sort_order and reads a missing one as 0 (Story 3.4)', () {
      final ordered = fund.copyWith(sortOrder: 7, groupId: 'g1');
      final map = AccountDto.fromAccount(ordered, stamp: _stamp()).toMap();
      expect(map['sort_order'], 7);
      expect(map['group_id'], 'g1');
      expect(_ok(AccountDto.fromMap(map)).toAccount(fund.visibility), ordered);
      final old = {...map}..remove('sort_order');
      expect(_ok(AccountDto.fromMap(old)).sortOrder, 0);
    });
  });

  group('AccountGroupDto (Story 3.4)', () {
    final group = accountGroup(
      'G',
      name: 'Ngân hàng',
      sortOrder: 2,
      defaultForType: AccountType.bank,
    );

    test('writes created_by and created_at only when known', () {
      final created = AccountGroupDto.fromGroup(
        group,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap();
      expect(created, {
        'id': 'G',
        'name': 'Ngân hàng',
        'sort_order': 2,
        'default_for_type': 'bank',
        'deleted_at': null,
        'created_by': 'u1',
        'created_at': _edited,
        ..._stamp().toMap(),
      });
      final updated = AccountGroupDto.fromGroup(
        group,
        stamp: _stamp(op: WriteOp.update),
      ).toMap();
      expect(updated.containsKey('created_by'), isFalse);
      expect(updated.containsKey('created_at'), isFalse);
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {
        ...AccountGroupDto.fromGroup(
          group,
          stamp: _stamp(),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
        'icon': 'bank',
      };
      final read = _ok(AccountGroupDto.fromMap(map));
      expect(read.extra, {'icon': 'bank'});
      expect(read.toMap(), map);
      expect(read.toGroup(), group);
    });

    test(
      'a missing sort_order reads as 0, a missing or unknown type as none',
      () {
        final map = AccountGroupDto.fromGroup(group, stamp: _stamp()).toMap();
        final old = {...map}
          ..remove('sort_order')
          ..remove('default_for_type');
        final read = _ok(AccountGroupDto.fromMap(old));
        expect(read.sortOrder, 0);
        expect(read.toGroup().defaultForType, isNull);
        final unknown = _ok(
          AccountGroupDto.fromMap({...map, 'default_for_type': 'crypto'}),
        );
        expect(unknown.toGroup().defaultForType, isNull);
        // Written back as stored.
        expect(unknown.toMap()['default_for_type'], 'crypto');
      },
    );

    test('refuses a missing or wrong field', () {
      final map = AccountGroupDto.fromGroup(group, stamp: _stamp()).toMap();
      for (final broken in [
        {...map, 'sort_order': 'first'},
        {...map, 'name': 3},
        {...map}..remove('name'),
        {...map}..remove('write_id'),
      ]) {
        expect(
          AccountGroupDto.fromMap(broken),
          const Err<AccountGroupDto, Failure>(InvalidDataFailure()),
        );
      }
    });
  });

  group('CategoryDto (Story 3.6)', () {
    final market = category(
      'M',
      name: 'Đi chợ',
      parentId: 'F',
      sortOrder: 2,
      hidden: true,
    );

    test('writes created_by and created_at only when known', () {
      final created = CategoryDto.fromCategory(
        market,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap();
      expect(created, {
        'id': 'M',
        'name': 'Đi chợ',
        'kind': 'expense',
        'parent_id': 'F',
        'sort_order': 2,
        'hidden': true,
        'icon': null,
        'replaced_by': null,
        'deleted_at': null,
        'created_by': 'u1',
        'created_at': _edited,
        ..._stamp().toMap(),
      });
      final updated = CategoryDto.fromCategory(
        market,
        stamp: _stamp(op: WriteOp.update),
      ).toMap();
      expect(updated.containsKey('created_by'), isFalse);
      expect(updated.containsKey('created_at'), isFalse);
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {
        ...CategoryDto.fromCategory(
          market,
          stamp: _stamp(),
          createdBy: 'u1',
          createdAt: _edited,
        ).toMap(),
        'color': 'red',
      };
      final read = _ok(CategoryDto.fromMap(map));
      expect(read.extra, {'color': 'red'});
      expect(read.toMap(), map);
      expect(read.toCategory(), market);
      final income = category('S', kind: CategoryKind.income);
      expect(
        _ok(
          CategoryDto.fromMap(
            CategoryDto.fromCategory(income, stamp: _stamp()).toMap(),
          ),
        ).toCategory(),
        income,
      );
    });

    test('a missing sort_order reads as 0, hidden as false, parent_id as '
        'none', () {
      final map = CategoryDto.fromCategory(market, stamp: _stamp()).toMap();
      final old = {...map}
        ..remove('sort_order')
        ..remove('hidden')
        ..remove('parent_id');
      final read = _ok(CategoryDto.fromMap(old)).toCategory();
      expect(read.sortOrder, 0);
      expect(read.hidden, isFalse);
      expect(read.parentId, isNull);
    });

    test('replaced_by round-trips (Story 3.18); a missing one reads as '
        'none', () {
      final gone = category('G', deletedAt: _edited, replacedBy: 'R');
      final map = CategoryDto.fromCategory(gone, stamp: _stamp()).toMap();
      expect(map['replaced_by'], 'R');
      expect(_ok(CategoryDto.fromMap(map)).toCategory(), gone);
      expect(_ok(CategoryDto.fromMap(map)).extra, isEmpty);
      final old = {...map}..remove('replaced_by');
      expect(_ok(CategoryDto.fromMap(old)).toCategory().replacedBy, isNull);
    });

    test('the icon round-trips; a missing one reads as none, an unknown key '
        'stays', () {
      final withIcon = market.copyWith(icon: 'fork-knife');
      final map = CategoryDto.fromCategory(withIcon, stamp: _stamp()).toMap();
      expect(map['icon'], 'fork-knife');
      expect(_ok(CategoryDto.fromMap(map)).toCategory(), withIcon);
      final future = {...map, 'icon': 'a-key-from-a-newer-app'};
      expect(
        _ok(CategoryDto.fromMap(future)).toCategory().icon,
        'a-key-from-a-newer-app',
      );
      final old = {...map}..remove('icon');
      expect(_ok(CategoryDto.fromMap(old)).toCategory().icon, isNull);
      expect(
        CategoryDto.fromMap({...map, 'icon': 5}),
        isA<Err<CategoryDto, Failure>>(),
      );
    });

    test('reads the defaults seeded by createHousehold', () {
      // As the Command writes them (Story 3.6): `hidden: false`, the write
      // protocol fields, and `edited_at` at a fixed past time.
      final seeded = {
        'id': 'C',
        'name': 'Ăn uống',
        'kind': 'expense',
        'parent_id': null,
        'sort_order': 0,
        'hidden': false,
        'created_by': 'u1',
        'created_at': _server,
        'edited_at': DateTime.utc(1970),
        'deleted_at': null,
        'write_op': 'create',
        'write_id': 'w-seed',
        'updated_by': 'u1',
        'schema_version': 1,
        'server_updated_at': _server,
      };
      final read = _ok(CategoryDto.fromMap(seeded));
      expect(read.toCategory(), category('C', name: 'Ăn uống'));
      expect(read.extra, isEmpty);
    });

    test('refuses a missing or wrong field and an unknown kind', () {
      final map = CategoryDto.fromCategory(market, stamp: _stamp()).toMap();
      for (final broken in [
        {...map, 'sort_order': 'first'},
        {...map, 'hidden': 'yes'},
        {...map, 'parent_id': 3},
        {...map, 'name': 3},
        {...map, 'kind': 'transfer'},
        {...map}..remove('kind'),
        {...map}..remove('name'),
        {...map}..remove('write_id'),
      ]) {
        expect(
          CategoryDto.fromMap(broken),
          const Err<CategoryDto, Failure>(InvalidDataFailure()),
        );
      }
    });
  });

  group('HistoryDto', () {
    final entry = HistoryDto(
      id: 'h1',
      transactionId: 't1',
      before: const {'note': 'a'},
      after: const {'note': 'b'},
      createdBy: 'u1',
      createdAt: _edited,
      stamp: _stamp(op: WriteOp.update),
    );

    test('writes the entry; write_op is the operation on the transaction', () {
      expect(entry.toMap(), {
        'id': 'h1',
        'transaction_id': 't1',
        'before': {'note': 'a'},
        'after': {'note': 'b'},
        'created_by': 'u1',
        'created_at': _edited,
        ..._stamp(op: WriteOp.update).toMap(),
      });
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {...entry.toMap(), 'rejected_version': true};
      final read = _ok(HistoryDto.fromMap(map));
      expect(read.extra, {'rejected_version': true});
      expect(read.toMap(), map);
    });

    test('writes via only when the change came from an AI (Story 14.4)', () {
      expect(entry.toMap().containsKey('via'), isFalse);
      final viaAi = HistoryDto(
        id: 'h1',
        transactionId: 't1',
        after: const {'note': 'b'},
        via: 'ai',
        createdBy: 'u1',
        createdAt: _edited,
        stamp: _stamp(op: WriteOp.update),
      );
      final map = viaAi.toMap();
      expect(map['via'], 'ai');
      final read = _ok(HistoryDto.fromMap(map));
      expect(read.via, 'ai');
      expect(read.extra, isEmpty, reason: 'the field is known');
      expect(_ok(HistoryDto.fromMap(entry.toMap())).via, isNull);
    });

    test('refuses a missing or wrong field', () {
      expect(
        HistoryDto.fromMap({...entry.toMap(), 'after': 'b'}),
        const Err<HistoryDto, Failure>(InvalidDataFailure()),
      );
      expect(
        HistoryDto.fromMap(entry.toMap()..remove('transaction_id')),
        const Err<HistoryDto, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('TransferSideDto', () {
    final side = TransferSideDto(
      id: 't1',
      side: TransferSide.dest,
      fundId: 'F',
      createdBy: 'u1',
      createdAt: _edited,
      stamp: _stamp(),
    );

    test('writes the side', () {
      expect(side.toMap(), {
        'id': 't1',
        'side': 'dest',
        'fund_id': 'F',
        'created_by': 'u1',
        'created_at': _edited,
        ..._stamp().toMap(),
      });
    });

    test('reads back what it writes and keeps unknown fields', () {
      final map = {...side.toMap(), 'future_field': 400};
      final read = _ok(TransferSideDto.fromMap(map));
      expect(read.extra, {'future_field': 400});
      expect(read.toMap(), map);
    });

    test('what the fund receives: all three to_* fields, or none (Story '
        '6.3)', () {
      final received = {
        ...side.toMap(),
        'to_amount': 2500000,
        'to_currency': 'VND',
        'to_fx_to_main': '1',
      };
      final read = _ok(TransferSideDto.fromMap(received));
      expect(read.receivedAmount, vnd(2500000));
      expect(read.toMap(), received);
      expect(read.toPin().toAmount, vnd(2500000));
      expect(read.toPin().toFxToMain, '1');
      expect(_ok(TransferSideDto.fromMap(side.toMap())).toPin().toAmount, null);
      expect(
        TransferSideDto.fromMap({...side.toMap(), 'to_amount': 2500000}),
        const Err<TransferSideDto, Failure>(InvalidDataFailure()),
      );
      expect(
        TransferSideDto.fromMap({...received, 'to_amount': '2500000'}),
        const Err<TransferSideDto, Failure>(InvalidDataFailure()),
      );
      // Nulls count as none: a repin clears the fields so.
      final cleared = {
        ...side.toMap(),
        'to_amount': null,
        'to_currency': null,
        'to_fx_to_main': null,
      };
      expect(_ok(TransferSideDto.fromMap(cleared)).receivedAmount, null);
      expect(side.repinMap(), cleared);
    });

    test('a pin goes to the DTO and back unchanged', () {
      final pin = TransferSidePin(
        transactionId: 't1',
        side: FundSide.dest,
        fundId: 'F',
        toAmount: vnd(2500000),
        toFxToMain: '1',
        createdBy: 'u1',
        createdAt: _edited,
      );
      final dto = TransferSideDto.fromPin(pin, stamp: _stamp());
      expect(dto.side, TransferSide.dest);
      expect(_ok(TransferSideDto.fromMap(dto.toMap())).toPin(), pin);
    });

    test('refuses a missing or wrong field', () {
      expect(
        TransferSideDto.fromMap({...side.toMap(), 'side': 'middle'}),
        const Err<TransferSideDto, Failure>(InvalidDataFailure()),
      );
      expect(
        TransferSideDto.fromMap(side.toMap()..remove('fund_id')),
        const Err<TransferSideDto, Failure>(InvalidDataFailure()),
      );
    });
  });

  group('reading entities', () {
    final stamp = _stamp(op: WriteOp.update, serverUpdatedAt: _server);
    TransactionDto stored(
      Transaction transaction, {
      String accountId = 'A',
      String? toAccountId,
    }) => _ok(
      TransactionDto.fromMap(
        TransactionDto.fromTransaction(
          transaction,
          accountId: accountId,
          toAccountId: toAccountId,
          stamp: stamp,
        ).toMap(),
      ),
    );

    test('an income and an expense read back, the stamp as edited', () {
      final original = income(
        'i1',
        amount: vnd(-5000),
        note: 'refund',
        tags: const ['x'],
        fxToMain: '1',
      );
      final read = _ok(stored(original).toTransaction(AccountRef.owned));
      expect(read, original.copyWith(editedAt: _edited));
      final paid = expense(
        'e1',
        amount: vnd(3300),
        origin: TransactionOrigin.fee,
        feeOf: 't1',
        deletedAt: _server,
      );
      expect(
        _ok(stored(paid).toTransaction(AccountRef.owned)),
        paid.copyWith(editedAt: _edited),
      );
    });

    test('a transfer resolves both stored sides', () {
      final original = transfer(
        't1',
        amount: usd(1000),
        toAmount: vnd(25000000),
        toFxToMain: '1',
      );
      final read = _ok(
        stored(original, accountId: 'pf:m1', toAccountId: 'B').toTransaction(
          (value) => value == 'pf:m1'
              ? const AccountRef.privateFundOf('m1')
              : AccountRef.owned(value),
        ),
      );
      expect(
        read,
        isA<Transfer>()
            .having((t) => t.from, 'from', const AccountRef.privateFundOf('m1'))
            .having((t) => t.to, 'to', owned('B'))
            .having((t) => t.toAmount, 'toAmount', vnd(25000000))
            .having((t) => t.toFxToMain, 'toFxToMain', '1'),
      );
    });

    test('refuses a kind without the field it needs', () {
      final noCategory = TransactionDto.fromMap({
        ...stored(income('i1', amount: vnd(1))).toMap(),
        'category_id': null,
      });
      expect(
        _ok(noCategory).toTransaction(AccountRef.owned),
        const Err<Transaction, Failure>(InvalidDataFailure()),
      );
      final noDestination = TransactionDto.fromMap({
        ...stored(transfer('t1', amount: vnd(1)), toAccountId: 'B').toMap(),
        'to_account_id': null,
      });
      expect(
        _ok(noDestination).toTransaction(AccountRef.owned),
        const Err<Transaction, Failure>(InvalidDataFailure()),
      );
    });

    test('a credit card keeps its paying account and days', () {
      final card = account(
        'C',
        type: AccountType.creditCard,
        payingAccountId: 'B',
        statementDay: 20,
        dueDay: 5,
      );
      final map = AccountDto.fromAccount(card, stamp: stamp).toMap();
      expect(map['paying_account_id'], 'B');
      expect(map['statement_day'], 20);
      expect(map['due_day'], 5);
      expect(map['type'], 'credit_card');
      final dto = _ok(AccountDto.fromMap(map));
      expect(dto.toAccount(const AccountVisibility.shared()), card);
      // Documents written before Story 7.1 have none of the fields.
      final old = {...map}
        ..remove('paying_account_id')
        ..remove('statement_day')
        ..remove('due_day');
      expect(_ok(AccountDto.fromMap(old)).payingAccountId, isNull);
      expect(
        AccountDto.fromMap({...map, 'statement_day': 'x'}),
        const Err<AccountDto, Failure>(InvalidDataFailure()),
      );
    });

    test('an account reads back with the visibility of its zone', () {
      final original = account(
        'F',
        type: AccountType.debitCard,
        initialBalance: usd(-250),
        linkedAccountId: 'B',
        hidden: true,
        includeInTotal: false,
        deletedAt: _server,
      ).copyWith(groupId: 'g1');
      final dto = _ok(
        AccountDto.fromMap(
          AccountDto.fromAccount(original, stamp: stamp).toMap(),
        ),
      );
      expect(
        dto.toAccount(const AccountVisibility.private('m1')),
        original.copyWith(visibility: const AccountVisibility.private('m1')),
      );
      expect(dto.toAccount(const AccountVisibility.shared()), original);
    });
  });

  test('every transaction kind maps to a DTO kind', () {
    for (final kind in TransactionKind.values) {
      expect(TransactionKind.fromWire(kind.wireName), kind);
    }
  });
}
