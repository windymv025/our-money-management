import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

final DateTime _gone = DateTime.utc(2026, 11);

Map<String, Category> _byId(List<Category> categories) => {
  for (final category in categories) category.id: category,
};

/// Records every call it passes on.
final class _RecordingWriter implements LedgerWriter {
  new(this._inner);

  final LedgerWriter _inner;
  final List<List<LedgerOperation>> calls = [];

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) {
    calls.add(operations);
    return _inner.write(operations);
  }
}

/// The use cases on a memory backend with documents seeded first.
final class _Env {
  new({required void Function(MemoryLedgerServer server) seed}) {
    seed(server);
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    writer = _RecordingWriter(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
    );
    useCases = CategoryUseCases(writer, householdId: 'h1');
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final _RecordingWriter writer;
  late final CategoryUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  Map<String, Object?>? doc(String id) =>
      server.document('households/h1/categories/$id');

  Future<void> dispose() => store.dispose();
}

_Env _env({
  List<Transaction> transactions = const [],
  List<Category>? categories,
}) => _Env(
  seed: (server) {
    seedAccount(server, account('A'), householdId: 'h1');
    for (final category in categories ?? _defaultCategories) {
      seedCategory(server, category, householdId: 'h1');
    }
    for (final transaction in transactions) {
      seedTransaction(server, transaction, householdId: 'h1');
    }
  },
);

final List<Category> _defaultCategories = [
  category('food', name: 'Ăn uống'),
  category('coffee', name: 'Cà phê', parentId: 'food'),
  category('lunch', name: 'Ăn trưa', parentId: 'food', sortOrder: 1),
  category('home', name: 'Nhà', sortOrder: 1),
  category('salary', name: 'Lương', kind: CategoryKind.income),
  category('wage', name: 'Công', kind: CategoryKind.income),
  category('hid', name: 'Ẩn', hidden: true),
];

void main() {
  group('effectiveCategoryId', () {
    test('a live category, an unknown ID and a deleted one with no receiver '
        'stand for themselves', () {
      final map = _byId([category('A'), category('B', deletedAt: _gone)]);
      expect(effectiveCategoryId('A', map), 'A');
      expect(effectiveCategoryId('B', map), 'B');
      expect(effectiveCategoryId('X', map), 'X');
    });

    test('follows a chain A to B to C', () {
      final map = _byId([
        category('A', deletedAt: _gone, replacedBy: 'B'),
        category('B', deletedAt: _gone, replacedBy: 'C'),
        category('C'),
      ]);
      expect(effectiveCategoryId('A', map), 'C');
      expect(effectiveCategoryId('B', map), 'C');
    });

    test('stops at the last category it can read: a missing receiver, a '
        'loop, a chain longer than 10', () {
      final missing = _byId([category('A', deletedAt: _gone, replacedBy: 'Z')]);
      expect(effectiveCategoryId('A', missing), 'A');
      final loop = _byId([
        category('A', deletedAt: _gone, replacedBy: 'B'),
        category('B', deletedAt: _gone, replacedBy: 'A'),
      ]);
      expect(effectiveCategoryId('A', loop), 'B');
      expect(effectiveCategoryId('B', loop), 'A');
      final long = _byId([
        for (var i = 0; i < 15; i++)
          category('c$i', deletedAt: _gone, replacedBy: 'c${i + 1}'),
        category('c15'),
      ]);
      expect(effectiveCategoryId('c0', long), 'c10');
    });

    test('a live category that names a receiver is not followed', () {
      final map = _byId([category('A', replacedBy: 'B'), category('B')]);
      expect(effectiveCategoryId('A', map), 'A');
    });
  });

  group('isSystemCategory', () {
    test('only the balance adjustment category of the household', () {
      final system = category(
        adjustmentCategoryId('h1', CategoryKind.expense),
        hidden: true,
      );
      expect(isSystemCategory('h1', system), isTrue);
      expect(isSystemCategory('h2', system), isFalse);
      expect(isSystemCategory('h1', category('food')), isFalse);
    });
  });

  group('categoryDeletionImpact and replacementChoices', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      categories: [
        ..._defaultCategories,
        category('old', name: 'Cũ', deletedAt: _gone, replacedBy: 'coffee'),
      ],
      transactions: [
        expense('t1', amount: vnd(10), categoryId: 'coffee'),
        expense('t2', amount: vnd(20), categoryId: 'lunch'),
        // In the trash and filed under a deleted category that coffee took
        // over: counted.
        expense(
          't3',
          amount: vnd(30),
          categoryId: 'old',
          deletedAt: fixedMoment,
        ),
        expense('t4', amount: vnd(40), categoryId: 'home'),
        income('t5', amount: vnd(50)),
      ],
      templates: [
        template('tpl', categoryId: 'coffee'),
        template('tplGone', categoryId: 'coffee', deletedAt: fixedMoment),
      ],
      recurringRules: [recurringRule('rule', categoryId: 'lunch')],
    );

    test('counts the category, its subcategories and what was moved to it', () {
      final impact = categoryDeletionImpact(snapshot, 'food');
      expect(impact.transactionCount, 3);
      expect(impact.children.map((c) => c.id), ['coffee', 'lunch']);
      expect(impact.templateCount, 1);
      expect(impact.recurringRuleCount, 1);
      expect(categoryDeletionImpact(snapshot, 'coffee').transactionCount, 2);
      expect(categoryDeletionImpact(snapshot, 'home').transactionCount, 1);
      expect(categoryDeletionImpact(snapshot, 'hid').transactionCount, 0);
      expect(impact.toString(), isNot(contains('Ăn')));
    });

    test('the choices: live, shown, same kind, not itself nor its '
        'children', () {
      List<String> ids(String id) => [
        for (final c in replacementChoices(snapshot, id)) c.id,
      ];
      expect(ids('food'), ['home']);
      expect(ids('coffee'), ['food', 'lunch', 'home']);
      expect(ids('home'), ['food', 'coffee', 'lunch']);
      expect(ids('salary'), ['wage']);
      expect(replacementChoices(snapshot, 'nope'), isEmpty);
    });

    test('a subcategory of a hidden parent is not a choice', () {
      final hiddenParent = LedgerSnapshot(
        categories: [
          category('p', hidden: true),
          category('k', parentId: 'p'),
          category('x'),
          category('y'),
        ],
      );
      expect(
        [for (final c in replacementChoices(hiddenParent, 'x')) c.id],
        ['y'],
      );
    });
  });

  group('categoryLabel', () {
    test('a deleted category nobody took over gets the suffix', () {
      final snapshot = LedgerSnapshot(
        categories: [
          category('A', name: 'Một', deletedAt: _gone),
          category('B', name: 'Hai', deletedAt: _gone, replacedBy: 'C'),
          category('C', name: 'Ba'),
        ],
      );
      expect(categoryLabel(snapshot, 'A'), 'Một');
      expect(categoryLabel(snapshot, 'A', deletedSuffix: ' (x)'), 'Một (x)');
      expect(categoryLabel(snapshot, 'B', deletedSuffix: ' (x)'), 'Hai');
      expect(categoryLabel(snapshot, 'C', deletedSuffix: ' (x)'), 'Ba');
      expect(categoryOwnName(snapshot, 'A', deletedSuffix: ' (x)'), 'Một (x)');
    });
  });

  group('isKeptCategory', () {
    test('the same category stays unless it is deleted', () {
      final snapshot = LedgerSnapshot(
        categories: [
          category('A'),
          category('D', deletedAt: _gone),
        ],
      );
      expect(isKeptCategory(snapshot, 'A', 'A'), isTrue);
      expect(isKeptCategory(snapshot, 'D', 'D'), isFalse);
      expect(isKeptCategory(snapshot, 'A', 'D'), isFalse);
      expect(isKeptCategory(snapshot, 'Z', 'Z'), isTrue);
      expect(isKeptCategory(snapshot, null, null), isTrue);
    });
  });

  group('DeleteCategory and RestoreCategory', () {
    test(
      'an empty category: one write, a plain delete with no receiver',
      () async {
        final env = _env();
        addTearDown(env.dispose);
        await env.loaded();
        final result = await env.useCases.delete(env.snapshot, 'home');
        expect(result, const Ok<void, Failure>(null));
        expect(env.writer.calls, hasLength(1));
        expect(env.writer.calls.single, hasLength(1));
        expect(env.snapshot.category('home')!.deletedAt, isNotNull);
        expect(env.doc('home')!['replaced_by'], isNull);
        expect(env.doc('home')!['write_op'], 'delete');
      },
    );

    test(
      'with transactions it needs a receiver; one batch, nothing of the '
      'transactions is written, the report adds them to the receiver',
      () async {
        final env = _env(
          transactions: [
            expense('t1', amount: vnd(100), categoryId: 'coffee'),
            expense('t2', amount: vnd(50), categoryId: 'home'),
          ],
        );
        addTearDown(env.dispose);
        await env.loaded();
        final before = incomeExpenseTotals(
          env.snapshot,
          from: CalendarDay(2026, 11, 1),
          to: CalendarDay(2026, 11, 30),
          mainCurrency: 'VND',
        );
        expect(
          await env.useCases.delete(env.snapshot, 'coffee'),
          const Err<void, Failure>(InvalidDataFailure()),
        );
        expect(env.writer.calls, isEmpty);
        final tx1 = env.server.document('households/h1/transactions/t1');
        expect(
          await env.useCases.delete(env.snapshot, 'coffee', replacedBy: 'food'),
          const Ok<void, Failure>(null),
        );
        expect(env.writer.calls, hasLength(1));
        expect(env.doc('coffee')!['replaced_by'], 'food');
        expect(env.doc('coffee')!['deleted_at'], isNotNull);
        expect(
          env.server.document('households/h1/transactions/t1'),
          tx1,
          reason: 'the transaction is not written',
        );
        final snapshot = env.snapshot;
        expect(
          (snapshot.transaction('t1')! as Expense).categoryId,
          'food',
          reason: 'the store resolves the category',
        );
        expect(snapshot.storedCategoryIds['t1'], 'coffee');
        final after = incomeExpenseTotals(
          snapshot,
          from: CalendarDay(2026, 11, 1),
          to: CalendarDay(2026, 11, 30),
          mainCurrency: 'VND',
        );
        expect(after, before);
        final breakdown = categoryBreakdown(
          snapshot,
          from: CalendarDay(2026, 11, 1),
          to: CalendarDay(2026, 11, 30),
          mainCurrency: 'VND',
          kind: CategoryKind.expense,
          subcategories: false,
        );
        expect(breakdown.rows.map((r) => (r.categoryId, r.amount)), [
          ('food', 100),
          ('home', 50),
        ]);
      },
    );

    test(
      'a parent goes with its subcategories in one batch with one '
      'deletedAt, all naming the same receiver; undo brings them back',
      () async {
        final env = _env(
          transactions: [expense('t1', amount: vnd(5), categoryId: 'lunch')],
        );
        addTearDown(env.dispose);
        await env.loaded();
        expect(
          await env.useCases.delete(env.snapshot, 'food', replacedBy: 'home'),
          const Ok<void, Failure>(null),
        );
        expect(env.writer.calls, hasLength(1));
        expect(env.writer.calls.single, hasLength(3));
        final deletedAt = env.doc('food')!['deleted_at'];
        expect(deletedAt, isNotNull);
        for (final id in ['food', 'coffee', 'lunch']) {
          expect(env.doc(id)!['deleted_at'], deletedAt, reason: id);
          expect(env.doc(id)!['replaced_by'], 'home', reason: id);
        }
        expect((env.snapshot.transaction('t1')! as Expense).categoryId, 'home');

        expect(
          await env.useCases.restore(env.snapshot, 'food'),
          const Ok<void, Failure>(null),
        );
        expect(env.writer.calls, hasLength(2));
        for (final id in ['food', 'coffee', 'lunch']) {
          expect(env.doc(id)!['deleted_at'], isNull, reason: id);
          expect(env.doc(id)!['replaced_by'], isNull, reason: id);
          expect(env.doc(id)!['write_op'], 'restore', reason: id);
        }
        expect(
          (env.snapshot.transaction('t1')! as Expense).categoryId,
          'lunch',
        );
        expect(env.snapshot.storedCategoryIds, isEmpty);
      },
    );

    test('a category with more subcategories than one batch holds is deleted '
        'and restored whole', () async {
      final kids = [for (var i = 0; i < 12; i++) 'k$i'];
      final env = _env(
        transactions: [expense('t1', amount: vnd(5), categoryId: 'k11')],
        categories: [
          category('p', name: 'Food'),
          category('home', name: 'Nhà'),
          for (final id in kids) category(id, name: id, parentId: 'p'),
        ],
      );
      addTearDown(env.dispose);
      await env.loaded();
      expect(
        await env.useCases.delete(env.snapshot, 'p', replacedBy: 'home'),
        const Ok<void, Failure>(null),
      );
      final deletedAt = env.doc('p')!['deleted_at'];
      expect(deletedAt, isNotNull);
      for (final id in kids) {
        expect(env.doc(id)!['deleted_at'], deletedAt, reason: id);
        expect(env.doc(id)!['replaced_by'], 'home', reason: id);
      }
      expect((env.snapshot.transaction('t1')! as Expense).categoryId, 'home');

      expect(
        await env.useCases.restore(env.snapshot, 'p'),
        const Ok<void, Failure>(null),
      );
      for (final id in ['p', ...kids]) {
        expect(env.doc(id)!['deleted_at'], isNull, reason: id);
      }
      expect((env.snapshot.transaction('t1')! as Expense).categoryId, 'k11');
    });

    test('restore brings back only the batch: a subcategory deleted earlier '
        'stays deleted', () async {
      final env = _env(
        categories: [
          category('p', name: 'Cha'),
          category('k1', parentId: 'p', deletedAt: _gone),
          category('k2', parentId: 'p'),
        ],
      );
      addTearDown(env.dispose);
      await env.loaded();
      await env.useCases.delete(env.snapshot, 'p');
      expect(env.writer.calls.single, hasLength(2));
      await env.useCases.restore(env.snapshot, 'p');
      expect(env.snapshot.category('p')!.deletedAt, isNull);
      expect(env.snapshot.category('k2')!.deletedAt, isNull);
      expect(env.snapshot.category('k1')!.deletedAt, _gone);
    });

    test('a chain A to B to C shows the transactions of A under C', () async {
      final env = _env(
        transactions: [expense('t1', amount: vnd(5), categoryId: 'home')],
        categories: [
          category('home', name: 'Nhà'),
          category('b', name: 'B'),
          category('c', name: 'C'),
        ],
      );
      addTearDown(env.dispose);
      await env.loaded();
      await env.useCases.delete(env.snapshot, 'home', replacedBy: 'b');
      expect((env.snapshot.transaction('t1')! as Expense).categoryId, 'b');
      await env.useCases.delete(env.snapshot, 'b', replacedBy: 'c');
      expect((env.snapshot.transaction('t1')! as Expense).categoryId, 'c');
      expect(env.snapshot.storedCategoryIds['t1'], 'home');
    });

    test('templates and recurring rules follow the receiver too', () async {
      final env = _Env(
        seed: (server) {
          seedAccount(server, account('A'), householdId: 'h1');
          for (final c in [
            category('home', name: 'Nhà'),
            category('b', name: 'B'),
          ]) {
            seedCategory(server, c, householdId: 'h1');
          }
          seedTemplate(
            server,
            template('tpl', accountId: 'A', categoryId: 'home'),
            householdId: 'h1',
          );
          seedRecurringRule(
            server,
            recurringRule('rule', accountId: 'A', categoryId: 'home'),
            householdId: 'h1',
          );
        },
      );
      addTearDown(env.dispose);
      await env.loaded();
      await env.useCases.delete(env.snapshot, 'home', replacedBy: 'b');
      expect(env.snapshot.template('tpl')!.categoryId, 'b');
      expect(env.snapshot.recurringRule('rule')!.categoryId, 'b');
    });

    test('refused: a system category, none, deleted, a bad receiver; nothing '
        'is written', () async {
      final systemId = adjustmentCategoryId('h1', CategoryKind.expense);
      final env = _env(
        categories: [
          ..._defaultCategories,
          category(systemId, name: 'Điều chỉnh số dư', hidden: true),
          category('gone', name: 'Cũ', deletedAt: _gone),
        ],
      );
      addTearDown(env.dispose);
      await env.loaded();
      Future<Result<void, Failure>> delete(String id, {String? to}) =>
          env.useCases.delete(env.snapshot, id, replacedBy: to);
      const invalid = Err<void, Failure>(InvalidDataFailure());
      expect(await delete(systemId), invalid);
      expect(await delete('nope'), const Err<void, Failure>(NotFoundFailure()));
      expect(await delete('gone'), invalid);
      // Receivers: itself, its child, another kind, hidden, deleted, none.
      expect(await delete('food', to: 'food'), invalid);
      expect(await delete('food', to: 'coffee'), invalid);
      expect(await delete('home', to: 'salary'), invalid);
      expect(await delete('home', to: 'hid'), invalid);
      expect(await delete('home', to: 'gone'), invalid);
      expect(await delete('home', to: 'nope'), invalid);
      expect(env.writer.calls, isEmpty);
      expect(
        await env.useCases.restore(env.snapshot, 'home'),
        invalid,
        reason: 'not deleted',
      );
      expect(
        await env.useCases.restore(env.snapshot, 'nope'),
        const Err<void, Failure>(NotFoundFailure()),
      );
    });

    test('the memory server refuses a receiver deleted in the same batch '
        'and a receiver of another kind', () async {
      final env = _env();
      addTearDown(env.dispose);
      await env.loaded();
      final snapshot = env.snapshot;
      Future<bool> taken(List<LedgerOperation> operations) async {
        final result = await env.writer.write(operations);
        final batches = (result as Ok<List<LedgerBatch>, Failure>).value;
        for (final batch in batches) {
          if ((await batch.confirmed).isErr) return false;
        }
        return true;
      }

      expect(
        await taken([
          LedgerOperation(
            CategoryChange.delete(
              snapshot.category('home')!.copyWith(replacedBy: 'food'),
            ),
          ),
          LedgerOperation(CategoryChange.delete(snapshot.category('lunch')!)),
          LedgerOperation(CategoryChange.delete(snapshot.category('coffee')!)),
          LedgerOperation(CategoryChange.delete(snapshot.category('food')!)),
        ]),
        isFalse,
        reason: 'food is deleted in the same batch',
      );
      expect(env.doc('home')!['deleted_at'], isNull);
      expect(
        await taken([
          LedgerOperation(
            CategoryChange.delete(
              snapshot.category('lunch')!.copyWith(replacedBy: 'salary'),
            ),
          ),
        ]),
        isFalse,
        reason: 'another kind',
      );
      // An update never carries a receiver: the writer writes null.
      expect(
        await taken([
          LedgerOperation(
            CategoryChange.update(
              before: snapshot.category('home')!,
              after: snapshot.category('home')!.copyWith(replacedBy: 'food'),
            ),
          ),
        ]),
        isTrue,
      );
      expect(env.doc('home')!['replaced_by'], isNull);
      expect(
        await taken([
          LedgerOperation(
            CategoryChange.delete(
              snapshot.category('wage')!.copyWith(replacedBy: 'salary'),
            ),
          ),
        ]),
        isTrue,
      );
      expect(env.doc('wage')!['replaced_by'], 'salary');
    });

    test('a transaction under a deleted category nobody took over keeps its '
        'name with the suffix and an edit may not keep it', () async {
      final env = _env(
        transactions: [expense('t1', amount: vnd(5), categoryId: 'home')],
        categories: [
          category('home', name: 'Nhà', deletedAt: _gone),
          category('food', name: 'Ăn uống'),
        ],
      );
      addTearDown(env.dispose);
      await env.loaded();
      expect((env.snapshot.transaction('t1')! as Expense).categoryId, 'home');
      expect(env.snapshot.storedCategoryIds, isEmpty);
      expect(isKeptCategory(env.snapshot, 'home', 'home'), isFalse);
      expect(
        categoryLabel(env.snapshot, 'home', deletedSuffix: ' (đã xoá)'),
        'Nhà (đã xoá)',
      );
    });
  });

  group('fees', () {
    test('the fee category is not offered by default once "Phí" is '
        'deleted', () {
      final live = LedgerSnapshot(
        categories: [
          category('fee', name: 'Phí'),
          category('other'),
        ],
      );
      final deleted = LedgerSnapshot(
        categories: [
          category('fee', name: 'Phí', deletedAt: _gone),
          category('other'),
        ],
      );
      expect(defaultFeeCategoryId(live, subcategoriesEnabled: true), 'fee');
      expect(defaultFeeCategoryId(deleted, subcategoriesEnabled: true), isNull);
    });
  });
}
