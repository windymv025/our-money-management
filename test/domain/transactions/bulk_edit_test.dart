import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/bulk_edit.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

final List<Account> _accounts = [
  account('vi', type: AccountType.cash),
  account('bank'),
  account('usd', initialBalance: usd(0)),
  account('old', hidden: true),
  account('mine', visibility: const AccountVisibility.private('m1')),
];

final List<Category> _categories = [
  category('food', name: 'Ăn uống'),
  category('travel', name: 'Đi lại'),
  category('salary', kind: CategoryKind.income),
];

// 14:30 local on 30/11/2026, as stored (UTC).
final DateTime _at = DateTime(2026, 11, 30, 14, 30).toUtc();

Transaction _expense(String id, {String account = 'vi', String? note}) =>
    expense(
      id,
      amount: vnd(10000),
      account: owned(account),
      occurredAt: _at,
      note: note ?? '',
    );

LedgerSnapshot _snapshot(
  List<Transaction> transactions, {
  List<InstallmentPlan> plans = const [],
  Set<String> moved = const {},
}) => LedgerSnapshot(
  movedTransactionIds: moved,
  accounts: _accounts,
  categories: _categories,
  transactions: transactions,
  installmentPlans: plans,
);

BulkPlan _plan(
  LedgerSnapshot snapshot,
  List<String> ids,
  BulkChange change, {
  String? uid = 'u1',
}) => planBulkEdit(snapshot: snapshot, ids: ids, change: change, uid: uid);

List<BulkSkipReason> _reasons(BulkPlan plan) => [
  for (final skip in plan.skipped) skip.reason,
];

