import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../../support/ledger_fixtures.dart';

const String _me = 'm1';
const String _other = 'm2';
const String _book = 'households/h1';
const String _zone = 'households/h1/private/m1';

final DateTime _now = DateTime.utc(2026, 11, 30, 5, 6, 7, 8, 9);
final DateTime _nowMs = DateTime.utc(2026, 11, 30, 5, 6, 7, 8);

final LedgerSnapshot _accounts = LedgerSnapshot(
  accounts: [
    account('A'),
    account('B'),
    account('V', type: AccountType.creditCard, statementDay: 20, dueDay: 5),
    account(
      'F',
      type: AccountType.fund,
      visibility: const AccountVisibility.private(_me),
    ),
    account(
      'F2',
      type: AccountType.fund,
      visibility: const AccountVisibility.private(_me),
    ),
    account(
      'G',
      type: AccountType.fund,
      visibility: const AccountVisibility.private(_other),
    ),
  ],
);

LedgerWritePlanner _planner() {
  var count = 0;
  return LedgerWritePlanner(
    householdId: 'h1',
    uid: 'u1',
    membershipId: _me,
    accountLookup: _accounts.account,
    clock: () => _now,
    newWriteId: () => 'w${++count}',
  );
}

List<PlannedBatch> _plan(List<LedgerOperation> operations) =>
    switch (_planner().plan(operations)) {
      Ok(:final value) => value,
      Err(:final error) => fail('expected a plan, got $error'),
    };

Failure? _failureOf(List<LedgerOperation> operations) =>
    switch (_planner().plan(operations)) {
      Ok() => null,
      Err(:final error) => error,
    };

LedgerOperation _create(Transaction transaction) =>
    LedgerOperation(TransactionChange.create(transaction));

LedgerOperation _update(Transaction before, Transaction after) =>
    LedgerOperation(TransactionChange.update(before: before, after: after));

/// A transfer A → B with its fee from A.
LedgerOperation _transferWithFee(String id) => LedgerOperation(
  TransactionChange.create(transfer(id, amount: vnd(1000))),
  companions: [
    TransactionChange.create(
      fee('$id-fee', transferId: id, amount: vnd(10), account: owned('A')),
    ),
  ],
);

PlannedWrite _writeAt(PlannedBatch batch, String path) =>
    batch.writes.singleWhere((write) => write.path == path);

