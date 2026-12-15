import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/sync/sync_issues.dart';

import '../../../support/ledger_fixtures.dart';

const String _hid = 'h1';

final Map<String, Account> _accounts = {
  'A': account('A'),
  'B': account('B'),
  'V': account('V', type: AccountType.creditCard, statementDay: 20, dueDay: 5),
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
    test('a private fund with its zone document (Story 6.1): the fund, then '
        'the zone document by its path; a JSON round trip keeps them', () {
      final batch = _plan([
        LedgerOperation(
          AccountChange.create(_accounts['F']!),
          companions: const [
            PrivateZoneChange.create(
              PrivateZone(membershipId: 'm1', defaultReceivingFundId: 'F'),
            ),
          ],
        ),
      ]);
      expect(OutboxEntry.marksOf(batch), [
        const OutboxMark(
          op: WriteOp.create,
          path: 'households/h1/private/m1/accounts/F',
        ),
        const OutboxMark(op: WriteOp.create, path: 'households/h1/private/m1'),
      ]);
      final entry = OutboxEntry.fromPlanned(
        batch,
        householdId: _hid,
        uid: 'u1',
        cacheEpoch: 0,
      );
      final back = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(entry.toJson())),
      )!;
      _expectSameWrites(back.writes, batch.writes);
      expect(back.marks, entry.marks);
    });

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

    test('templates: the shared-book document, no history entry '
        '(Story 3.14)', () {
      final batch = _plan([
        LedgerOperation(TemplateChange.create(template('T', accountId: 'A'))),
      ]);
      expect(OutboxEntry.marksOf(batch), [
        const OutboxMark(op: WriteOp.create, path: 'households/h1/templates/T'),
      ]);
    });

    test('installment plans: the shared-book document of the plan beside its '
        'expense, no history entry of its own (Story 7.3)', () {
      final batch = _plan([
        LedgerOperation(
          TransactionChange.create(
            expense('T', amount: vnd(12000000), account: owned('V')),
          ),
          companions: [
            InstallmentPlanChange.create(
              InstallmentPlan(
                id: 'P',
                transactionId: 'T',
                cardAccountId: 'V',
                n: 6,
                startCycle: CalendarDay(2027, 3, 20),
                partAmount: vnd(2000000),
              ),
            ),
          ],
        ),
      ]);
      final marks = OutboxEntry.marksOf(batch);
      expect(marks, hasLength(2));
      expect(
        marks.last,
        const OutboxMark(
          op: WriteOp.create,
          path: 'households/h1/installment_plans/P',
        ),
      );
    });

    test(
      'budgets: the shared-book document, no history entry (Story 10.1)',
      () {
        final saved = budget('food', '2026-12');
        final batch = _plan([LedgerOperation(BudgetChange.create(saved))]);
        expect(OutboxEntry.marksOf(batch), [
          OutboxMark(
            op: WriteOp.create,
            path: 'households/h1/budgets/${saved.id}',
          ),
        ]);
      },
    );

    test('day notes: the shared-book document, no history entry '
        '(Story 11.3)', () {
      final saved = dayNote('N');
      final batch = _plan([LedgerOperation(DayNoteChange.create(saved))]);
      expect(OutboxEntry.marksOf(batch), [
        const OutboxMark(op: WriteOp.create, path: 'households/h1/day_notes/N'),
      ]);
    });

    test('events and guests: the shared-book documents, no history entry, '
        'whatever the operation (Story 15.1)', () {
      final e = event('E');
      final g = eventGuest('G');
      expect(
        OutboxEntry.marksOf(_plan([LedgerOperation(EventChange.create(e))])),
        [const OutboxMark(op: WriteOp.create, path: 'households/h1/events/E')],
      );
      expect(
        OutboxEntry.marksOf(_plan([LedgerOperation(EventChange.delete(e))])),
        [const OutboxMark(op: WriteOp.delete, path: 'households/h1/events/E')],
      );
      expect(
        OutboxEntry.marksOf(
          _plan([
            LedgerOperation(
              EventChange.restore(e.copyWith(deletedAt: fixedMoment)),
            ),
          ]),
        ),
        [const OutboxMark(op: WriteOp.restore, path: 'households/h1/events/E')],
      );
      expect(
        OutboxEntry.marksOf(
          _plan([LedgerOperation(EventGuestChange.create(g))]),
        ),
        [
          const OutboxMark(
            op: WriteOp.create,
            path: 'households/h1/event_guests/G',
          ),
        ],
      );
    });

    test('transfer sides (Story 6.3): a pin and a repin by the path of the '
        'side in the zone, no history entry; a JSON round trip keeps them', () {
      final stored = TransferSidePin(
        transactionId: 't2',
        side: FundSide.dest,
        fundId: 'F',
        createdBy: 'u1',
        createdAt: DateTime.utc(2026, 11),
      );
      final batch = _plan([
        LedgerOperation(
          TransferSideChange.create(
            TransferSidePin(
              transactionId: 't1',
              side: FundSide.dest,
              fundId: 'F',
              createdBy: '',
              createdAt: DateTime.utc(2026, 11),
            ),
          ),
        ),
        LedgerOperation(
          TransferSideChange.repin(before: stored, after: stored),
        ),
      ]);
      final marks = OutboxEntry.marksOf(batch);
      expect(marks, [
        const OutboxMark(
          op: WriteOp.create,
          path: 'households/h1/private/m1/transfer_sides/t1',
        ),
        const OutboxMark(
          op: WriteOp.repin,
          path: 'households/h1/private/m1/transfer_sides/t2',
        ),
      ]);
      final entry = OutboxEntry.fromPlanned(
        batch,
        householdId: _hid,
        uid: 'u1',
        cacheEpoch: 0,
      );
      final back = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(entry.toJson())),
      )!;
      expect(back.marks, marks);
      _expectSameWrites(back.writes, entry.writes);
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

  group('Story 3.12', () {
    OutboxEntry entryOf(List<LedgerOperation> operations) =>
        OutboxEntry.fromPlanned(
          _plan(operations),
          householdId: _hid,
          uid: 'u1',
          cacheEpoch: 0,
        );

    test('an entry written before 3.12 reads with no reason, nothing seen '
        'or told', () {
      final json =
          entryOf([LedgerOperation(AccountChange.create(account('A')))])
              .reject(DateTime.utc(2026, 12, 2))
              .toJson()
            ..remove('reason')
            ..remove('clock_offset')
            ..remove('rejected_version_written')
            ..remove('seen_at')
            ..remove('announced_at');
      final back = OutboxEntry.fromJson(jsonDecode(jsonEncode(json)))!;
      expect(back.reason, isNull);
      expect(back.clockOffset, isNull);
      expect(back.rejectedVersionWritten, isFalse);
      expect(back.seenAt, isNull);
      expect(back.announcedAt, isNull);
    });

    test('reason, clock lead, version written, seen and told come back the '
        'same, receipts too', () {
      final at = DateTime.utc(2026, 12, 2, 1, 2, 3, 4, 5);
      final rejected =
          entryOf([LedgerOperation(AccountChange.create(account('A')))])
              .reject(at)
              .classified(
                RejectReason.clockSkew,
                clockOffset: const Duration(minutes: 10, microseconds: 7),
              )
              .withRejectedVersion()
              .seen(at.add(const Duration(seconds: 1)))
              .announced(at.add(const Duration(seconds: 2)));
      final back = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(rejected.toJson())),
      )!;
      expect(back.reason, RejectReason.clockSkew);
      expect(back.clockOffset, const Duration(minutes: 10, microseconds: 7));
      expect(back.rejectedVersionWritten, isTrue);
      expect(back.seenAt, at.add(const Duration(seconds: 1)));
      expect(back.announcedAt, at.add(const Duration(seconds: 2)));

      final receipt = OutboxReceipt(
        path: 'households/h1/transactions/t1',
        editedAt: at,
        serverUpdatedAt: at.add(const Duration(seconds: 3)),
      ).seen(at).announced(at.add(const Duration(seconds: 1)));
      final confirmed = entryOf([
        LedgerOperation(AccountChange.create(account('A'))),
      ]).confirm(at, [receipt]);
      final backConfirmed = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(confirmed.toJson())),
      )!;
      expect(backConfirmed.receipts.single, receipt);
      expect(backConfirmed.receipts.single.documentId, 't1');
    });

    test('restamped: new write_id and edited_at everywhere, a delete its '
        'deleted_at, the history entry its new ID; pending again', () {
      final edited = expense('t1', amount: vnd(5000));
      final deleted = expense('t2', amount: vnd(7000));
      final entry = entryOf([
        LedgerOperation(
          TransactionChange.update(
            before: edited,
            after: edited.copyWith(note: 'new'),
          ),
        ),
        LedgerOperation(TransactionChange.delete(deleted)),
      ]).reject(DateTime.utc(2026, 12, 2)).classified(RejectReason.clockSkew);
      final old = entry.editedAt;
      final at = old.subtract(const Duration(minutes: 10));

      final again = entry.restamped(writeId: 'w2', editedAt: at);

      expect(again.writeId, 'w2');
      expect(again.editedAt, at);
      expect(again.status, OutboxStatus.pending);
      expect(again.reason, isNull);
      expect(again.rejectedAt, isNull);
      expect(again.writes, hasLength(entry.writes.length));
      for (final write in again.writes) {
        expect(write.data[LedgerFields.writeId], 'w2');
        expect(write.data[LedgerFields.editedAt], at);
        expect(write.data[LedgerFields.serverUpdatedAt], serverTime);
      }
      final deleteWrite = again.writes.singleWhere(
        (w) => w.path == 'households/h1/transactions/t2',
      );
      expect(deleteWrite.data[LedgerFields.deletedAt], at);
      final historyIds = {
        for (final write in again.writes)
          if (write.path.contains('/history/'))
            write.path.split('/').last: write.data,
      };
      expect(historyIds.keys.toSet(), {
        companionId('t1', 'history:w2'),
        companionId('t2', 'history:w2'),
      });
      for (final MapEntry(:key, :value) in historyIds.entries) {
        expect(value[LedgerFields.id], key);
        expect(value[LedgerFields.createdAt], at);
      }
      final deleteHistory = historyIds[companionId('t2', 'history:w2')]!;
      expect((deleteHistory['after']! as Map)[LedgerFields.deletedAt], at);
      expect(again.marks.map((m) => m.historyPath), [
        'households/h1/history/${companionId('t1', 'history:w2')}',
        'households/h1/history/${companionId('t2', 'history:w2')}',
      ]);
      expect(again.marks.map((m) => m.path), entry.marks.map((m) => m.path));
    });

    test('rejectedVersionWrites: one new entry per history entry, same '
        'zone, rejected_version, created_at of the losing edit', () {
      final stored = expense('t1', amount: vnd(5000), account: owned('F'));
      final entry = entryOf([
        LedgerOperation(
          TransactionChange.update(
            before: stored,
            after: stored.copyWith(note: 'mine'),
          ),
        ),
      ]);
      final now = DateTime.utc(2026, 12, 3);

      final writes = entry.rejectedVersionWrites(writeId: 'w9', now: now);

      final id = companionId('t1', 'rejected:w1');
      expect(writes, hasLength(1));
      final write = writes.single;
      expect(write.path, 'households/h1/private/m1/history/$id');
      expect(write.merge, isFalse);
      expect(write.data['rejected_version'], isTrue);
      expect(write.data[LedgerFields.id], id);
      expect(write.data['transaction_id'], 't1');
      expect(write.data[LedgerFields.writeOp], 'update');
      expect(write.data[LedgerFields.writeId], 'w9');
      expect(write.data[LedgerFields.editedAt], now);
      expect(write.data[LedgerFields.createdBy], 'u1');
      expect(write.data[LedgerFields.createdAt], entry.editedAt);
      expect((write.data['after']! as Map)['note'], 'mine');
      expect((write.data['before']! as Map)['note'], '');
      expect(write.data[LedgerFields.serverUpdatedAt], serverTime);

      expect(
        entryOf([LedgerOperation(AccountChange.create(account('A')))])
            .rejectedVersionWrites(writeId: 'w9', now: now),
        isEmpty,
      );
    });

    test('a fee added by a refused transfer edit is kept too (epic 3 '
        'retro, B1): an entry with no before, tied to its fee', () {
      final stored = transfer('t1', amount: vnd(1000000), from: owned('A'));
      final entry = entryOf([
        LedgerOperation(
          TransactionChange.update(
            before: stored,
            after: stored.copyWith(note: 'mine'),
          ),
          companions: [
            TransactionChange.create(
              fee('t1-fee', transferId: 't1', amount: vnd(3300)),
            ),
          ],
        ),
      ]);
      expect(entry.historyKeepsEveryTransaction, isTrue);

      final writes = entry.rejectedVersionWrites(
        writeId: 'w9',
        now: DateTime.utc(2026, 12, 3),
      );

      expect(writes.map((write) => write.data['transaction_id']), [
        't1',
        't1-fee',
      ]);
      final kept = writes.last;
      expect(kept.data['rejected_version'], isTrue);
      expect(kept.data[LedgerFields.writeOp], 'update');
      expect(kept.data['before'], isNull);
      expect((kept.data['after']! as Map)['amount'], 3300);
      expect((kept.data['after']! as Map)['fee_of'], 't1');
    });

    test('historyKeepsEveryTransaction: false when a transaction of the '
        'batch has no entry (a create)', () {
      expect(
        entryOf([
          LedgerOperation(
            TransactionChange.create(expense('t1', amount: vnd(5))),
          ),
        ]).historyKeepsEveryTransaction,
        isFalse,
      );
      expect(
        entryOf([LedgerOperation(AccountChange.create(account('A')))])
            .historyKeepsEveryTransaction,
        isTrue,
      );
    });
  });
}
