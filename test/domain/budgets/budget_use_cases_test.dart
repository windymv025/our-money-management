import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/budgets/budget_use_cases.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

/// Counts the writes it passes on.
final class _CountingWriter implements LedgerWriter {
  new(this._inner);

  final LedgerWriter _inner;
  int writes = 0;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) {
    writes++;
    return _inner.write(operations);
  }
}

/// The use cases on a memory backend, through the app's optimistic writer,
/// with categories already on the server.
final class _Env {
  new() {
    for (final c in [
      category('food', name: 'Chợ'),
      category('fuel', name: 'Xăng'),
      category('market', name: 'Đi chợ', parentId: 'food'),
      category('salary', name: 'Lương', kind: CategoryKind.income),
      category('gone', name: 'Cũ', deletedAt: fixedMoment),
    ]) {
      seedCategory(server, c, householdId: 'h1');
    }
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    writer = _CountingWriter(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
    );
    useCases = BudgetUseCases(writer);
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final _CountingWriter writer;
  late final BudgetUseCases useCases;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  LedgerSnapshot get snapshot => store.current.snapshot;

  Future<Result<void, Failure>> set(
    String categoryId,
    String label,
    int minor,
  ) => useCases.set(
    snapshot: snapshot,
    categoryId: categoryId,
    periodLabel: label,
    amount: vnd(minor),
  );

  Iterable<String> get budgetPaths =>
      server.paths.where((path) => path.contains('/budgets/'));
}

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('SetBudget', () {
    test('first set: one document under the ID of the pair', () async {
      final result = await env.set('food', '2026-12', 5000000);
      expect(result.isOk, isTrue, reason: '$result');
      final id = budgetId('food', '2026-12');
      expect(env.budgetPaths, ['households/h1/budgets/$id']);
      final doc = env.server.document('households/h1/budgets/$id')!;
      expect(doc['category_id'], 'food');
      expect(doc['period_label'], '2026-12');
      expect(doc['amount'], 5000000);
      expect(doc['currency'], 'VND');
      expect(doc['created_by'], 'u1');
      expect(doc['deleted_at'], isNull);
      expect(doc['write_op'], 'create');
      expect(
        env.snapshot.budget(id)!.amount,
        vnd(5000000),
        reason: 'shown at once',
      );
    });

    test('the same pair again updates the same document', () async {
      await env.set('food', '2026-12', 5000000);
      final result = await env.set('food', '2026-12', 6000000);
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.budgetPaths, hasLength(1));
      final id = budgetId('food', '2026-12');
      expect(env.snapshot.budget(id)!.amount, vnd(6000000));
      expect(
        env.server.document('households/h1/budgets/$id')!['write_op'],
        'update',
      );
    });

    test('the same amount writes nothing', () async {
      await env.set('food', '2026-12', 5000000);
      final writes = env.writer.writes;
      final result = await env.set('food', '2026-12', 5000000);
      expect(result.isOk, isTrue);
      expect(env.writer.writes, writes);
    });

    test(
      'saving a copied limit makes a document for the new period only',
      () async {
        await env.set('food', '2026-12', 5000000);
        await env.set('food', '2027-01', 6000000);
        expect(env.budgetPaths, hasLength(2));
        expect(
          env.snapshot.budget(budgetId('food', '2026-12'))!.amount,
          vnd(5000000),
        );
        expect(
          env.snapshot.budget(budgetId('food', '2027-01'))!.amount,
          vnd(6000000),
        );
      },
    );

    test('refuses an amount of 0 or less', () async {
      for (final minor in [0, -1, -5000000]) {
        final result = await env.set('food', '2026-12', minor);
        expect(result, isA<Err<void, Failure>>(), reason: '$minor');
        expect((result as Err<void, Failure>).error, isA<InvalidDataFailure>());
      }
      expect(env.budgetPaths, isEmpty);
    });

    test('refuses a label that is not YYYY-MM', () async {
      for (final label in ['', '2026-1', '2026-13', '2026-12-01', 'x']) {
        final result = await env.set('food', label, 1000);
        expect(result.isErr, isTrue, reason: label);
      }
      expect(env.budgetPaths, isEmpty);
    });

    test('refuses a subcategory', () async {
      final result = await env.set('market', '2026-12', 1000);
      expect(result.isErr, isTrue);
      expect(env.budgetPaths, isEmpty);
    });

    test(
      'refuses an income category, a deleted one and an unknown one',
      () async {
        for (final id in ['salary', 'gone', 'nope']) {
          final result = await env.set(id, '2026-12', 1000);
          expect(result, isA<Err<void, Failure>>(), reason: id);
          expect(
            (result as Err<void, Failure>).error,
            isA<InvalidDataFailure>(),
          );
        }
        expect(env.budgetPaths, isEmpty);
      },
    );
  });

  group('effectiveBudget', () {
    LedgerSnapshot snapshotOf(List<Budget> budgets) =>
        LedgerSnapshot(budgets: budgets);

    test('a period with its own limit uses it, not copied', () {
      final snapshot = snapshotOf([
        budget('food', '2026-11', amount: vnd(4000000)),
        budget('food', '2026-12', amount: vnd(5000000)),
      ]);
      expect(effectiveBudget(snapshot, 'food', '2026-12'), (
        amount: vnd(5000000),
        copied: false,
      ));
    });

    test('a new period copies the previous one, without a document', () {
      final snapshot = snapshotOf([budget('food', '2026-12')]);
      expect(effectiveBudget(snapshot, 'food', '2027-01'), (
        amount: vnd(5000000),
        copied: true,
      ));
      expect(snapshot.budget(budgetId('food', '2027-01')), isNull);
    });

    test('a gap takes the nearest earlier label', () {
      final snapshot = snapshotOf([
        budget('food', '2026-08', amount: vnd(1000000)),
        budget('food', '2026-10', amount: vnd(3000000)),
      ]);
      expect(effectiveBudget(snapshot, 'food', '2026-12'), (
        amount: vnd(3000000),
        copied: true,
      ));
    });

    test('a later period never leaks back', () {
      final snapshot = snapshotOf([budget('food', '2027-02')]);
      expect(effectiveBudget(snapshot, 'food', '2026-12'), isNull);
    });

    test('a deleted budget and another category are ignored', () {
      final snapshot = snapshotOf([
        budget('food', '2026-12', deletedAt: fixedMoment),
        budget('fuel', '2026-12', amount: vnd(900000)),
        budget('food', '2026-10', amount: vnd(3000000)),
      ]);
      expect(effectiveBudget(snapshot, 'food', '2026-12'), (
        amount: vnd(3000000),
        copied: true,
      ));
      expect(effectiveBudget(snapshot, 'other', '2026-12'), isNull);
    });

    test('nothing set gives null', () {
      expect(effectiveBudget(LedgerSnapshot(), 'food', '2026-12'), isNull);
    });

    test('changing the period start day keeps every saved limit', () {
      // The label is the month of the first day, so a period that starts
      // on another day of the same month keeps its budget.
      final snapshot = snapshotOf([budget('food', '2026-12')]);
      expect(effectiveBudget(snapshot, 'food', '2026-12')!.copied, isFalse);
    });
  });

  group('liveBudgets and ownBudget', () {
    test('liveBudgets leaves out deleted ones, ordered by label', () {
      final snapshot = LedgerSnapshot(
        budgets: [
          budget('food', '2027-01'),
          budget('food', '2026-12', deletedAt: fixedMoment),
          budget('fuel', '2026-11'),
        ],
      );
      expect(liveBudgets(snapshot).map((b) => b.periodLabel), [
        '2026-11',
        '2027-01',
      ]);
    });

    test('ownBudget is the live budget of exactly that label', () {
      final snapshot = LedgerSnapshot(
        budgets: [
          budget('food', '2026-12'),
          budget('fuel', '2026-12', deletedAt: fixedMoment),
        ],
      );
      expect(ownBudget(snapshot, 'food', '2026-12'), isNotNull);
      expect(ownBudget(snapshot, 'food', '2027-01'), isNull);
      expect(ownBudget(snapshot, 'fuel', '2026-12'), isNull);
    });
  });

  group('validateBudget', () {
    test('needs a category, a label and an amount above 0', () {
      Budget of({
        String category = 'food',
        String label = '2026-12',
        int minor = 1,
      }) => Budget(
        id: 'b',
        categoryId: category,
        periodLabel: label,
        amount: Money(minor, 'VND'),
      );
      expect(validateBudget(of()).isOk, isTrue);
      expect(validateBudget(of(category: '')).isErr, isTrue);
      expect(validateBudget(of(label: '2026-1')).isErr, isTrue);
      expect(validateBudget(of(minor: 0)).isErr, isTrue);
      expect(validateBudget(of(minor: -3)).isErr, isTrue);
    });
  });
}