void main() {
  group('input errors write nothing', () {
    test('an account the lookup does not have is not found', () {
      expect(
        _failureOf([
          _create(expense('t1', amount: vnd(5), account: owned('X'))),
        ]),
        const NotFoundFailure(),
      );
      expect(
        _failureOf([_create(transfer('t1', amount: vnd(5), to: owned('X')))]),
        const NotFoundFailure(),
      );
    });

    test("another member's private fund is not the writer's to use", () {
      expect(
        _failureOf([
          _create(expense('t1', amount: vnd(5), account: owned('G'))),
        ]),
        const PermissionDeniedFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.create(
              account('H', visibility: const AccountVisibility.private(_other)),
            ),
          ),
        ]),
        const PermissionDeniedFailure(),
      );
      expect(
        _failureOf([
          _create(
            transfer(
              't1',
              amount: vnd(5),
              from: const AccountRef.privateFundOf(_other),
            ),
          ),
        ]),
        const PermissionDeniedFailure(),
      );
    });

    test("the writer's own fund named by its alias is not valid", () {
      expect(
        _failureOf([
          _create(
            transfer(
              't1',
              amount: vnd(5),
              to: const AccountRef.privateFundOf(_me),
            ),
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('an update may not move zones or change the fund behind pf:', () {
      final shared = expense('t1', amount: vnd(5)) as Expense;
      final mixed =
          transfer('t2', amount: vnd(5), from: owned('F')) as Transfer;
      for (final (before, after) in [
        (shared, shared.copyWith(account: owned('F'))),
        (mixed, mixed.copyWith(from: owned('F2'))),
        (mixed, mixed.copyWith(from: owned('A'), to: owned('F'))),
        (mixed, mixed.copyWith(to: owned('F2'))),
        (
          transfer(
            't3',
            amount: vnd(5),
            to: const AccountRef.privateFundOf(_other),
          ),
          transfer(
            't3',
            amount: vnd(5),
            to: const AccountRef.privateFundOf('m3'),
          ),
        ),
      ]) {
        expect(
          _failureOf([_update(before, after)]),
          const InvalidDataFailure(),
          reason: '$before → $after',
        );
      }
      final fund = account(
        'F',
        type: AccountType.fund,
        visibility: const AccountVisibility.private(_me),
      );
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.update(
              before: fund,
              after: fund.copyWith(
                visibility: const AccountVisibility.shared(),
              ),
            ),
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('repin and move_out are no change a use case asks for, and a '
        'move needs its stored transaction (Story 6.5)', () {
      for (final op in [WriteOp.repin, WriteOp.moveOut, WriteOp.moveIn]) {
        expect(
          _failureOf([
            LedgerOperation(
              TransactionChange(op, after: expense('t1', amount: vnd(5))),
            ),
          ]),
          const InvalidDataFailure(),
        );
        expect(
          _failureOf([LedgerOperation(AccountChange(op, after: account('A')))]),
          const InvalidDataFailure(),
        );
      }
    });

    test('a transaction validateTransaction refuses', () {
      expect(
        _failureOf([_create(expense('t1', amount: vnd(5), categoryId: ' '))]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([_create(transfer('t1', amount: vnd(5), to: owned('A')))]),
        const InvalidDataFailure(),
      );
    });

    test('a companion that is not the fee of its transfer', () {
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.create(transfer('t1', amount: vnd(5))),
            companions: [
              TransactionChange.create(
                fee('f1', transferId: 'other', amount: vnd(1)),
              ),
            ],
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.create(expense('t1', amount: vnd(5))),
            companions: [
              TransactionChange.create(
                fee('f1', transferId: 't1', amount: vnd(1)),
              ),
            ],
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.create(transfer('t1', amount: vnd(5))),
            companions: [AccountChange.create(account('C'))],
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('account companions are only the debit cards of a bank deleted or '
        'restored with it (Story 3.16)', () {
      final bank = account('N');
      final card = account(
        'D',
        type: AccountType.debitCard,
        linkedAccountId: 'N',
      );
      final otherCard = account(
        'E',
        type: AccountType.debitCard,
        linkedAccountId: 'X',
      );
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.delete(bank),
            companions: [AccountChange.delete(otherCard)],
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.delete(bank),
            companions: [AccountChange.restore(card)],
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.delete(bank),
            companions: [AccountChange.delete(account('C'))],
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.create(bank),
            companions: [AccountChange.create(card)],
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('an operation that costs more than 20 lookups', () {
      // 5 for the transfer, 4 for each fee.
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.create(transfer('t1', amount: vnd(5))),
            companions: [
              for (var i = 0; i < 4; i++)
                TransactionChange.create(
                  fee('f$i', transferId: 't1', amount: vnd(1)),
                ),
            ],
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('mismatched IDs or the same document twice', () {
      expect(
        _failureOf([
          _update(expense('t1', amount: vnd(5)), expense('t2', amount: vnd(5))),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          _update(expense('t1', amount: vnd(5)), income('t1', amount: vnd(5))),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          _create(expense('t1', amount: vnd(5))),
          _create(expense('t1', amount: vnd(6))),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('the memory writer writes nothing when one operation fails', () async {
      final server = MemoryLedgerServer();
      final writer = MemoryLedgerWriter(
        server: server,
        householdId: 'h1',
        uid: 'u1',
        membershipId: _me,
        accountLookup: _accounts.account,
      );
      final result = await writer.write([
        _create(expense('t1', amount: vnd(5))),
        _create(expense('t2', amount: vnd(5), account: owned('X'))),
      ]);
      expect(result.isErr, isTrue);
      expect(server.paths, isEmpty);
    });
  });

  group('zone and alias', () {
    test(
      'income and expense: shared account in the book, own fund private',
      () {
        final batch = _plan([
          _create(income('t1', amount: vnd(5))),
          _create(expense('t2', amount: vnd(5), account: owned('F'))),
        ]).single;
        expect(batch.writes.map((w) => w.path), [
          '$_book/transactions/t1',
          '$_zone/transactions/t2',
        ]);
        expect(batch.writes[0].data['account_id'], 'A');
        expect(batch.writes[1].data['account_id'], 'F');
      },
    );

    test('a transfer between the book and an own fund aliases the fund and '
        'adds the transfer side', () {
      final batch = _plan([
        _create(transfer('t1', amount: vnd(5), from: owned('F'))),
        _create(transfer('t2', amount: vnd(5), to: owned('F'))),
      ]).single;
      final out = _writeAt(batch, '$_book/transactions/t1');
      expect(out.data['account_id'], 'pf:$_me');
      expect(out.data['to_account_id'], 'B');
      final into = _writeAt(batch, '$_book/transactions/t2');
      expect(into.data['account_id'], 'A');
      expect(into.data['to_account_id'], 'pf:$_me');
      final outSide = _writeAt(batch, '$_zone/transfer_sides/t1');
      expect(outSide.data['side'], 'source');
      expect(outSide.data['fund_id'], 'F');
      expect(outSide.creates, isTrue);
      expect(_writeAt(batch, '$_zone/transfer_sides/t2').data['side'], 'dest');
    });

    test('a transfer between two own funds stays private with real IDs', () {
      final batch = _plan([
        _create(
          transfer('t1', amount: vnd(5), from: owned('F'), to: owned('F2')),
        ),
      ]).single;
      expect(batch.writes.single.path, '$_zone/transactions/t1');
      expect(batch.writes.single.data['account_id'], 'F');
      expect(batch.writes.single.data['to_account_id'], 'F2');
    });

    test("a transfer into another member's fund uses their alias", () {
      final batch = _plan([
        _create(
          transfer(
            't1',
            amount: vnd(5),
            from: owned('F'),
            to: const AccountRef.privateFundOf(_other),
          ),
        ),
      ]).single;
      final doc = _writeAt(batch, '$_book/transactions/t1');
      expect(doc.data['account_id'], 'pf:$_me');
      expect(doc.data['to_account_id'], 'pf:$_other');
      expect(_writeAt(batch, '$_zone/transfer_sides/t1').data['fund_id'], 'F');
    });

    test('a fee goes to the zone of its own account', () {
      final batch = _plan([
        LedgerOperation(
          TransactionChange.create(
            transfer('t1', amount: vnd(5), from: owned('F')),
          ),
          companions: [
            TransactionChange.create(
              fee('f1', transferId: 't1', amount: vnd(1), account: owned('F')),
            ),
          ],
        ),
      ]).single;
      expect(batch.writes.map((w) => w.path), [
        '$_book/transactions/t1',
        '$_zone/transfer_sides/t1',
        '$_zone/transactions/f1',
      ]);
    });

    test('accounts: shared in the book, own funds private', () {
      final batch = _plan([
        LedgerOperation(AccountChange.create(account('C'))),
        LedgerOperation(
          AccountChange.create(
            account('F3', visibility: const AccountVisibility.private(_me)),
          ),
        ),
      ]).single;
      expect(batch.writes.map((w) => w.path), [
        '$_book/accounts/C',
        '$_zone/accounts/F3',
      ]);
      expect(batch.writes[0].data['created_by'], 'u1');
      expect(batch.writes[0].data['created_at'], _nowMs);
    });
  });

  group('protocol and companions', () {
    test('a bank account deleted or restored with its debit cards: one '
        'batch, the same deleted_at (Story 3.16)', () {
      final bank = account('N');
      final cards = [
        for (final id in ['D', 'E'])
          account(id, type: AccountType.debitCard, linkedAccountId: 'N'),
      ];
      final deleted = _plan([
        LedgerOperation(
          AccountChange.delete(bank),
          companions: [for (final card in cards) AccountChange.delete(card)],
        ),
      ]).single;
      expect(deleted.writes.map((write) => write.path), [
        '$_book/accounts/N',
        '$_book/accounts/D',
        '$_book/accounts/E',
      ]);
      for (final write in deleted.writes) {
        expect(write.merge, isTrue);
        expect(write.data['write_op'], 'delete');
        expect(write.data['deleted_at'], _nowMs);
      }
      final restored = _plan([
        LedgerOperation(
          AccountChange.restore(bank.copyWith(deletedAt: _nowMs)),
          companions: [
            for (final card in cards)
              AccountChange.restore(card.copyWith(deletedAt: _nowMs)),
          ],
        ),
      ]).single;
      for (final write in restored.writes) {
        expect(write.data['write_op'], 'restore');
        expect(write.data['deleted_at'], isNull);
      }
    });

    test('every write of a batch has the same write_id and edited_at', () {
      final batch = _plan([
        _transferWithFee('t1'),
        _create(income('t2', amount: vnd(5))),
      ]).single;
      expect(batch.writeId, 'w1');
      expect(batch.editedAt, _nowMs);
      for (final write in batch.writes) {
        expect(write.data['write_id'], 'w1');
        expect(write.data['edited_at'], _nowMs);
        expect(write.data['updated_by'], 'u1');
        expect(write.data['schema_version'], ledgerSchemaVersion);
        expect(write.data['server_updated_at'], serverTime);
        expect(write.data['write_op'], 'create');
        expect(write.merge, isFalse);
      }
    });

    test('the writer stamps edited_at, updated_by, deleted_at and, on create, '
        'created_by and created_at itself', () {
      final passed =
          expense('t1', amount: vnd(5), deletedAt: DateTime.utc(2020)).copyWith(
            editedAt: DateTime.utc(2020),
            updatedBy: 'someone',
            createdBy: 'someone',
            createdAt: DateTime.utc(2020, 1, 1, 0, 0, 0, 0, 1),
          );
      final batches = _plan([
        _create(passed),
        LedgerOperation(
          TransactionChange.delete(expense('t2', amount: vnd(5))),
        ),
      ]);
      final created = batches.single.changes[0] as TransactionChange;
      expect(created.after.editedAt, _nowMs);
      expect(created.after.updatedBy, 'u1');
      expect(created.after.deletedAt, isNull);
      expect(created.after.createdBy, 'u1');
      expect(created.after.createdAt, _nowMs);
      final data = _writeAt(batches.single, '$_book/transactions/t1').data;
      expect(data['deleted_at'], isNull);
      expect(data['created_by'], 'u1');
      expect(data['created_at'], _nowMs);
      final deleted = batches.single.changes[1] as TransactionChange;
      expect(deleted.after.deletedAt, _nowMs);
    });

    test('an update merges the whole DTO and adds one history entry', () {
      final before = expense('t1', amount: vnd(5));
      final batch = _plan([_update(before, before.copyWith(note: 'lunch'))])
          .single;
      final doc = _writeAt(batch, '$_book/transactions/t1');
      expect(doc.merge, isTrue);
      expect(doc.data['note'], 'lunch');
      expect(doc.data['write_op'], 'update');
      // The server keeps the stored creator and creation time.
      expect(doc.data.containsKey('created_by'), isFalse);
      expect(doc.data.containsKey('created_at'), isFalse);
      final historyId = companionId('t1', 'history:${batch.writeId}');
      final entry = _writeAt(batch, '$_book/history/$historyId');
      expect(entry.creates, isTrue);
      expect(entry.data['id'], historyId);
      expect(entry.data['transaction_id'], 't1');
      expect(entry.data['write_op'], 'update');
      expect((entry.data['before']! as Map)['note'], '');
      expect((entry.data['after']! as Map)['note'], 'lunch');
      expect((entry.data['after']! as Map).containsKey('write_id'), isFalse);
      expect(batch.createsOnly, isFalse);
    });

    test('via goes into the history entry of an update and of a delete only '
        'when given (Story 14.4)', () {
      final before = expense('t1', amount: vnd(5));
      final updated = _plan([
        LedgerOperation(
          TransactionChange.update(
            before: before,
            after: before.copyWith(note: 'ai'),
            via: 'ai',
          ),
        ),
      ]).single;
      final updateEntry = _writeAt(
        updated,
        '$_book/history/${companionId('t1', 'history:${updated.writeId}')}',
      );
      expect(updateEntry.data['via'], 'ai');
      expect((updated.changes.single as TransactionChange).via, 'ai');

      final deleted = _plan([
        LedgerOperation(TransactionChange.delete(before, via: 'ai')),
      ]).single;
      final deleteEntry = _writeAt(
        deleted,
        '$_book/history/${companionId('t1', 'history:${deleted.writeId}')}',
      );
      expect(deleteEntry.data['via'], 'ai');

      final plain = _plan([_update(before, before.copyWith(note: 'x'))]).single;
      final plainEntry = _writeAt(
        plain,
        '$_book/history/${companionId('t1', 'history:${plain.writeId}')}',
      );
      expect(plainEntry.data.containsKey('via'), isFalse);
    });

    test('a fee created by an edit of its transfer gets a create entry with '
        'no before; one created with its transfer gets none', () {
      final before = transfer('t1', amount: vnd(1000));
      final added = fee('t1-fee', transferId: 't1', amount: vnd(10));
      final batch = _plan([
        LedgerOperation(
          TransactionChange.update(
            before: before,
            after: before.copyWith(note: 'phí'),
          ),
          companions: [TransactionChange.create(added)],
        ),
      ]).single;
      final entryId = companionId('t1-fee', 'history:${batch.writeId}');
      final entry = _writeAt(batch, '$_book/history/$entryId');
      expect(entry.data['transaction_id'], 't1-fee');
      expect(entry.data['write_op'], 'create');
      expect(entry.data['before'], isNull);
      expect((entry.data['after']! as Map)['fee_of'], 't1');
      final feeDoc = _writeAt(batch, '$_book/transactions/t1-fee');
      expect(feeDoc.data['write_op'], 'create');
      expect(feeDoc.data['write_id'], entry.data['write_id']);

      final recorded = _plan([_transferWithFee('t2')]).single;
      expect(
        recorded.writes.where((write) => write.path.contains('/history/')),
        isEmpty,
      );
    });

    test('an update keeps the creator of before, whatever after says', () {
      final before = expense('t1', amount: vnd(5));
      final after = before.copyWith(
        note: 'lunch',
        createdBy: 'someone',
        createdAt: DateTime.utc(2020),
      );
      final batch = _plan([_update(before, after)]).single;
      final changed = batch.changes.single as TransactionChange;
      expect(changed.after.createdBy, before.createdBy);
      expect(changed.after.createdAt, before.createdAt);
      final historyId = companionId('t1', 'history:${batch.writeId}');
      final entry = _writeAt(batch, '$_book/history/$historyId');
      expect((entry.data['after']! as Map)['created_by'], before.createdBy);
      expect(
        (entry.data['after']! as Map)['created_at'],
        before.createdAt.toUtc(),
      );
    });

    test('history before and after carry the alias', () {
      final before = transfer('t1', amount: vnd(5), from: owned('F'));
      final batch = _plan([_update(before, before.copyWith(note: 'x'))]).single;
      final historyId = companionId('t1', 'history:${batch.writeId}');
      final entry = _writeAt(batch, '$_book/history/$historyId');
      expect((entry.data['before']! as Map)['account_id'], 'pf:$_me');
      expect((entry.data['after']! as Map)['account_id'], 'pf:$_me');
      expect(
        batch.writes.where((w) => w.path.contains('transfer_sides')),
        isEmpty,
      );
    });

    test('a private transaction keeps its history in the private zone', () {
      final stored = expense('t1', amount: vnd(5), account: owned('F'));
      final batch = _plan([LedgerOperation(TransactionChange.delete(stored))])
          .single;
      final historyId = companionId('t1', 'history:${batch.writeId}');
      expect(batch.writes.map((w) => w.path), [
        '$_zone/transactions/t1',
        '$_zone/history/$historyId',
      ]);
    });

    test('delete and restore merge only deleted_at and the protocol', () {
      final stored = expense('t1', amount: vnd(5));
      final deleted = _plan([LedgerOperation(TransactionChange.delete(stored))])
          .single;
      final deleteWrite = _writeAt(deleted, '$_book/transactions/t1');
      expect(deleteWrite.merge, isTrue);
      expect(deleteWrite.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect(deleteWrite.data['deleted_at'], _nowMs);
      expect(deleteWrite.data['write_op'], 'delete');

      final restored = _plan([
        LedgerOperation(
          TransactionChange.restore(stored.copyWith(deletedAt: _nowMs)),
        ),
        LedgerOperation(AccountChange.restore(account('A'))),
      ]).single;
      final restoreWrite = _writeAt(restored, '$_book/transactions/t1');
      expect(restoreWrite.data['deleted_at'], isNull);
      expect(restoreWrite.data['write_op'], 'restore');
      final accountWrite = _writeAt(restored, '$_book/accounts/A');
      expect(accountWrite.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      // Accounts have no history entries.
      expect(restored.writes, hasLength(3));
    });

    test('an account update leaves created_by and created_at out', () {
      final a = account('A');
      final batch = _plan([
        LedgerOperation(
          AccountChange.update(
            before: a,
            after: a.copyWith(name: 'Ví'),
          ),
        ),
      ]).single;
      final write = batch.writes.single;
      expect(write.merge, isTrue);
      expect(write.data['name'], 'Ví');
      expect(write.data.containsKey('created_by'), isFalse);
      expect(write.data.containsKey('created_at'), isFalse);
    });
  });

  group('account groups (Story 3.4)', () {
    test('a group goes to the shared book, before its account, 3 lookups '
        'each, no history', () {
      final group = accountGroup('G', defaultForType: AccountType.bank);
      final batch = _plan([
        LedgerOperation(AccountGroupChange.create(group)),
        LedgerOperation(AccountChange.create(account('N', groupId: 'G'))),
      ]).single;
      expect(batch.writes.map((write) => write.path), [
        '$_book/account_groups/G',
        '$_book/accounts/N',
      ]);
      expect(batch.lookups, 6);
      final write = batch.writes.first;
      expect(write.merge, isFalse);
      expect(write.data['default_for_type'], 'bank');
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(write.data['write_op'], 'create');
      expect(batch.writes.last.data['group_id'], 'G');
    });

    test('an update merges the DTO without the creator; a group with no '
        'known type leaves the stored type alone', () {
      final group = accountGroup('G', name: 'A');
      final batch = _plan([
        LedgerOperation(
          AccountGroupChange.update(
            before: group,
            after: group.copyWith(name: 'B', sortOrder: 4),
          ),
        ),
      ]).single;
      final write = batch.writes.single;
      expect(write.merge, isTrue);
      expect(write.data['name'], 'B');
      expect(write.data['sort_order'], 4);
      expect(write.data.containsKey('created_by'), isFalse);
      expect(write.data.containsKey('default_for_type'), isFalse);
      final typed = accountGroup('T', defaultForType: AccountType.cash);
      final kept = _plan([
        LedgerOperation(
          AccountGroupChange.update(
            before: typed,
            after: typed.copyWith(name: 'Ví'),
          ),
        ),
      ]).single;
      expect(kept.writes.single.data['default_for_type'], 'cash');
    });

    test('delete and restore change only deleted_at and the protocol', () {
      final group = accountGroup('G');
      final deleted = _plan([LedgerOperation(AccountGroupChange.delete(group))])
          .single;
      final write = deleted.writes.single;
      expect(write.data.keys.toSet(), {'deleted_at', ...LedgerFields.protocol});
      expect(write.data['deleted_at'], _nowMs);
      expect(
        (deleted.changes.single as AccountGroupChange).after.deletedAt,
        _nowMs,
      );
      final restored = _plan([
        LedgerOperation(
          AccountGroupChange.restore(group.copyWith(deletedAt: _nowMs)),
        ),
      ]).single;
      expect(restored.writes.single.data['deleted_at'], isNull);
      expect(restored.writes.single.data['write_op'], 'restore');
    });

    test('mismatched IDs, a missing before, the same group twice or a later '
        'operation are not valid', () {
      final group = accountGroup('G');
      expect(
        _failureOf([
          LedgerOperation(
            AccountGroupChange.update(before: group, after: accountGroup('H')),
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(AccountGroupChange(WriteOp.update, after: group)),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(AccountGroupChange.create(group)),
          LedgerOperation(AccountGroupChange.delete(group)),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(AccountGroupChange(WriteOp.repin, after: group)),
        ]),
        const InvalidDataFailure(),
      );
    });
  });

  group('categories (Story 3.6)', () {
    test('a category goes to the shared book, no history; 3 lookups and 1 '
        'more for a parent on create and update', () {
      final batch = _plan([
        LedgerOperation(
          CategoryChange.create(
            category('C', name: 'Đi chợ', parentId: 'F', sortOrder: 3),
          ),
        ),
      ]).single;
      final write = batch.writes.single;
      expect(write.path, '$_book/categories/C');
      expect(batch.lookups, 4);
      final topLevel = category('T');
      expect(
        _plan([LedgerOperation(CategoryChange.create(topLevel))])
            .single
            .lookups,
        3,
      );
      final child = category('S', parentId: 'F');
      expect(
        _plan([
          LedgerOperation(
            CategoryChange.update(
              before: child,
              after: child.copyWith(name: 'Chợ'),
            ),
          ),
        ]).single.lookups,
        4,
      );
      expect(
        _plan([LedgerOperation(CategoryChange.delete(child))]).single.lookups,
        3,
      );
      expect(
        _plan([
          LedgerOperation(
            CategoryChange.delete(child.copyWith(replacedBy: 'R')),
          ),
        ]).single.lookups,
        4,
        reason: 'a delete that names the category taking over reads it',
      );
      expect(write.merge, isFalse);
      expect(write.data['kind'], 'expense');
      expect(write.data['parent_id'], 'F');
      expect(write.data['sort_order'], 3);
      expect(write.data['hidden'], false);
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(write.data['write_op'], 'create');
    });

    test('an update merges the DTO without the creator', () {
      final before = category('C', name: 'A');
      final batch = _plan([
        LedgerOperation(
          CategoryChange.update(
            before: before,
            after: before.copyWith(hidden: true, sortOrder: 4),
          ),
        ),
      ]).single;
      final write = batch.writes.single;
      expect(write.merge, isTrue);
      expect(write.data['hidden'], true);
      expect(write.data['sort_order'], 4);
      expect(write.data.containsKey('created_by'), isFalse);
      expect(write.data.containsKey('created_at'), isFalse);
    });

    test('delete and restore change only deleted_at and the protocol', () {
      final cat = category('C');
      final deleted = _plan([LedgerOperation(CategoryChange.delete(cat))])
          .single;
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        'replaced_by',
        ...LedgerFields.protocol,
      });
      expect(deleted.writes.single.data['replaced_by'], isNull);
      expect(
        (deleted.changes.single as CategoryChange).after.deletedAt,
        _nowMs,
      );
      final restored = _plan([
        LedgerOperation(
          CategoryChange.restore(
            cat.copyWith(deletedAt: _nowMs, replacedBy: 'R'),
          ),
        ),
      ]).single;
      expect(restored.writes.single.data['deleted_at'], isNull);
      expect(restored.writes.single.data['replaced_by'], isNull);
      expect(
        (restored.changes.single as CategoryChange).after.replacedBy,
        isNull,
      );
    });

    test('a delete carries replaced_by; the subcategories deleted with it '
        'go in the same batch with theirs (Story 3.18)', () {
      final parent = category('P');
      final batch = _plan([
        LedgerOperation(
          CategoryChange.delete(parent.copyWith(replacedBy: 'R')),
          companions: [
            CategoryChange.delete(
              category('K', parentId: 'P').copyWith(replacedBy: 'R'),
            ),
          ],
        ),
      ]).single;
      expect(batch.writes, hasLength(2));
      for (final write in batch.writes) {
        expect(write.data['replaced_by'], 'R');
        expect(write.data['write_op'], 'delete');
      }
      expect(batch.lookups, 8);
      // Not a subcategory of the category, or not the same operation.
      expect(
        _failureOf([
          LedgerOperation(
            CategoryChange.delete(parent),
            companions: [CategoryChange.delete(category('X'))],
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            CategoryChange.delete(parent),
            companions: [CategoryChange.restore(category('K', parentId: 'P'))],
          ),
        ]),
        const InvalidDataFailure(),
      );
      // A restore never sends a receiver.
      final restored = _plan([
        LedgerOperation(
          CategoryChange.restore(category('K', parentId: 'P', replacedBy: 'R')),
        ),
      ]).single;
      expect(restored.writes.single.data['replaced_by'], isNull);
    });

    test('a change of kind, mismatched IDs, a missing before or the same '
        'category twice are not valid', () {
      final cat = category('C');
      for (final operations in [
        [
          LedgerOperation(
            CategoryChange.update(
              before: cat,
              after: cat.copyWith(kind: CategoryKind.income),
            ),
          ),
        ],
        [
          LedgerOperation(
            CategoryChange.update(before: cat, after: category('D')),
          ),
        ],
        [LedgerOperation(CategoryChange(WriteOp.update, after: cat))],
        [
          LedgerOperation(CategoryChange.create(cat)),
          LedgerOperation(CategoryChange.delete(cat)),
        ],
      ]) {
        expect(_failureOf(operations), const InvalidDataFailure());
      }
    });
  });

  group('budgets (Story 10.1)', () {
    final saved = budget('food', '2026-12');

    test('a budget goes to the shared book; create sets the whole document, '
        'update merges, delete changes only deleted_at', () {
      final created = _plan([LedgerOperation(BudgetChange.create(saved))])
          .single;
      final write = created.writes.single;
      expect(write.path, '$_book/budgets/${saved.id}');
      expect(write.merge, isFalse);
      expect(write.data['category_id'], 'food');
      expect(write.data['period_label'], '2026-12');
      expect(write.data['amount'], 5000000);
      expect(write.data['currency'], 'VND');
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(created.lookups, 3);

      final edited = budget('food', '2026-12', amount: vnd(6000000));
      final update = _plan([
        LedgerOperation(BudgetChange.update(before: saved, after: edited)),
      ]).single;
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data['amount'], 6000000);
      expect(update.writes.single.data.containsKey('created_by'), isFalse);

      final deleted = _plan([LedgerOperation(BudgetChange.delete(saved))])
          .single;
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect((deleted.changes.single as BudgetChange).after.deletedAt, _nowMs);
    });

    test(
      'refuses an amount of 0, a bad label, a restore and a changed pair',
      () {
        for (final operations in [
          [
            LedgerOperation(
              BudgetChange.create(budget('food', '2026-12', amount: vnd(0))),
            ),
          ],
          [LedgerOperation(BudgetChange.create(budget('food', '2026-13')))],
          [LedgerOperation(BudgetChange(WriteOp.restore, after: saved))],
          [
            LedgerOperation(
              BudgetChange.update(
                before: saved,
                after: budget('fuel', '2026-12'),
              ),
            ),
          ],
          [LedgerOperation(BudgetChange(WriteOp.update, after: saved))],
        ]) {
          expect(_failureOf(operations), const InvalidDataFailure());
        }
      },
    );
  });

  group('day notes (Story 11.3)', () {
    final saved = dayNote('N', color: 'chart-3');

    test('a note goes to the shared book; create sets the whole document and '
        'the creator, update merges, delete changes only deleted_at', () {
      final created = _plan([LedgerOperation(DayNoteChange.create(saved))])
          .single;
      final write = created.writes.single;
      expect(write.path, '$_book/day_notes/N');
      expect(write.merge, isFalse);
      expect(write.data['occurred_on'], '2026-12-05');
      expect(write.data['text'], 'Sinh nhật mẹ');
      expect(write.data['color'], 'chart-3');
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(created.lookups, 3);
      // The writer stamps the note it hands back.
      final stamped = (created.changes.single as DayNoteChange).after;
      expect(stamped.createdBy, 'u1');
      expect(stamped.editedAt, _nowMs);

      final edited = dayNote('N', text: 'Đổi');
      final update = _plan([
        LedgerOperation(DayNoteChange.update(before: saved, after: edited)),
      ]).single;
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data['text'], 'Đổi');
      expect(update.writes.single.data.containsKey('color'), isTrue);
      expect(update.writes.single.data['color'], isNull);
      expect(update.writes.single.data.containsKey('created_by'), isFalse);

      final deleted = _plan([LedgerOperation(DayNoteChange.delete(saved))])
          .single;
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect((deleted.changes.single as DayNoteChange).after.deletedAt, _nowMs);
    });

    test('refuses a blank text, a bad colour or day, a restore and an update '
        'that changes the ID', () {
      for (final operations in [
        [LedgerOperation(DayNoteChange.create(dayNote('N', text: ' ')))],
        [LedgerOperation(DayNoteChange.create(dayNote('N', color: 'red')))],
        [
          LedgerOperation(
            DayNoteChange.create(dayNote('N', occurredOn: '2026-13-01')),
          ),
        ],
        [LedgerOperation(DayNoteChange(WriteOp.restore, after: saved))],
        [
          LedgerOperation(
            DayNoteChange.update(before: saved, after: dayNote('M')),
          ),
        ],
        [LedgerOperation(DayNoteChange(WriteOp.update, after: saved))],
      ]) {
        expect(_failureOf(operations), const InvalidDataFailure());
      }
    });
  });

  group('events and guests (Story 15.1)', () {
    final saved = event(
      'E',
      budget: vnd(5000000),
      budgetItems: const [
        EventBudgetItem(id: 'b1', label: 'Tiệc', amount: Money(3000000, 'VND')),
      ],
    );
    final guest = eventGuest('G', gift: vnd(1000000));

    test('an event goes to the shared book as one document: create sets the '
        'whole document and the creator, update merges, delete and restore '
        'change only deleted_at', () {
      final created = _plan([LedgerOperation(EventChange.create(saved))])
          .single;
      final write = created.writes.single;
      expect(write.path, '$_book/events/E');
      expect(write.merge, isFalse);
      expect(write.data['name'], 'Đám cưới An');
      expect(write.data['event_type'], 'wedding');
      expect(write.data['starts_on'], '2026-12-20');
      expect(write.data['budget_amount'], 5000000);
      expect(write.data['currency'], 'VND');
      expect(write.data['budget_items'], hasLength(1));
      expect(write.data['status'], 'planned');
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(write.data.containsKey('kind'), isFalse);
      expect(created.lookups, 3);
      final stamped = (created.changes.single as EventChange).after;
      expect(stamped.createdBy, 'u1');
      expect(stamped.editedAt, _nowMs);

      final edited = saved.copyWith(name: 'Đổi tên');
      final update = _plan([
        LedgerOperation(EventChange.update(before: saved, after: edited)),
      ]).single;
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data['name'], 'Đổi tên');
      expect(update.writes.single.data.containsKey('created_by'), isFalse);

      final deleted = _plan([LedgerOperation(EventChange.delete(saved))])
          .single;
      expect(deleted.writes, hasLength(1));
      expect(deleted.writes.single.merge, isTrue);
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect((deleted.changes.single as EventChange).after.deletedAt, _nowMs);

      final restored = _plan([
        LedgerOperation(EventChange.restore(saved.copyWith(deletedAt: _now))),
      ]).single;
      expect(restored.writes, hasLength(1));
      expect(restored.writes.single.data['deleted_at'], isNull);
      expect(restored.writes.single.data['write_op'], 'restore');
      expect((restored.changes.single as EventChange).after.deletedAt, isNull);
    });

    test('an event or a guest refuses a move', () {
      for (final op in [WriteOp.repin, WriteOp.moveOut, WriteOp.moveIn]) {
        expect(
          _failureOf([LedgerOperation(EventChange(op, after: saved))]),
          isA<InvalidDataFailure>(),
        );
        expect(
          _failureOf([LedgerOperation(EventGuestChange(op, after: guest))]),
          isA<InvalidDataFailure>(),
        );
      }
    });

    test('a guest goes to the shared book as one document, like an event', () {
      final created = _plan([LedgerOperation(EventGuestChange.create(guest))])
          .single;
      final write = created.writes.single;
      expect(write.path, '$_book/event_guests/G');
      expect(write.merge, isFalse);
      expect(write.data['event_id'], 'E');
      expect(write.data['gift_amount'], 1000000);
      expect(write.data['currency'], 'VND');
      expect(write.data['created_by'], 'u1');

      final edited = guest.copyWith(companions: 3);
      final update = _plan([
        LedgerOperation(EventGuestChange.update(before: guest, after: edited)),
      ]).single;
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data['companions'], 3);

      for (final change in [
        EventGuestChange.delete(guest),
        EventGuestChange.restore(guest.copyWith(deletedAt: _now)),
      ]) {
        final plan = _plan([LedgerOperation(change)]).single;
        expect(plan.writes, hasLength(1));
        expect(plan.writes.single.data.keys.toSet(), {
          'deleted_at',
          ...LedgerFields.protocol,
        });
      }
    });

    test('deleting an event writes no guest and no transaction', () {
      final plan = _plan([LedgerOperation(EventChange.delete(saved))]).single;
      expect(plan.writes.map((w) => w.path), ['$_book/events/E']);
      expect(plan.changes.single, isA<EventChange>());
    });

    test('an event and a guest are never companions of another change', () {
      final withEvent = LedgerOperation(
        TransactionChange.create(expense('t1', amount: vnd(5))),
        companions: [EventChange.create(saved)],
      );
      final withGuest = LedgerOperation(
        EventChange.create(saved),
        companions: [EventGuestChange.create(guest)],
      );
      expect(_failureOf([withEvent]), const InvalidDataFailure());
      expect(_failureOf([withGuest]), const InvalidDataFailure());
    });

    test('refuses an invalid event or guest, a mismatched update and an '
        'update without before', () {
      for (final operations in [
        [LedgerOperation(EventChange.create(event('E', name: ' ')))],
        [LedgerOperation(EventChange.create(event('E', budget: vnd(-1))))],
        [LedgerOperation(EventChange.update(before: saved, after: event('F')))],
        [LedgerOperation(EventChange(WriteOp.update, after: saved))],
        [LedgerOperation(EventGuestChange.create(eventGuest('G', name: '')))],
        [
          LedgerOperation(
            EventGuestChange.create(eventGuest('G', companions: 100)),
          ),
        ],
        [
          LedgerOperation(
            EventGuestChange.update(before: guest, after: eventGuest('H')),
          ),
        ],
        [LedgerOperation(EventGuestChange(WriteOp.update, after: guest))],
      ]) {
        expect(_failureOf(operations), const InvalidDataFailure());
      }
    });

    test('two changes to one document in one call are refused', () {
      expect(
        _failureOf([
          LedgerOperation(EventChange.create(saved)),
          LedgerOperation(EventChange.delete(saved)),
        ]),
        const InvalidDataFailure(),
      );
    });
  });

  group('event_id on a transaction (Story 15.1)', () {
    test('an income or expense in the shared book writes event_id and keeps '
        'it through an edit, a delete and a restore', () {
      final tx = expense('t1', amount: vnd(5000), eventId: 'E');
      final created = _plan([_create(tx)]).single;
      expect(_writeAt(created, '$_book/transactions/t1').data['event_id'], 'E');

      final edited = tx.copyWith(note: 'đổi');
      final updated = _plan([_update(tx, edited)]).single;
      expect(_writeAt(updated, '$_book/transactions/t1').data['event_id'], 'E');
      final deleted = _plan([LedgerOperation(TransactionChange.delete(tx))])
          .single;
      expect(
        (deleted.changes.single as TransactionChange).after,
        isA<Expense>().having((e) => e.eventId, 'eventId', 'E'),
      );
      final restored = _plan([LedgerOperation(TransactionChange.restore(tx))])
          .single;
      expect(
        (restored.changes.single as TransactionChange).after,
        isA<Expense>().having((e) => e.eventId, 'eventId', 'E'),
      );
    });

    test('an own private fund holds an event_id in the zone', () {
      final tx = income(
        't1',
        amount: vnd(5000),
        account: owned('F'),
        eventId: 'E',
      );
      final created = _plan([_create(tx)]).single;
      expect(_writeAt(created, '$_zone/transactions/t1').data['event_id'], 'E');
    });

    test('the event_id survives a move between the shared book and the '
        'private zone', () {
      final inBook = expense('t1', amount: vnd(5000), eventId: 'E');
      final inZone = expense(
        't1',
        amount: vnd(5000),
        account: owned('F'),
        eventId: 'E',
      );
      final moved = _plan([
        LedgerOperation(
          TransactionChange.move(
            before: inBook,
            after: inZone,
            overTombstone: false,
          ),
        ),
      ]).single;
      expect(_writeAt(moved, '$_zone/transactions/t1').data['event_id'], 'E');
    });

    test('an empty or long event_id is refused', () {
      for (final id in ['', 'x' * 37]) {
        expect(
          _failureOf([_create(expense('t1', amount: vnd(5), eventId: id))]),
          const InvalidDataFailure(),
        );
      }
    });

    test('a fee with an event_id is refused', () {
      final badFee = expense(
        'f1',
        amount: vnd(5),
        feeOf: 't1',
        origin: TransactionOrigin.fee,
        eventId: 'E',
      );
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.create(transfer('t1', amount: vnd(100))),
            companions: [TransactionChange.create(badFee)],
          ),
        ]),
        const InvalidDataFailure(),
      );
    });
  });

  group('receipt photos (Story 11.4)', () {
    final onShared = expense('t1', amount: vnd(5000), account: owned('A'));
    final onFund = expense('t1', amount: vnd(5000), account: owned('F'));

    Attachment fresh(String id, {String transactionId = 't1'}) => Attachment(
      id: id,
      transactionId: transactionId,
      status: AttachmentStatus.pendingUpload,
      editedAt: fixedMoment,
    );

    test('new photos go in the zone of the transaction, in its batch, with '
        'the path of that zone and no extra lookups', () {
      final alone = _plan([_create(onShared)]).single;
      final shared = _plan([
        LedgerOperation(
          TransactionChange.create(onShared),
          companions: [
            AttachmentChange.create(fresh('p1')),
            AttachmentChange.create(fresh('p2')),
          ],
        ),
      ]).single;
      expect(shared.lookups, alone.lookups);
      final write = _writeAt(shared, '$_book/attachments/p1');
      expect(write.merge, isFalse);
      expect(write.data['id'], 'p1');
      expect(write.data['transaction_id'], 't1');
      expect(write.data['status'], 'pending_upload');
      expect(write.data['path'], 'households/h1/attachments/p1.jpg');
      expect(write.data['source_path'], isNull);
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(write.data['write_op'], 'create');
      expect(write.data['write_id'], 'w1');
      _writeAt(shared, '$_book/transactions/t1');
      _writeAt(shared, '$_book/attachments/p2');
      final stamped = shared.changes.whereType<AttachmentChange>().first.after;
      expect(stamped.membershipId, isNull);
      expect(stamped.path, 'households/h1/attachments/p1.jpg');
      expect(stamped.createdBy, 'u1');
      expect(stamped.editedAt, _nowMs);

      final private = _plan([
        LedgerOperation(
          TransactionChange.create(onFund),
          companions: [AttachmentChange.create(fresh('p1'))],
        ),
      ]).single;
      final privateWrite = _writeAt(private, '$_zone/attachments/p1');
      expect(
        privateWrite.data['path'],
        'households/h1/private/m1/attachments/p1.jpg',
      );
      expect(
        private.changes.whereType<AttachmentChange>().single.after.membershipId,
        _me,
      );
    });

    test('a transfer and its fee take photos too, and an edit adds and '
        'removes them', () {
      final batch = _plan([
        LedgerOperation(
          TransactionChange.create(transfer('t1', amount: vnd(1000))),
          companions: [
            TransactionChange.create(
              fee('f1', transferId: 't1', amount: vnd(10), account: owned('A')),
            ),
            AttachmentChange.create(fresh('p1')),
          ],
        ),
      ]).single;
      _writeAt(batch, '$_book/attachments/p1');

      final stored = attachment('old', transactionId: 't1');
      final edited = _plan([
        LedgerOperation(
          TransactionChange.update(
            before: onShared,
            after: onShared.copyWith(note: 'đổi'),
          ),
          companions: [
            AttachmentChange.create(fresh('p1')),
            AttachmentChange.delete(stored),
          ],
        ),
      ]).single;
      expect(_writeAt(edited, '$_book/attachments/p1').merge, isFalse);
      final removal = _writeAt(edited, '$_book/attachments/old');
      expect(removal.merge, isTrue);
      expect(removal.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect(removal.data['deleted_at'], _nowMs);
    });

    test('a move carries the photos: a new pending_move document in the '
        'zone it goes to and the old one deleted where it was', () {
      final old = attachment(
        'old',
        transactionId: 't1',
        status: AttachmentStatus.uploaded,
      );
      final batch = _plan([
        LedgerOperation(
          TransactionChange.move(
            before: onShared,
            after: onFund,
            overTombstone: false,
          ),
          companions: [
            AttachmentChange.create(
              Attachment(
                id: 'new',
                transactionId: 't1',
                status: AttachmentStatus.pendingMove,
                sourcePath: old.path,
                editedAt: fixedMoment,
              ),
            ),
            AttachmentChange.delete(old),
          ],
        ),
      ]).single;
      final created = _writeAt(batch, '$_zone/attachments/new');
      expect(created.data['status'], 'pending_move');
      expect(created.data['source_path'], 'households/h1/attachments/old.jpg');
      expect(
        created.data['path'],
        'households/h1/private/m1/attachments/new.jpg',
      );
      final removed = _writeAt(batch, '$_book/attachments/old');
      expect(removed.merge, isTrue);
      expect(removed.data['deleted_at'], _nowMs);
    });

    test('a photo removed must be of the zone the transaction is in', () {
      final inZone = attachment('old', transactionId: 't1', membershipId: _me);
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.update(before: onShared, after: onShared),
            companions: [AttachmentChange.delete(inZone)],
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('a photo alone: the upload marks it uploaded in its own zone', () {
      final waiting = attachment('p1');
      final uploaded = waiting.copyWith(status: AttachmentStatus.uploaded);
      final batch = _plan([
        LedgerOperation(
          AttachmentChange.update(before: waiting, after: uploaded),
        ),
      ]).single;
      expect(batch.lookups, 3);
      final write = batch.writes.single;
      expect(write.path, '$_book/attachments/p1');
      expect(write.merge, isTrue);
      expect(write.data['status'], 'uploaded');
      expect(write.data['source_path'], isNull);
      expect(write.data.containsKey('created_by'), isFalse);
      expect(write.data['write_op'], 'update');

      final inZone = attachment('p2', membershipId: _me);
      final zoneBatch = _plan([
        LedgerOperation(
          AttachmentChange.update(
            before: inZone,
            after: inZone.copyWith(status: AttachmentStatus.uploaded),
          ),
        ),
      ]).single;
      expect(zoneBatch.writes.single.path, '$_zone/attachments/p2');

      final deleted = _plan([LedgerOperation(AttachmentChange.delete(waiting))])
          .single;
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
    });

    test("another member's zone is not the writer's to use", () {
      final foreign = attachment('p1', membershipId: _other);
      expect(
        _failureOf([
          LedgerOperation(
            AttachmentChange.update(
              before: foreign,
              after: foreign.copyWith(status: AttachmentStatus.uploaded),
            ),
          ),
        ]),
        const PermissionDeniedFailure(),
      );
    });

    test('refuses what the rules would: a restore, a create alone with no '
        'path, a change of transaction or path, a photo of another '
        'transaction, an update or a restore as a companion, a photo with a '
        'delete, and a pending_move without its source', () {
      final waiting = attachment('p1');
      for (final operations in [
        [LedgerOperation(AttachmentChange(WriteOp.restore, after: waiting))],
        [LedgerOperation(AttachmentChange(WriteOp.update, after: waiting))],
        [
          LedgerOperation(
            AttachmentChange.update(
              before: waiting,
              after: attachment('p1', transactionId: 'other'),
            ),
          ),
        ],
        [
          LedgerOperation(
            AttachmentChange.update(
              before: waiting,
              after: waiting.copyWith(path: 'households/h1/attachments/x.jpg'),
            ),
          ),
        ],
        [
          LedgerOperation(
            TransactionChange.create(onShared),
            companions: [
              AttachmentChange.create(fresh('p1', transactionId: 'x')),
            ],
          ),
        ],
        [
          LedgerOperation(
            TransactionChange.create(onShared),
            companions: [
              AttachmentChange.update(
                before: waiting,
                after: waiting.copyWith(status: AttachmentStatus.uploaded),
              ),
            ],
          ),
        ],
        [
          LedgerOperation(
            TransactionChange.create(onShared),
            companions: [AttachmentChange(WriteOp.restore, after: waiting)],
          ),
        ],
        [
          LedgerOperation(
            TransactionChange.delete(onShared),
            companions: [AttachmentChange.create(fresh('p1'))],
          ),
        ],
        [
          LedgerOperation(
            TransactionChange.create(onShared),
            companions: [
              AttachmentChange.create(
                Attachment(
                  id: 'p1',
                  transactionId: 't1',
                  status: AttachmentStatus.pendingMove,
                  editedAt: fixedMoment,
                ),
              ),
            ],
          ),
        ],
        [
          LedgerOperation(
            TransactionChange.create(onShared),
            companions: [
              AttachmentChange.create(fresh('p1')),
              AttachmentChange.create(fresh('p1')),
            ],
          ),
        ],
      ]) {
        expect(_failureOf(operations), const InvalidDataFailure());
      }
    });
  });

  group('installment plans (Story 7.3)', () {
    final plan = InstallmentPlan(
      id: 'P',
      transactionId: 'T',
      cardAccountId: 'V',
      n: 6,
      startCycle: CalendarDay(2027, 3, 20),
      partAmount: vnd(2000000),
    );

    test('a plan goes to the shared book; create sets the whole document, '
        'update merges, delete changes only deleted_at', () {
      final created = _plan([
        LedgerOperation(InstallmentPlanChange.create(plan)),
      ]).single;
      final write = created.writes.single;
      expect(write.path, '$_book/installment_plans/P');
      expect(write.merge, isFalse);
      expect(write.data['card_account_id'], 'V');
      expect(write.data['transaction_id'], 'T');
      expect(write.data['n'], 6);
      expect(write.data['start_cycle'], '2027-03-20');
      expect(write.data['part_amount'], 2000000);
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(created.lookups, 5);

      final update = _plan([
        LedgerOperation(
          InstallmentPlanChange.update(before: plan, after: plan),
        ),
      ]).single;
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data.containsKey('created_by'), isFalse);

      final deleted = _plan([
        LedgerOperation(InstallmentPlanChange.delete(plan)),
      ]).single;
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect(
        (deleted.changes.single as InstallmentPlanChange).after.deletedAt,
        _nowMs,
      );
    });

    test('an expense and its plan are written in one batch, no transaction '
        'per part', () {
      final batches = _plan([
        LedgerOperation(
          TransactionChange.create(
            expense('T', amount: vnd(12000000), account: owned('V')),
          ),
          companions: [InstallmentPlanChange.create(plan)],
        ),
      ]);
      expect(batches, hasLength(1));
      final paths = [for (final write in batches.single.writes) write.path];
      expect(paths, contains('$_book/transactions/T'));
      expect(paths, contains('$_book/installment_plans/P'));
      expect(
        paths.where((path) => path.contains('/transactions/')),
        hasLength(1),
      );
      expect(batches.single.lookups, lessThanOrEqualTo(maxBatchLookups));
      expect(
        batches.single.changes.whereType<InstallmentPlanChange>(),
        hasLength(1),
      );
    });

    test('an existing expense gets, changes or settles a plan: the expense '
        'is written again with the plan in one batch (Story 7.4)', () {
      final stored = expense('T', amount: vnd(12000000), account: owned('V'));
      final settled = plan.withSchedule(
        n: 6,
        partAmount: vnd(2000000),
        settleCycle: CalendarDay(2027, 4, 20),
      );
      for (final change in [
        InstallmentPlanChange.create(plan),
        InstallmentPlanChange.update(before: plan, after: settled),
      ]) {
        final batches = _plan([
          LedgerOperation(
            TransactionChange.update(before: stored, after: stored),
            companions: [change],
          ),
        ]);
        expect(batches, hasLength(1));
        final writes = batches.single.writes;
        expect(
          writes.map((write) => write.path),
          containsAll(['$_book/transactions/T', '$_book/installment_plans/P']),
        );
        expect(
          writes.where((write) => write.path.contains('/history/')),
          hasLength(1),
        );
        expect(batches.single.lookups, lessThanOrEqualTo(maxBatchLookups));
      }
      final withSettle = _plan([
        LedgerOperation(
          TransactionChange.update(before: stored, after: stored),
          companions: [
            InstallmentPlanChange.update(before: plan, after: settled),
          ],
        ),
      ]).single.writes.firstWhere((w) => w.path.contains('installment_plans'));
      expect(withSettle.data['settle_cycle'], '2027-04-20');
    });

    test('an update never repoints a plan at another expense or card '
        '(Story 7.4)', () {
      for (final after in [
        InstallmentPlan(
          id: 'P',
          transactionId: 'OTHER',
          cardAccountId: 'V',
          n: 6,
          startCycle: CalendarDay(2027, 3, 20),
          partAmount: vnd(2000000),
        ),
        InstallmentPlan(
          id: 'P',
          transactionId: 'T',
          cardAccountId: 'V2',
          n: 6,
          startCycle: CalendarDay(2027, 3, 20),
          partAmount: vnd(2000000),
        ),
      ]) {
        expect(
          _failureOf([
            LedgerOperation(
              InstallmentPlanChange.update(before: plan, after: after),
            ),
          ]),
          const InvalidDataFailure(),
        );
      }
    });

    test('a plan for another expense, or a delete beside an update, is '
        'refused (Story 7.4)', () {
      final stored = expense('T', amount: vnd(12000000), account: owned('V'));
      final other = InstallmentPlan(
        id: 'P2',
        transactionId: 'OTHER',
        cardAccountId: 'V',
        n: 6,
        startCycle: CalendarDay(2027, 3, 20),
        partAmount: vnd(2000000),
      );
      for (final change in [
        InstallmentPlanChange.create(other),
        InstallmentPlanChange.delete(plan),
      ]) {
        expect(
          _failureOf([
            LedgerOperation(
              TransactionChange.update(before: stored, after: stored),
              companions: [change],
            ),
          ]),
          const InvalidDataFailure(),
        );
      }
    });

    test('a card the lookup does not have, a private fund and an invalid '
        'plan are refused', () {
      expect(
        _failureOf([
          LedgerOperation(
            InstallmentPlanChange.create(
              InstallmentPlan(
                id: 'P',
                transactionId: 'T',
                cardAccountId: 'Z',
                n: 6,
                startCycle: CalendarDay(2027, 3, 20),
                partAmount: vnd(1),
              ),
            ),
          ),
        ]),
        const NotFoundFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            InstallmentPlanChange.create(
              InstallmentPlan(
                id: 'P',
                transactionId: 'T',
                cardAccountId: 'F',
                n: 6,
                startCycle: CalendarDay(2027, 3, 20),
                partAmount: vnd(1),
              ),
            ),
          ),
        ]),
        const PermissionDeniedFailure(),
      );
      for (final operations in [
        [
          LedgerOperation(
            InstallmentPlanChange.create(
              InstallmentPlan(
                id: 'P',
                transactionId: 'T',
                cardAccountId: 'V',
                n: 1,
                startCycle: CalendarDay(2027, 3, 20),
                partAmount: vnd(1),
              ),
            ),
          ),
        ],
        [LedgerOperation(InstallmentPlanChange(WriteOp.update, after: plan))],
        // The app has no plan restore.
        [
          LedgerOperation(
            InstallmentPlanChange(
              WriteOp.restore,
              after: plan.withDeletedAt(_nowMs),
            ),
          ),
        ],
      ]) {
        expect(_failureOf(operations), const InvalidDataFailure());
      }
    });
  });

  group('templates (Story 3.14)', () {
    test('a template of shared accounts goes to the shared book; each '
        'account costs a lookup on create and update, none on delete', () {
      final expense = template('T', accountId: 'A');
      final batch = _plan([LedgerOperation(TemplateChange.create(expense))])
          .single;
      final write = batch.writes.single;
      expect(write.path, '$_book/templates/T');
      expect(write.merge, isFalse);
      expect(batch.lookups, 4);
      expect(write.data['kind'], 'expense');
      expect(write.data['account_id'], 'A');
      expect(write.data['amount'], isNull);
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);

      final transfer = template(
        'X',
        kind: TransactionKind.transfer,
        accountId: 'A',
        toAccountId: 'B',
      );
      expect(
        _plan([LedgerOperation(TemplateChange.create(transfer))])
            .single
            .lookups,
        5,
      );

      final update = _plan([
        LedgerOperation(
          TemplateChange.update(
            before: expense,
            after: expense.copyWith(name: 'Chợ'),
          ),
        ),
      ]).single;
      expect(update.lookups, 4);
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data.containsKey('created_by'), isFalse);

      final deleted = _plan([LedgerOperation(TemplateChange.delete(expense))])
          .single;
      expect(deleted.lookups, 3);
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect(
        (deleted.changes.single as TemplateChange).after.deletedAt,
        _nowMs,
      );
    });

    test("another member's fund, an unknown account, a change of kind or a "
        'shape that is not valid are refused', () {
      final expense = template('T', accountId: 'A');
      expect(
        _failureOf([
          LedgerOperation(TemplateChange.create(template('T', accountId: 'G'))),
        ]),
        const PermissionDeniedFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            TemplateChange.create(
              template(
                'T',
                kind: TransactionKind.transfer,
                accountId: 'F',
                toAccountId: 'G',
              ),
            ),
          ),
        ]),
        const PermissionDeniedFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(TemplateChange.create(template('T', accountId: 'Z'))),
        ]),
        const NotFoundFailure(),
      );
      for (final operations in [
        [
          LedgerOperation(
            TemplateChange.update(
              before: expense,
              after: expense.copyWith(kind: TransactionKind.income),
            ),
          ),
        ],
        [LedgerOperation(TemplateChange.create(expense.copyWith(name: ' ')))],
        [LedgerOperation(TemplateChange(WriteOp.update, after: expense))],
        // The app has no template restore.
        [
          LedgerOperation(
            TemplateChange(
              WriteOp.restore,
              after: expense.copyWith(deletedAt: _nowMs),
            ),
          ),
        ],
      ]) {
        expect(_failureOf(operations), const InvalidDataFailure());
      }
    });
  });

  group('private templates (Story 6.2)', () {
    test('a template on an own fund goes to the private zone with real IDs; '
        'each account costs 2 lookups', () {
      final expense = template('T', accountId: 'F');
      final batch = _plan([LedgerOperation(TemplateChange.create(expense))])
          .single;
      final write = batch.writes.single;
      expect(write.path, '$_zone/templates/T');
      expect(write.merge, isFalse);
      expect(write.data['account_id'], 'F');
      expect(write.data['created_by'], 'u1');
      expect(batch.lookups, 3 + 2);

      // A transfer from an own fund to a shared account: private, and the
      // shared account is still a real ID.
      final transfer = template(
        'X',
        kind: TransactionKind.transfer,
        accountId: 'F',
        toAccountId: 'A',
      );
      final transferBatch = _plan([
        LedgerOperation(TemplateChange.create(transfer)),
      ]).single;
      expect(transferBatch.writes.single.path, '$_zone/templates/X');
      expect(transferBatch.writes.single.data['account_id'], 'F');
      expect(transferBatch.writes.single.data['to_account_id'], 'A');
      expect(transferBatch.lookups, 3 + 2 * 2);

      // Into an own fund from a shared account: private too.
      final into = template(
        'Y',
        kind: TransactionKind.transfer,
        accountId: 'A',
        toAccountId: 'F2',
      );
      final intoWrite = _plan([LedgerOperation(TemplateChange.create(into))])
          .single
          .writes
          .single;
      expect(intoWrite.path, '$_zone/templates/Y');
      expect(intoWrite.data['account_id'], 'A');
      expect(intoWrite.data['to_account_id'], 'F2');
    });

    test('an update stays in the private zone and counts its checks', () {
      final expense = template('T', accountId: 'F');
      final update = _plan([
        LedgerOperation(
          TemplateChange.update(
            before: expense,
            after: expense.copyWith(accountId: 'F2', name: 'Chợ'),
          ),
        ),
      ]).single;
      expect(update.writes.single.path, '$_zone/templates/T');
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data.containsKey('created_by'), isFalse);
      expect(update.lookups, 3 + 2);
    });

    test('an update that changes the zone is refused', () {
      final shared = template('T', accountId: 'A');
      final private = template('T', accountId: 'F');
      for (final (before, after) in [(shared, private), (private, shared)]) {
        expect(
          _failureOf([
            LedgerOperation(
              TemplateChange.update(before: before, after: after),
            ),
          ]),
          const InvalidDataFailure(),
        );
      }
    });

    test('a delete goes to the zone of the stored template and costs 3', () {
      final private = template(
        'T',
        kind: TransactionKind.transfer,
        accountId: 'A',
        toAccountId: 'F',
      );
      final deleted = _plan([LedgerOperation(TemplateChange.delete(private))])
          .single;
      expect(deleted.writes.single.path, '$_zone/templates/T');
      expect(deleted.writes.single.merge, isTrue);
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect(deleted.lookups, 3);

      // An account the lookup no longer has does not stop a delete: the
      // zone comes from the accounts it still has.
      final unknown = _plan([
        LedgerOperation(TemplateChange.delete(template('U', accountId: 'Z'))),
      ]).single;
      expect(unknown.writes.single.path, '$_book/templates/U');
    });

    test('moving a template is one write: delete in one zone, create in the '
        'other', () {
      final shared = template('T', accountId: 'A', sortOrder: 4);
      final moved = shared.copyWith(id: 'T2', accountId: 'F');
      final batch = _plan([
        LedgerOperation(TemplateChange.delete(shared)),
        LedgerOperation(TemplateChange.create(moved)),
      ]).single;
      expect(batch.writes.map((write) => write.path), [
        '$_book/templates/T',
        '$_zone/templates/T2',
      ]);
      expect(batch.writes.last.data['sort_order'], 4);
      expect(batch.lookups, 3 + (3 + 2));
    });
  });

  group('recurring rules (Story 8.1)', () {
    test('a rule of shared accounts goes to the shared book with its whole '
        'document; each account costs a lookup on create and update, none '
        'on delete', () {
      final rule = recurringRule('R', accountId: 'A');
      final batch = _plan([LedgerOperation(RecurringRuleChange.create(rule))])
          .single;
      final write = batch.writes.single;
      expect(write.path, '$_book/recurring_rules/R');
      expect(write.merge, isFalse);
      expect(batch.lookups, 4);
      expect(write.data['kind'], 'expense');
      expect(write.data['account_id'], 'A');
      expect(write.data['amount'], 2000000);
      expect(write.data['interval'], 1);
      expect(write.data['unit'], 'month');
      expect(write.data['start_on'], '2026-01-05');
      expect(write.data['effective_from'], '2026-01-05');
      expect(write.data['version'], 1);
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(
        (batch.changes.single as RecurringRuleChange).after.createdBy,
        'u1',
        reason: 'the writer stamps the creator',
      );

      final transfer = recurringRule(
        'X',
        kind: TransactionKind.transfer,
        accountId: 'A',
        toAccountId: 'B',
      );
      expect(
        _plan([LedgerOperation(RecurringRuleChange.create(transfer))])
            .single
            .lookups,
        5,
      );

      final update = _plan([
        LedgerOperation(
          RecurringRuleChange.update(
            before: rule,
            after: rule.copyWith(note: 'Điện'),
          ),
        ),
      ]).single;
      expect(update.lookups, 4);
      expect(update.writes.single.merge, isTrue);
      expect(update.writes.single.data.containsKey('created_by'), isFalse);

      final deleted = _plan([LedgerOperation(RecurringRuleChange.delete(rule))])
          .single;
      expect(deleted.lookups, 3);
      expect(deleted.writes.single.data.keys.toSet(), {
        'deleted_at',
        ...LedgerFields.protocol,
      });
      expect(
        (deleted.changes.single as RecurringRuleChange).after.deletedAt,
        _nowMs,
      );
    });

    test('a rule on an own fund goes to the private zone with real IDs; '
        'each account costs 2 lookups', () {
      final rule = recurringRule('R', accountId: 'F');
      final batch = _plan([LedgerOperation(RecurringRuleChange.create(rule))])
          .single;
      expect(batch.writes.single.path, '$_zone/recurring_rules/R');
      expect(batch.writes.single.data['account_id'], 'F');
      expect(batch.lookups, 3 + 2);

      final transfer = recurringRule(
        'X',
        kind: TransactionKind.transfer,
        accountId: 'A',
        toAccountId: 'F',
      );
      final transferBatch = _plan([
        LedgerOperation(RecurringRuleChange.create(transfer)),
      ]).single;
      expect(transferBatch.writes.single.path, '$_zone/recurring_rules/X');
      expect(transferBatch.writes.single.data['to_account_id'], 'F');
      expect(transferBatch.lookups, 3 + 2 * 2);

      final update = _plan([
        LedgerOperation(
          RecurringRuleChange.update(
            before: rule,
            after: rule.copyWith(accountId: 'F2'),
          ),
        ),
      ]).single;
      expect(update.writes.single.path, '$_zone/recurring_rules/R');
      expect(update.writes.single.merge, isTrue);

      final deleted = _plan([LedgerOperation(RecurringRuleChange.delete(rule))])
          .single;
      expect(deleted.writes.single.path, '$_zone/recurring_rules/R');
      expect(deleted.lookups, 3);
    });

    test("another member's fund, an unknown account, a change of kind, an "
        'update over zones or a shape that is not valid are refused', () {
      final rule = recurringRule('R', accountId: 'A');
      expect(
        _failureOf([
          LedgerOperation(
            RecurringRuleChange.create(recurringRule('R', accountId: 'G')),
          ),
        ]),
        const PermissionDeniedFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            RecurringRuleChange.create(recurringRule('R', accountId: 'Z')),
          ),
        ]),
        const NotFoundFailure(),
      );
      for (final operations in [
        [
          LedgerOperation(
            RecurringRuleChange.update(
              before: rule,
              after: rule.copyWith(kind: TransactionKind.income),
            ),
          ),
        ],
        [
          LedgerOperation(
            RecurringRuleChange.update(
              before: rule,
              after: rule.copyWith(accountId: 'F'),
            ),
          ),
        ],
        [
          LedgerOperation(
            RecurringRuleChange.create(rule.copyWith(interval: 0)),
          ),
        ],
        [LedgerOperation(RecurringRuleChange(WriteOp.update, after: rule))],
        // The app has no rule restore.
        [
          LedgerOperation(
            RecurringRuleChange(
              WriteOp.restore,
              after: rule.copyWith(deletedAt: _nowMs),
            ),
          ),
        ],
      ]) {
        expect(_failureOf(operations), const InvalidDataFailure());
      }
    });

    test('moving a rule is one write: delete in one zone, create in the '
        'other', () {
      final shared = recurringRule('R', accountId: 'A');
      final moved = shared.copyWith(id: 'R2', accountId: 'F');
      final batch = _plan([
        LedgerOperation(RecurringRuleChange.delete(shared)),
        LedgerOperation(RecurringRuleChange.create(moved)),
      ]).single;
      expect(batch.writes.map((write) => write.path), [
        '$_book/recurring_rules/R',
        '$_zone/recurring_rules/R2',
      ]);
      expect(batch.lookups, 3 + (3 + 2));
    });
  });

  group('private zone document (Story 6.1)', () {
    const zone = PrivateZone(membershipId: _me, defaultReceivingFundId: 'F');
    final fund = _accounts.account('F')!;

    test('a create sets the whole document at the zone path, with the '
        'protocol fields; it costs 4 with a fund, 3 without', () {
      final batch = _plan([
        const LedgerOperation(PrivateZoneChange.create(zone)),
      ]).single;
      final write = batch.writes.single;
      expect(write.path, _zone);
      expect(write.merge, isFalse);
      expect(write.data, {
        'id': _me,
        'default_receiving_fund_id': 'F',
        'created_by': 'u1',
        'created_at': _nowMs,
        'deleted_at': null,
        'write_op': 'create',
        'write_id': 'w1',
        'edited_at': _nowMs,
        'updated_by': 'u1',
        'schema_version': ledgerSchemaVersion,
        'server_updated_at': serverTime,
      });
      expect(batch.lookups, 4);
      expect(
        _plan([
          const LedgerOperation(
            PrivateZoneChange.create(PrivateZone(membershipId: _me)),
          ),
        ]).single.lookups,
        3,
      );
    });

    test('an update merges the fund and the protocol fields only', () {
      final write = _plan([
        LedgerOperation(
          PrivateZoneChange.update(
            before: zone,
            after: zone.copyWith(defaultReceivingFundId: null),
          ),
        ),
      ]).single.writes.single;
      expect(write.path, _zone);
      expect(write.merge, isTrue);
      expect(write.data.keys.toSet(), {
        'id',
        'default_receiving_fund_id',
        ...LedgerFields.protocol,
      });
      expect(write.data['default_receiving_fund_id'], isNull);
      expect(write.data['write_op'], 'update');
    });

    test('goes with a change of one of the writer funds, in the same batch '
        'and with the same stamp', () {
      final batches = _plan([
        LedgerOperation(
          AccountChange.delete(fund),
          companions: [
            PrivateZoneChange.update(
              before: zone,
              after: zone.copyWith(defaultReceivingFundId: 'F2'),
            ),
          ],
        ),
      ]);
      final batch = batches.single;
      expect(batch.writes.map((write) => write.path), [
        '$_zone/accounts/F',
        _zone,
      ]);
      expect(batch.writes.map((write) => write.data['write_id']).toSet(), {
        'w1',
      });
      expect(batch.lookups, 3 + 4);
      expect(batch.changes.last, isA<PrivateZoneChange>());
    });

    test("another member's zone is refused; it goes only with a private "
        'fund of its own zone, once', () {
      expect(
        _failureOf([
          const LedgerOperation(
            PrivateZoneChange.create(PrivateZone(membershipId: _other)),
          ),
        ]),
        const PermissionDeniedFailure(),
      );
      // With a shared account.
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.create(account('C')),
            companions: const [PrivateZoneChange.create(zone)],
          ),
        ]),
        const InvalidDataFailure(),
      );
      // Twice.
      expect(
        _failureOf([
          LedgerOperation(
            AccountChange.create(fund),
            companions: const [
              PrivateZoneChange.create(zone),
              PrivateZoneChange.update(before: zone, after: zone),
            ],
          ),
        ]),
        const InvalidDataFailure(),
      );
      // With a transaction.
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.create(income('t1', amount: vnd(5))),
            companions: const [PrivateZoneChange.create(zone)],
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('the memory server takes the zone document of the caller only, and '
        'an update changes only the fund', () {
      final server = MemoryLedgerServer(clock: () => _now);
      final create = _plan([
        LedgerOperation(
          AccountChange.create(fund),
          companions: const [PrivateZoneChange.create(zone)],
        ),
      ]).single;
      expect(
        server.apply(create.writes, uid: 'u1', membershipId: _other),
        isFalse,
      );
      expect(server.apply(create.writes, uid: 'u1', membershipId: _me), isTrue);
      expect(server.document(_zone)!['default_receiving_fund_id'], 'F');
      final later = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: _me,
        accountLookup: _accounts.account,
        clock: () => _now.add(const Duration(seconds: 1)),
        newWriteId: () => 'w9',
      );
      final update = switch (later.plan([
        LedgerOperation(
          PrivateZoneChange.update(
            before: zone,
            after: zone.copyWith(defaultReceivingFundId: null),
          ),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      final sneaky = PlannedWrite(
        path: _zone,
        data: {...update.writes.single.data, 'name': 'x'},
        merge: true,
      );
      expect(server.apply([sneaky], uid: 'u1', membershipId: _me), isFalse);
      expect(server.apply(update.writes, uid: 'u1', membershipId: _me), isTrue);
      expect(server.document(_zone)!['default_receiving_fund_id'], isNull);
    });
  });

  group('transfer sides (Story 6.3)', () {
    final pinnedAt = DateTime.utc(2026, 11);
    TransferSidePin pin({
      String fundId = 'F',
      FundSide side = FundSide.dest,
      Money? toAmount,
      String? toFxToMain,
    }) => TransferSidePin(
      transactionId: 't1',
      side: side,
      fundId: fundId,
      toAmount: toAmount,
      toFxToMain: toFxToMain,
      createdBy: 'u0',
      createdAt: pinnedAt,
    );
    const sidePath = '$_zone/transfer_sides/t1';

    test('a pin creates the side in the zone of the writer, stamped by the '
        'writer, at 4 lookups', () {
      final batch = _plan([LedgerOperation(TransferSideChange.create(pin()))])
          .single;
      final write = _writeAt(batch, sidePath);
      expect(write.merge, isFalse);
      expect(write.data['write_op'], 'create');
      expect(write.data['side'], 'dest');
      expect(write.data['fund_id'], 'F');
      expect(write.data['created_by'], 'u1');
      expect(write.data['created_at'], _nowMs);
      expect(write.data.containsKey('to_amount'), isFalse);
      expect(batch.lookups, 4);
      final change = batch.changes.single as TransferSideChange;
      expect(change.after.createdBy, 'u1');
      expect(change.after.createdAt, _nowMs);
    });

    test('a pin of a destination in another currency carries what the fund '
        'receives', () {
      final batch = _plan([
        LedgerOperation(
          TransferSideChange.create(
            pin(toAmount: vnd(250000), toFxToMain: '1'),
          ),
        ),
      ]).single;
      final write = _writeAt(batch, sidePath);
      expect(write.data['write_op'], 'create');
      expect(write.data['to_amount'], 250000);
      expect(write.data['to_currency'], 'VND');
      expect(write.data['to_fx_to_main'], '1');
      final change = batch.changes.single as TransferSideChange;
      expect(change.after.toAmount, vnd(250000));
      expect(change.after.toFxToMain, '1');
    });

    test('a repin merges the new fund and keeps the side, who and when', () {
      final batch = _plan([
        LedgerOperation(
          TransferSideChange.repin(
            before: pin(toAmount: vnd(500), toFxToMain: '1'),
            after: pin(fundId: 'F2'),
          ),
        ),
      ]).single;
      final write = _writeAt(batch, sidePath);
      expect(write.merge, isTrue);
      expect(write.data['write_op'], 'repin');
      expect(write.data['fund_id'], 'F2');
      expect(write.data['side'], 'dest');
      expect(write.data['created_by'], 'u0');
      expect(write.data['created_at'], pinnedAt);
      // The amount of the fund before is cleared.
      expect(write.data, containsPair('to_amount', null));
      expect(write.data, containsPair('to_fx_to_main', null));
      expect(batch.lookups, 4);
      expect(batch.writes, hasLength(1));
    });

    test('the fund must be a private fund of the writer', () {
      expect(
        _failureOf([
          LedgerOperation(TransferSideChange.create(pin(fundId: 'G'))),
        ]),
        const PermissionDeniedFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(TransferSideChange.create(pin(fundId: 'A'))),
        ]),
        const PermissionDeniedFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(TransferSideChange.create(pin(fundId: 'X'))),
        ]),
        const NotFoundFailure(),
      );
    });

    test('refuses a repin of another side, an amount without its rate or '
        'on the source, and a repin of a transaction', () {
      expect(
        _failureOf([
          LedgerOperation(
            TransferSideChange.repin(
              before: pin(),
              after: pin(fundId: 'F2', side: FundSide.source),
            ),
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(TransferSideChange.create(pin(toAmount: vnd(5)))),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            TransferSideChange.create(
              pin(side: FundSide.source, toAmount: vnd(5), toFxToMain: '1'),
            ),
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange(
              WriteOp.repin,
              after: income('t1', amount: vnd(5)),
            ),
          ),
        ]),
        const InvalidDataFailure(),
      );
    });

    test('the memory server takes a create once, then repins only, keeping '
        'the side', () {
      final server = MemoryLedgerServer(clock: () => _now);
      LedgerWritePlanner at(int seconds) => LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: _me,
        accountLookup: _accounts.account,
        clock: () => _now.add(Duration(seconds: seconds)),
        newWriteId: () => 'w$seconds',
      );
      List<PlannedWrite> writesOf(LedgerChange change, int seconds) =>
          switch (at(seconds).plan([LedgerOperation(change)])) {
            Ok(:final value) => value.single.writes,
            Err(:final error) => fail('$error'),
          };
      final create = writesOf(TransferSideChange.create(pin()), 0);
      expect(server.apply(create, uid: 'u1', membershipId: _other), isFalse);
      expect(server.apply(create, uid: 'u1', membershipId: _me), isTrue);
      final stored = server.document(sidePath)!;
      final storedPin = pin().repinned(fundId: 'F');
      final repin = writesOf(
        TransferSideChange.repin(
          before: TransferSidePin(
            transactionId: 't1',
            side: FundSide.dest,
            fundId: 'F',
            createdBy: stored['created_by']! as String,
            createdAt: stored['created_at']! as DateTime,
          ),
          after: storedPin.repinned(fundId: 'F2'),
        ),
        1,
      );
      final otherSide = [
        PlannedWrite(
          path: sidePath,
          data: {...repin.single.data, 'side': 'source'},
          merge: true,
        ),
      ];
      expect(server.apply(otherSide, uid: 'u1', membershipId: _me), isFalse);
      final asUpdate = [
        PlannedWrite(
          path: sidePath,
          data: {...repin.single.data, 'write_op': 'update'},
          merge: true,
        ),
      ];
      expect(server.apply(asUpdate, uid: 'u1', membershipId: _me), isFalse);
      expect(server.apply(repin, uid: 'u1', membershipId: _me), isTrue);
      expect(server.document(sidePath)!['fund_id'], 'F2');
      expect(server.document(sidePath)!['created_at'], _nowMs);
      // The same repin sent again is taken; a create again is not.
      expect(server.apply(repin, uid: 'u1', membershipId: _me), isTrue);
      expect(server.apply(create, uid: 'u1', membershipId: _me), isFalse);
    });
  });

  group('moves between zones (Story 6.5)', () {
    final onShared = expense('t1', amount: vnd(5000), account: owned('A'));
    final onFund = expense('t1', amount: vnd(5000), account: owned('F'));

    LedgerOperation move(
      Transaction before,
      Transaction after, {
      bool overTombstone = false,
      List<LedgerChange> companions = const [],
    }) => LedgerOperation(
      TransactionChange.move(
        before: before,
        after: after,
        overTombstone: overTombstone,
      ),
      companions: companions,
    );

    /// The tombstone of [id] the batch writes in [zonePath].
    Map<String, Object?> tombstoneIn(
      PlannedBatch batch,
      String zonePath,
      String id,
    ) => _writeAt(batch, '$zonePath/transactions/$id').data;

    test('into the private zone: the document created there with the real '
        'fund, a tombstone in the shared book, the entry in the zone with '
        'before', () {
      final batch = _plan([move(onShared, onFund)]).single;
      expect(batch.writes.map((write) => write.path), [
        '$_zone/transactions/t1',
        '$_book/transactions/t1',
        '$_zone/history/${companionId('t1', 'history:w1')}',
      ]);
      expect(batch.writes.every((write) => !write.merge), isTrue);

      final moved = _writeAt(batch, '$_zone/transactions/t1');
      expect(moved.data[LedgerFields.writeOp], 'create');
      expect(moved.data['account_id'], 'F');
      expect(moved.data[LedgerFields.createdBy], onShared.createdBy);
      expect(moved.data[LedgerFields.createdAt], onShared.createdAt);
      expect(moved.data[LedgerFields.deletedAt], isNull);
      expect(moved.creates, isTrue);

      final tombstone = tombstoneIn(batch, _book, 't1');
      expect(tombstone.keys.toSet(), LedgerFields.tombstoneKeys.toSet());
      expect(tombstone[LedgerFields.moved], isTrue);
      expect(tombstone[LedgerFields.writeOp], 'move_out');
      expect(tombstone[LedgerFields.deletedAt], _nowMs);
      expect(tombstone[LedgerFields.editedAt], _nowMs);
      expect(tombstone['kind'], 'expense');
      expect(tombstone[LedgerFields.writeId], 'w1');
      expect(_writeAt(batch, '$_book/transactions/t1').creates, isFalse);

      final entry = batch.writes.last;
      expect(entry.data[LedgerFields.writeOp], 'create');
      expect((entry.data['before']! as Map)['account_id'], 'A');
      expect((entry.data['after']! as Map)['account_id'], 'F');
      expect(entry.creates, isTrue);

      final change = batch.changes.single as TransactionChange;
      expect(change.op, WriteOp.moveIn);
      expect(change.overTombstone, isFalse);
      expect(change.after.editedAt, _nowMs);
      expect(change.after.createdBy, onShared.createdBy);
      // The document, then 1 each for the tombstone and the entry.
      expect(batch.lookups, baseDocumentLookups + 2);
    });

    test('back into the shared book over its tombstone: move_in, a '
        'tombstone in the zone, the entry in the shared book without '
        'before', () {
      final batch = _plan([move(onFund, onShared, overTombstone: true)]).single;
      final moved = _writeAt(batch, '$_book/transactions/t1');
      expect(moved.data[LedgerFields.writeOp], 'move_in');
      expect(moved.data['account_id'], 'A');
      expect(moved.merge, isFalse);
      expect(moved.creates, isFalse);
      expect(tombstoneIn(batch, _zone, 't1')[LedgerFields.writeOp], 'move_out');
      final entry = _writeAt(
        batch,
        '$_book/history/${companionId('t1', 'history:w1')}',
      );
      expect(entry.data[LedgerFields.writeOp], 'move_in');
      expect(entry.data['before'], isNull);
      expect((batch.changes.single as TransactionChange).overTombstone, isTrue);
      // The shared account is checked once, and the move_in looks up the
      // tombstone it leaves in the zone.
      expect(batch.lookups, baseDocumentLookups + 1 + 1 + 2);
    });

    test('a transfer between own funds into the shared book with its fee '
        'and a transfer side, in one batch within the lookup limit', () {
      final before = transfer(
        't1',
        amount: vnd(1000),
        from: owned('F'),
        to: owned('F2'),
      );
      final after = transfer(
        't1',
        amount: vnd(1000),
        from: owned('A'),
        to: owned('F2'),
      );
      final feeBefore = fee(
        'f1',
        transferId: 't1',
        amount: vnd(10),
        account: owned('F'),
      );
      final feeAfter = fee(
        'f1',
        transferId: 't1',
        amount: vnd(10),
        account: owned('A'),
      );
      final batches = _plan([
        move(
          before,
          after,
          companions: [
            TransactionChange.move(
              before: feeBefore,
              after: feeAfter,
              overTombstone: false,
            ),
            TransferSideChange.create(
              TransferSidePin(
                transactionId: 't1',
                side: FundSide.dest,
                fundId: 'F2',
                createdBy: '',
                createdAt: before.createdAt,
              ),
            ),
          ],
        ),
      ]);
      final batch = batches.single;
      final transferDoc = _writeAt(batch, '$_book/transactions/t1').data;
      expect(transferDoc['account_id'], 'A');
      expect(transferDoc['to_account_id'], 'pf:$_me');
      expect(tombstoneIn(batch, _zone, 't1')[LedgerFields.moved], isTrue);
      expect(_writeAt(batch, '$_book/transactions/f1').data['account_id'], 'A');
      expect(tombstoneIn(batch, _zone, 'f1')[LedgerFields.moved], isTrue);
      expect(_writeAt(batch, '$_zone/transfer_sides/t1').data['fund_id'], 'F2');
      expect(batch.lookups, lessThanOrEqualTo(maxBatchLookups));
    });

    test("refused: a move that keeps the zone, another member's fund in "
        'the shared book, a balance adjustment, a deleted transaction, one '
        'another user created, no before or another ID', () {
      final other = transfer(
        't1',
        amount: vnd(1000),
        from: owned('A'),
        to: const AccountRef.privateFundOf(_other),
      );
      final adjustment = expense(
        't1',
        amount: vnd(5),
        account: owned('A'),
        origin: TransactionOrigin.adjustment,
      );
      for (final operation in [
        move(onShared, expense('t1', amount: vnd(5), account: owned('B'))),
        move(
          other,
          transfer('t1', amount: vnd(1000), from: owned('F'), to: owned('F2')),
        ),
        move(
          adjustment,
          expense(
            't1',
            amount: vnd(5),
            account: owned('F'),
            origin: TransactionOrigin.adjustment,
          ),
        ),
        move(
          expense('t1', amount: vnd(5), account: owned('A'), deletedAt: _now),
          onFund,
        ),
        move(
          expense(
            't1',
            amount: vnd(5000),
            account: owned('A'),
            createdBy: 'u2',
          ),
          onFund,
        ),
        move(onShared, expense('t2', amount: vnd(5), account: owned('F'))),
        move(onShared, income('t1', amount: vnd(5), account: owned('F'))),
        LedgerOperation(TransactionChange(WriteOp.moveIn, after: onFund)),
        LedgerOperation(
          TransactionChange(WriteOp.moveOut, before: onShared, after: onFund),
        ),
      ]) {
        expect(
          _failureOf([operation]),
          const InvalidDataFailure(),
          reason: '${operation.primary}',
        );
      }
    });

    test('a transfer side goes only with the move of its transfer, once', () {
      final side = TransferSideChange.create(
        TransferSidePin(
          transactionId: 't1',
          side: FundSide.dest,
          fundId: 'F2',
          createdBy: '',
          createdAt: _now,
        ),
      );
      final shared = transfer('t1', amount: vnd(1000), to: owned('F2'));
      final private = transfer(
        't1',
        amount: vnd(1000),
        from: owned('F'),
        to: owned('F2'),
      );
      expect(
        _failureOf([
          LedgerOperation(
            TransactionChange.update(before: shared, after: shared),
            companions: [side],
          ),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          move(private, shared, companions: [side, side]),
        ]),
        const InvalidDataFailure(),
      );
      expect(
        _failureOf([
          move(private, shared, companions: [side]),
        ]),
        isNull,
      );
    });
  });

  group('recurring occurrences (Story 8.2)', () {
    Transaction occurrence({String createdBy = 'owner-uid'}) => expense(
      't1',
      amount: vnd(5),
      createdBy: createdBy,
      origin: TransactionOrigin.recurring,
    ).copyWith(ruleId: 'r1', ruleVersion: 2, generatedBy: 'u1');

    test('the create keeps the creator of the rule as created_by and '
        'writes the rule fields; updated_by is the caller', () {
      final write = _plan([_create(occurrence())]).single.writes.single;
      expect(write.path, '$_book/transactions/t1');
      expect(write.merge, isFalse);
      expect(write.data['created_by'], 'owner-uid');
      expect(write.data['updated_by'], 'u1');
      expect(write.data['origin'], 'recurring');
      expect(write.data['rule_id'], 'r1');
      expect(write.data['rule_version'], 2);
      expect(write.data['generated_by'], 'u1');
      expect(write.data['write_op'], 'create');
    });

    test('a rule without a creator falls back to the caller; any other '
        'origin always has the caller as creator', () {
      final fallback = _plan([_create(occurrence(createdBy: ''))])
          .single
          .writes
          .single;
      expect(fallback.data['created_by'], 'u1');
      final normal = _plan([
        _create(expense('t2', amount: vnd(5), createdBy: 'someone-else')),
      ]).single.writes.single;
      expect(normal.data['created_by'], 'u1');
      expect(normal.data['rule_id'], isNull);
      final copied = _plan([
        _create(
          expense(
            't3',
            amount: vnd(5),
            createdBy: 'someone-else',
            origin: TransactionOrigin.copy,
          ),
        ),
      ]).single.writes.single;
      expect(copied.data['created_by'], 'u1');
    });

    test('an edit keeps created_by out of the write and the rule fields in '
        'it', () {
      final before = occurrence() as Expense;
      final write = _plan([_update(before, before.copyWith(note: 'x'))])
          .single
          .writes
          .first;
      expect(write.merge, isTrue);
      expect(write.data.containsKey('created_by'), isFalse);
      expect(write.data['rule_id'], 'r1');
      expect(write.data['generated_by'], 'u1');
    });

    test('the create counts the lookups of its rule (the shared one and the '
        'private one)', () {
      final plain = _plan([_create(expense('t2', amount: vnd(5)))])
          .single
          .lookups;
      expect(
        _plan([_create(occurrence())]).single.lookups,
        plain + recurringRuleLookups,
      );
      expect(recurringRuleLookups, 2);
    });

    test('a recurring create with a deletedAt is a skipped occurrence: '
        'deleted_at is the edit time; any other create is never deleted', () {
      final skipped = occurrence().copyWith(deletedAt: fixedMoment);
      final write = _plan([_create(skipped)]).single.writes.single;
      expect(write.merge, isFalse);
      expect(write.data['write_op'], 'create');
      expect(write.data['deleted_at'], isNotNull);
      expect(write.data['deleted_at'], write.data['edited_at']);
      final live = _plan([_create(occurrence())]).single.writes.single;
      expect(live.data['deleted_at'], isNull);
      final normal = _plan([
        _create(expense('t2', amount: vnd(5)).copyWith(deletedAt: fixedMoment)),
      ]).single.writes.single;
      expect(normal.data['deleted_at'], isNull);
    });
  });

  group('lookup cost and batches', () {
    int lookupsOf(List<LedgerOperation> operations) =>
        _plan(operations).single.lookups;

    test('counts 3 per document plus each account check of the book', () {
      expect(lookupsOf([_create(income('t1', amount: vnd(5)))]), 4);
      expect(
        lookupsOf([
          _create(expense('t1', amount: vnd(5), account: owned('F'))),
        ]),
        3,
      );
      // The fee also has the `getAfter` of its transfer.
      expect(lookupsOf([_transferWithFee('t1')]), 10);
      // The writer's own alias costs nothing; the transfer side costs 4
      // (the `existsAfter` of its fund, Story 6.3).
      expect(
        lookupsOf([_create(transfer('t1', amount: vnd(5), from: owned('F')))]),
        8,
      );
      expect(
        lookupsOf([
          _create(
            transfer(
              't1',
              amount: vnd(5),
              to: const AccountRef.privateFundOf(_other),
            ),
          ),
        ]),
        // Another member's fund: a `memberships` and a `members` read
        // (Story 6.3).
        6,
      );
      expect(
        lookupsOf([LedgerOperation(AccountChange.create(account('C')))]),
        3,
      );
    });

    test('an update always counts its account checks; delete does not', () {
      // The rules compare with the stored document, which `before` may not
      // match, so the planner cannot know whether the accounts change.
      final before = expense('t1', amount: vnd(5)) as Expense;
      // 4 for the transaction, 4 for its history entry (with the
      // `getAfter` of the transaction).
      expect(lookupsOf([_update(before, before.copyWith(note: 'x'))]), 8);
      expect(
        lookupsOf([_update(before, before.copyWith(account: owned('B')))]),
        8,
      );
      expect(lookupsOf([LedgerOperation(TransactionChange.delete(before))]), 7);
    });

    test('splits in order at 20, never inside an operation', () {
      final batches = _plan([
        for (var i = 0; i < 5; i++) _transferWithFee('t$i'),
      ]);
      expect(batches.map((b) => b.lookups), [20, 20, 10]);
      expect(batches.map((b) => b.writeId), ['w1', 'w2', 'w3']);
      for (final batch in batches) {
        expect(batch.lookups, lessThanOrEqualTo(maxBatchLookups));
        for (final change in batch.changes) {
          final id = change.id.replaceAll('-fee', '');
          expect(
            batch.changes.map((c) => c.id),
            containsAll(<String>[id, '$id-fee']),
          );
        }
      }
    });

    test('fills a batch up to exactly 20', () {
      final batches = _plan([
        for (var i = 0; i < 5; i++) _create(income('t$i', amount: vnd(5))),
        for (var i = 0; i < 2; i++) _create(income('u$i', amount: vnd(5))),
      ]);
      expect(batches.map((b) => b.lookups), [20, 8]);
    });

    test('an empty list plans no batch', () {
      expect(_plan(const []), isEmpty);
    });
  });
}
