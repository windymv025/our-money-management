import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

import '../../../support/ledger_fixtures.dart';

const String _hid = 'h1';

final Map<String, Account> _accounts = {
  'A': account('A'),
  'F': account(
    'F',
    type: AccountType.fund,
    visibility: const AccountVisibility.private('m1'),
  ),
};

LedgerWritePlanner _planner() => LedgerWritePlanner(
  householdId: _hid,
  uid: 'u1',
  membershipId: 'm1',
  accountLookup: (id) => _accounts[id],
  clock: () => DateTime.utc(2026, 12, 1, 8, 30, 15, 123),
  newWriteId: () => 'w1',
);

PlannedBatch _plan(List<LedgerOperation> operations) =>
    switch (_planner().plan(operations)) {
      Ok(:final value) => value.single,
      Err(:final error) => fail('$error'),
    };

/// Deep equality of planned write data, moments compared exactly.
void _expectSameWrites(List<PlannedWrite> actual, List<PlannedWrite> want) {
  expect(actual, hasLength(want.length));
  for (var i = 0; i < want.length; i++) {
    expect(actual[i].path, want[i].path);
    expect(actual[i].merge, want[i].merge);
    expect(actual[i].data, want[i].data);
  }
}

void main() {
  group('marks', () {
    test('a create: the document only, no history entry', () {
      final batch = _plan([
        LedgerOperation(AccountChange.create(account('A'))),
      ]);
      final marks = OutboxEntry.marksOf(batch);
      expect(marks, [
        const OutboxMark(op: WriteOp.create, path: 'households/h1/accounts/A'),
      ]);
    });

    test('an update of a shared transaction: its history entry of this '
        'write_id', () {
      final stored = expense('t1', amount: vnd(5000));
      final batch = _plan([
        LedgerOperation(
          TransactionChange.update(
            before: stored,
            after: stored.copyWith(note: 'new'),
          ),
        ),
      ]);
      expect(OutboxEntry.marksOf(batch), [
        OutboxMark(
          op: WriteOp.update,
          path: 'households/h1/transactions/t1',
          historyPath:
              'households/h1/history/${companionId('t1', 'history:w1')}',
        ),
      ]);
    });

    test('a delete in the private zone: paths in that zone, one mark per '
        'change', () {
      final stored = expense('t2', amount: vnd(5000), account: owned('F'));
      final batch = _plan([
        LedgerOperation(TransactionChange.delete(stored)),
        LedgerOperation(AccountChange.create(account('B'))),
      ]);
      final marks = OutboxEntry.marksOf(batch);
      expect(marks, [
        OutboxMark(
          op: WriteOp.delete,
          path: 'households/h1/private/m1/transactions/t2',
          historyPath:
              'households/h1/private/m1/history/'
              '${companionId('t2', 'history:w1')}',
        ),
        const OutboxMark(op: WriteOp.create, path: 'households/h1/accounts/B'),
      ]);
      final entry = OutboxEntry.fromPlanned(
        batch,
        householdId: _hid,
        uid: 'u1',
        cacheEpoch: 3,
      );
      expect(entry.changeCount, 2);
      expect(entry.status, OutboxStatus.pending);
      expect(entry.cacheEpoch, 3);
      expect(entry.editedAt, batch.editedAt);
    });

    test('categories: the shared-book document, no history entry '
        '(Story 3.6)', () {
      final batch = _plan([
        LedgerOperation(CategoryChange.create(category('C'))),
        LedgerOperation(
          CategoryChange.update(
            before: category('D'),
            after: category('D', hidden: true),
          ),
        ),
      ]);
      expect(OutboxEntry.marksOf(batch), [
        const OutboxMark(
          op: WriteOp.create,
          path: 'households/h1/categories/C',
        ),
        const OutboxMark(
          op: WriteOp.update,
          path: 'households/h1/categories/D',
        ),
      ]);
    });

    test('account groups: the shared-book document, no history entry '
        '(Story 3.4)', () {
      final group = accountGroup('G');
      final batch = _plan([
        LedgerOperation(AccountGroupChange.create(group)),
        LedgerOperation(
          AccountGroupChange.update(
            before: accountGroup('H'),
            after: accountGroup('H', sortOrder: 2),
          ),
        ),
        LedgerOperation(AccountGroupChange.delete(accountGroup('K'))),
      ]);
      expect(OutboxEntry.marksOf(batch), [
        const OutboxMark(
          op: WriteOp.create,
          path: 'households/h1/account_groups/G',
        ),
        const OutboxMark(
          op: WriteOp.update,
          path: 'households/h1/account_groups/H',
        ),
        const OutboxMark(
          op: WriteOp.delete,
          path: 'households/h1/account_groups/K',
        ),
      ]);
    });
  });

  group('JSON', () {
    test('a pending entry comes back the same: moments exact, the server '
        'time placeholder, nested maps and lists', () {
      final stored = expense('t1', amount: vnd(5000), tags: ['a', 'b']);
      final batch = _plan([
        LedgerOperation(
          TransactionChange.update(
            before: stored,
            after: stored.copyWith(note: 'new'),
          ),
        ),
      ]);
      final entry = OutboxEntry.fromPlanned(
        batch,
        householdId: _hid,
        uid: 'u1',
        cacheEpoch: 7,
      );
      expect(batch.writes.first.data[LedgerFields.serverUpdatedAt], serverTime);

      final back = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(entry.toJson())),
      )!;

      expect(back.writeId, 'w1');
      expect(back.householdId, _hid);
      expect(back.uid, 'u1');
      expect(back.editedAt, entry.editedAt);
      expect(back.editedAt.isUtc, isTrue);
      expect(back.cacheEpoch, 7);
      expect(back.status, OutboxStatus.pending);
      expect(back.changeCount, 1);
      expect(back.marks, entry.marks);
      _expectSameWrites(back.writes, entry.writes);
      expect(back.writes.first.data[LedgerFields.serverUpdatedAt], serverTime);
      expect(back.receipts, isEmpty);
    });

    test('confirmed with receipts, and rejected, come back the same', () {
      final batch = _plan([
        LedgerOperation(AccountChange.create(account('A'))),
      ]);
      final pending = OutboxEntry.fromPlanned(
        batch,
        householdId: _hid,
        uid: 'u1',
        cacheEpoch: 0,
      );
      final at = DateTime.utc(2026, 12, 2, 1, 2, 3, 4, 5);
      final confirmed = pending.confirm(at, [
        OutboxReceipt(
          path: 'households/h1/accounts/A',
          editedAt: pending.editedAt,
          serverUpdatedAt: DateTime.utc(2026, 12, 2, 1, 2, 3, 0, 999),
        ),
      ]);
      final back = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(confirmed.toJson())),
      )!;
      expect(back.status, OutboxStatus.confirmed);
      expect(back.confirmedAt, at);
      expect(back.receipts, confirmed.receipts);
      // A receipt keeps no content: paths and times only.
      expect(pending.writes, isNotEmpty);
      expect(confirmed.writes, isEmpty);
      expect(confirmed.toJson().containsKey('writes'), isFalse);
      expect(back.writes, isEmpty);
      expect(back.marks, pending.marks);

      final rejected = pending.reject(at);
      final backRejected = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(rejected.toJson())),
      )!;
      expect(backRejected.status, OutboxStatus.rejected);
      expect(backRejected.rejectedAt, at);
      expect(backRejected.confirmedAt, isNull);
    });

    test('a field named like the tag stays a plain field', () {
      final value = {
        r'$outbox': 'time',
        'micros': 1,
        'inner': {r'$outbox': 'server_time'},
      };
      final back = decodeOutboxValue(
        jsonDecode(jsonEncode(encodeOutboxValue(value))),
      );
      expect(back, value);
    });

    test('a record that is not an entry reads as null', () {
      final good = OutboxEntry.fromPlanned(
        _plan([LedgerOperation(AccountChange.create(account('A')))]),
        householdId: _hid,
        uid: 'u1',
        cacheEpoch: 0,
      ).toJson();
      expect(OutboxEntry.fromJson('text'), isNull);
      expect(OutboxEntry.fromJson(<String, Object?>{}), isNull);
      expect(OutboxEntry.fromJson({...good, 'version': 99}), isNull);
      expect(OutboxEntry.fromJson({...good, 'status': 'lost'}), isNull);
      expect(OutboxEntry.fromJson({...good, 'writes': 'none'}), isNull);
      expect(OutboxEntry.fromJson({...good}..remove('uid')), isNull);
      expect(
        OutboxEntry.fromJson({
          ...good,
          'writes': [
            {
              'path': 'p',
              'merge': false,
              'data': {r'$outbox': 'unknown'},
            },
          ],
        }),
        isNull,
      );
      expect(OutboxEntry.fromJson(good), isNotNull);
    });
  });
}