/// A bulk edit on a memory backend through the app's optimistic writer.
final class _Env {
  new(List<Transaction> transactions) {
    for (final item in _accounts) {
      seedAccount(server, item, householdId: _scope.householdId);
    }
    for (final item in _categories) {
      seedCategory(server, item, householdId: _scope.householdId);
    }
    for (final item in transactions) {
      seedTransaction(server, item, householdId: _scope.householdId);
    }
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    useCase = BulkEditTransactions(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
      uid: 'u1',
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final BulkEditTransactions useCase;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  LedgerSnapshot get snapshot => store.current.snapshot;

  Transaction stored(String id) => snapshot.transaction(id)!;
}

/// A writer that refuses everything.
final class _FailingWriter implements LedgerWriter {
  const new();

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => const Err(InvalidDataFailure());
}

void main() {
  group('bulkNeedsNetwork', () {
    test('only above 100 transactions', () {
      expect(bulkNeedsNetwork(100), isFalse);
      expect(bulkNeedsNetwork(101), isTrue);
    });
  });

  group('planBulkEdit: category', () {
    test('changes the 3 expenses and skips the income (other type)', () {
      final snapshot = _snapshot([
        _expense('e1'),
        _expense('e2'),
        _expense('e3'),
        income('i1', amount: vnd(5000), account: owned('vi')),
      ]);

      final plan = _plan(snapshot, [
        'e1',
        'e2',
        'e3',
        'i1',
      ], const BulkCategory('travel'));

      expect(plan.appliedIds, ['e1', 'e2', 'e3']);
      expect(plan.operations, hasLength(3));
      expect(plan.skipped, [const BulkSkip('i1', BulkSkipReason.kindMismatch)]);
      expect(plan.changedCount, 3);
      expect(plan.skippedCount, 1);
      final after = plan.operations.first.primary as TransactionChange;
      expect((after.after as Expense).categoryId, 'travel');
    });

    test('skips a transfer and a transaction already in the category', () {
      final snapshot = _snapshot([
        transfer('t1', amount: vnd(5000), from: owned('vi'), to: owned('bank')),
        _expense('e1'),
      ]);

      final plan = _plan(snapshot, ['t1', 'e1'], const BulkCategory('food'));

      expect(_reasons(plan), [
        BulkSkipReason.transfer,
        BulkSkipReason.unchanged,
      ]);
      expect(plan.operations, isEmpty);
    });
  });

  group('planBulkEdit: account', () {
    test('skips a transfer, an installment, another currency, the same '
        'account', () {
      final snapshot = _snapshot(
        [
          transfer(
            't1',
            amount: vnd(5000),
            from: owned('vi'),
            to: owned('bank'),
          ),
          _expense('plan'),
          Transaction.expense(
            id: 'dollars',
            amount: usd(500),
            occurredOn: fixedDay,
            occurredAt: _at,
            account: owned('usd'),
            categoryId: 'food',
            createdBy: 'u1',
            createdAt: fixedMoment,
            updatedBy: 'u1',
            editedAt: fixedMoment,
          ),
          _expense('same', account: 'bank'),
          _expense('ok'),
        ],
        plans: [
          InstallmentPlan(
            id: 'p1',
            transactionId: 'plan',
            cardAccountId: 'vi',
            n: 3,
            startCycle: CalendarDay(2026, 12, 20),
            partAmount: vnd(3000),
          ),
        ],
      );

      final plan = _plan(snapshot, [
        't1',
        'plan',
        'dollars',
        'same',
        'ok',
      ], const BulkAccount('bank'));

      expect(plan.appliedIds, ['ok']);
      expect(_reasons(plan), [
        BulkSkipReason.transfer,
        BulkSkipReason.installment,
        BulkSkipReason.currency,
        BulkSkipReason.unchanged,
      ]);
    });

    test('into an own private fund the creator moves it between zones', () {
      final snapshot = _snapshot([_expense('e1')]);

      final plan = _plan(snapshot, ['e1'], const BulkAccount('mine'));

      final change = plan.operations.single.primary as TransactionChange;
      expect(change.op, WriteOp.moveIn);
      expect(change.overTombstone, isFalse);
      expect((change.after as Expense).account, owned('mine'));
    });

    test('a move takes the photos along; a change that keeps the zone does '
        'not touch them', () {
      final photo = attachment('p1', transactionId: 'e1');
      final snapshot = LedgerSnapshot(
        accounts: _accounts,
        categories: _categories,
        transactions: [_expense('e1')],
        attachments: [photo],
      );

      final moved = _plan(snapshot, ['e1'], const BulkAccount('mine'));
      final companions = moved.operations.single.companions
          .cast<AttachmentChange>();
      expect(companions.map((c) => c.op), [WriteOp.create, WriteOp.delete]);
      expect(companions.first.after.status, AttachmentStatus.pendingMove);
      expect(companions.first.after.sourcePath, photo.path);
      expect(companions.last.after.id, 'p1');

      final kept = _plan(snapshot, ['e1'], const BulkAccount('bank'));
      expect(kept.operations.single.companions, isEmpty);
    });

    test('a move over the tombstone of an earlier move says so', () {
      final snapshot = _snapshot([_expense('e1')], moved: {'e1'});

      final plan = _plan(snapshot, ['e1'], const BulkAccount('mine'));

      final change = plan.operations.single.primary as TransactionChange;
      expect(change.overTombstone, isTrue);
    });

    test('a zone change of a transaction someone else created is skipped '
        '(zone)', () {
      final snapshot = _snapshot([
        expense(
          'theirs',
          amount: vnd(10000),
          account: owned('vi'),
          createdBy: 'u2',
        ),
      ]);

      final plan = _plan(snapshot, ['theirs'], const BulkAccount('mine'));

      expect(plan.appliedIds, isEmpty);
      expect(_reasons(plan), [BulkSkipReason.zone]);
    });

    test('an account that cannot take new transactions changes nothing', () {
      final snapshot = _snapshot([_expense('e1')]);

      final plan = _plan(snapshot, ['e1'], const BulkAccount('old'));

      expect(plan.appliedIds, isEmpty);
      expect(_reasons(plan), [BulkSkipReason.invalidValue]);
    });
  });

  group('planBulkEdit: date', () {
    test('keeps the time of day and skips an installment', () {
      final snapshot = _snapshot(
        [_expense('e1'), _expense('plan')],
        plans: [
          InstallmentPlan(
            id: 'p1',
            transactionId: 'plan',
            cardAccountId: 'vi',
            n: 3,
            startCycle: CalendarDay(2026, 12, 20),
            partAmount: vnd(3000),
          ),
        ],
      );

      final plan = _plan(snapshot, [
        'e1',
        'plan',
      ], BulkDate(CalendarDay(2026, 12, 5)));

      expect(plan.appliedIds, ['e1']);
      expect(_reasons(plan), [BulkSkipReason.installment]);
      final after = (plan.operations.single.primary as TransactionChange).after;
      expect(after.occurredOn, CalendarDay(2026, 12, 5));
      expect(after.occurredAt, DateTime(2026, 12, 5, 14, 30).toUtc());
    });

    test('a transfer takes its live fee along in the same operation', () {
      final snapshot = _snapshot([
        transfer(
          't1',
          amount: vnd(5000),
          from: owned('vi'),
          to: owned('bank'),
          occurredAt: _at,
        ),
        fee(
          't1-fee',
          transferId: 't1',
          amount: vnd(1000),
          account: owned('vi'),
          occurredAt: _at,
        ),
      ]);

      final plan = _plan(snapshot, ['t1'], BulkDate(CalendarDay(2026, 12, 5)));

      final operation = plan.operations.single;
      expect(operation.companions, hasLength(1));
      final feeAfter = (operation.companions.single as TransactionChange).after;
      expect(feeAfter.id, 't1-fee');
      expect(feeAfter.occurredOn, CalendarDay(2026, 12, 5));
    });

    test('the day it already has is skipped', () {
      final snapshot = _snapshot([_expense('e1')]);

      final plan = _plan(snapshot, ['e1'], BulkDate(fixedDay));

      expect(_reasons(plan), [BulkSkipReason.unchanged]);
    });
  });

  group('planBulkEdit: note and tags', () {
    test('replace the note and the tags, trimmed and without repeats', () {
      final snapshot = _snapshot([_expense('e1', note: 'cũ')]);

      final note = _plan(snapshot, ['e1'], const BulkNote('  mới '));
      final tags = _plan(snapshot, [
        'e1',
      ], const BulkTags([' a ', '', 'b', 'a']));

      expect(
        (note.operations.single.primary as TransactionChange).after.note,
        'mới',
      );
      expect((tags.operations.single.primary as TransactionChange).after.tags, [
        'a',
        'b',
      ]);
    });
  });

  group('private funds and gone transactions', () {
    test("another member's private fund is skipped by every change", () {
      final snapshot = _snapshot([
        transfer(
          't1',
          amount: vnd(5000),
          from: owned('vi'),
          to: const AccountRef.privateFundOf('m2'),
          createdBy: 'u2',
        ),
        _expense('e1'),
      ]);

      final edit = _plan(snapshot, ['t1', 'e1'], const BulkNote('x'));
      final delete = planBulkDelete(
        snapshot: snapshot,
        ids: ['t1', 'e1'],
        uid: 'u1',
      );

      expect(edit.skipped, [const BulkSkip('t1', BulkSkipReason.privateFund)]);
      expect(delete.skipped, [
        const BulkSkip('t1', BulkSkipReason.privateFund),
      ]);
      expect(delete.appliedIds, ['e1']);
    });

    test('the creator of a transfer with a private fund may change it', () {
      final snapshot = _snapshot([
        transfer(
          't1',
          amount: vnd(5000),
          from: owned('vi'),
          to: const AccountRef.privateFundOf('m2'),
        ),
      ]);

      final plan = _plan(snapshot, ['t1'], const BulkNote('x'));

      expect(plan.appliedIds, ['t1']);
    });

    test('a missing or deleted transaction is unavailable', () {
      final snapshot = _snapshot([
        expense('gone', amount: vnd(1), deletedAt: DateTime.utc(2026)),
      ]);

      final plan = _plan(snapshot, ['gone', 'nothing'], const BulkNote('x'));

      expect(_reasons(plan), [
        BulkSkipReason.unavailable,
        BulkSkipReason.unavailable,
      ]);
    });
  });

  group('BulkEditTransactions', () {
    late _Env env;

    setUp(() async {
      env = _Env([
        _expense('e1', note: 'a'),
        _expense('e2', note: 'b'),
        income('i1', amount: vnd(5000), account: owned('vi')),
        transfer(
          't1',
          amount: vnd(5000),
          from: owned('vi'),
          to: owned('bank'),
          occurredAt: _at,
        ),
        fee(
          't1-fee',
          transferId: 't1',
          amount: vnd(1000),
          account: owned('vi'),
          occurredAt: _at,
        ),
      ]);
      await env.loaded();
    });

    test('writes the change to every valid transaction, each with one edit '
        'history entry, and reports the skipped one', () async {
      final result = await env.useCase.edit(
        snapshot: env.snapshot,
        ids: ['e1', 'e2', 'i1'],
        change: const BulkCategory('travel'),
      );

      final plan = (result as Ok<BulkPlan, Failure>).value;
      expect(plan.changedCount, 2);
      expect(plan.skippedCount, 1);
      expect((env.stored('e1') as Expense).categoryId, 'travel');
      expect((env.stored('e2') as Expense).categoryId, 'travel');
      expect((env.stored('i1') as Income).categoryId, 'salary');
      // One edit history entry for each changed transaction, none for the
      // skipped one.
      final entries = [
        for (final path in env.server.paths)
          if (path.contains('/history/')) env.server.document(path)!,
      ];
      expect(entries, hasLength(2));
      expect(entries.map((entry) => entry['transaction_id']).toSet(), {
        'e1',
        'e2',
      });
    });

    test('the date of a transfer moves its fee in the same write', () async {
      final result = await env.useCase.edit(
        snapshot: env.snapshot,
        ids: ['t1'],
        change: BulkDate(CalendarDay(2026, 12, 5)),
      );

      expect(result.isOk, isTrue);
      expect(env.stored('t1').occurredOn, CalendarDay(2026, 12, 5));
      expect(env.stored('t1-fee').occurredOn, CalendarDay(2026, 12, 5));
      expect(env.stored('t1').occurredAt, env.stored('t1-fee').occurredAt);
    });

    test('a move to another account of the same currency', () async {
      final result = await env.useCase.edit(
        snapshot: env.snapshot,
        ids: ['e1', 'i1'],
        change: const BulkAccount('bank'),
      );

      expect(result.isOk, isTrue);
      expect((env.stored('e1') as Expense).account, owned('bank'));
      expect((env.stored('i1') as Income).account, owned('bank'));
    });

    test('delete is soft: income, expense and a transfer with its fee '
        'go to the trash', () async {
      final result = await env.useCase.delete(
        snapshot: env.snapshot,
        ids: ['e1', 'i1', 't1'],
      );

      final plan = (result as Ok<BulkPlan, Failure>).value;
      expect(plan.changedCount, 3);
      expect(env.stored('e1').deletedAt, isNotNull);
      expect(env.stored('i1').deletedAt, isNotNull);
      expect(env.stored('t1').deletedAt, isNotNull);
      expect(env.stored('t1-fee').deletedAt, isNotNull);
      expect(env.stored('e2').deletedAt, isNull);
    });

    test('nothing to change writes nothing and is not an error', () async {
      final result = await env.useCase.edit(
        snapshot: env.snapshot,
        ids: ['t1'],
        change: const BulkCategory('food'),
      );

      final plan = (result as Ok<BulkPlan, Failure>).value;
      expect(plan.changedCount, 0);
      expect(plan.skipReasons, [BulkSkipReason.transfer]);
    });

    test('a failing writer returns the failure and the plan is not '
        'reported as done', () async {
      const failing = BulkEditTransactions(_FailingWriter(), uid: 'u1');

      final result = await failing.delete(snapshot: env.snapshot, ids: ['e1']);

      expect(result, isA<Err<BulkPlan, Failure>>());
      expect(env.stored('e1').deletedAt, isNull);
    });
  });
}
