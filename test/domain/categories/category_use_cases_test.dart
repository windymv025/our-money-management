import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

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

/// The use cases on a memory backend, through the app's optimistic writer.
final class _Env {
  new() {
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
    var count = 0;
    useCases = CategoryUseCases(writer, newId: () => 'id${++count}');
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final _RecordingWriter writer;
  late final CategoryUseCases useCases;

  LedgerSnapshot get snapshot => store.current.snapshot;

  Map<String, Object?>? doc(String id) =>
      server.document('households/h1/categories/$id');

  /// The categories of the last write.
  List<CategoryChange> get lastChanges => [
    for (final operation in writer.calls.last)
      for (final change in operation.changes) change as CategoryChange,
  ];

  Future<Result<void, Failure>> save(
    String name, {
    CategoryKind kind = CategoryKind.expense,
    String? parentId,
    bool hidden = false,
    String? icon,
    String? categoryId,
  }) => useCases.save(
    snapshot: snapshot,
    draft: CategoryDraft(
      kind: kind,
      name: name,
      parentId: parentId,
      hidden: hidden,
      icon: icon,
    ),
    categoryId: categoryId,
  );

  /// Creates a category and returns its ID.
  Future<String> create(
    String name, {
    CategoryKind kind = CategoryKind.expense,
    String? parentId,
  }) async {
    expect(
      await save(name, kind: kind, parentId: parentId),
      const Ok<void, Failure>(null),
    );
    return lastChanges.single.after.id;
  }

  Category category(String id) => snapshot.category(id)!;
}

void main() {
  late _Env env;

  setUp(() => env = _Env());
  tearDown(() => env.store.dispose());

  group('SaveCategory', () {
    test(
      'saves the icon of a new category, changes it and clears it',
      () async {
        expect(
          await env.save('Ăn uống', icon: 'fork-knife'),
          const Ok<void, Failure>(null),
        );
        final id = env.lastChanges.single.after.id;
        expect(env.category(id).icon, 'fork-knife');
        expect(env.doc(id)!['icon'], 'fork-knife');

        await env.save('Ăn uống', icon: 'bus', categoryId: id);
        expect(env.category(id).icon, 'bus');
        await env.save('Ăn uống', categoryId: id);
        expect(env.category(id).icon, isNull);
        expect(env.doc(id)!['icon'], isNull);
      },
    );

    test('refuses an icon key of the wrong shape and writes nothing', () async {
      final writes = env.writer.calls.length;
      for (final icon in ['', 'Fork', 'fork_knife', 'a b', 'a' * 41]) {
        expect(
          await env.save('Ăn uống', icon: icon),
          const Err<void, Failure>(InvalidDataFailure()),
        );
      }
      expect(env.writer.calls.length, writes);
      expect(
        await env.save('Ăn uống', icon: 'a' * 40),
        const Ok<void, Failure>(null),
      );
    });

    test('creates a top-level category last among the parents of its kind, '
        'with the write protocol', () async {
      final food = await env.create('  Ăn uống ');
      final home = await env.create('Nhà cửa');
      final salary = await env.create('Lương', kind: CategoryKind.income);

      expect(env.category(food).name, 'Ăn uống');
      expect(env.category(food).sortOrder, 0);
      expect(env.category(home).sortOrder, 1);
      expect(env.category(salary).sortOrder, 0);
      final doc = env.doc(home)!;
      expect(doc['kind'], 'expense');
      expect(doc['parent_id'], isNull);
      expect(doc['sort_order'], 1);
      expect(doc['hidden'], false);
      expect(doc['write_op'], 'create');
      expect(doc['created_by'], 'u1');
      expect(doc['write_id'], isA<String>());
    });

    test(
      'creates a subcategory last among the children of its parent',
      () async {
        final food = await env.create('Ăn uống');
        await env.create('Nhà cửa');
        final market = await env.create('Đi chợ', parentId: food);
        final coffee = await env.create('Cà phê', parentId: food);

        expect(env.category(market).parentId, food);
        expect(env.category(market).sortOrder, 0);
        expect(env.category(coffee).sortOrder, 1);
        expect(env.doc(market)!['parent_id'], food);
      },
    );

    test('moving to another parent puts it last there; to the top level, '
        'last among the parents', () async {
      final food = await env.create('Ăn uống');
      final home = await env.create('Nhà cửa');
      final market = await env.create('Đi chợ', parentId: food);
      await env.create('Điện', parentId: home);

      expect(
        await env.save('Đi chợ', parentId: home, categoryId: market),
        isA<Ok<void, Failure>>(),
      );
      expect(env.category(market).parentId, home);
      expect(env.category(market).sortOrder, 1);

      expect(
        await env.save('Đi chợ', categoryId: market),
        isA<Ok<void, Failure>>(),
      );
      expect(env.category(market).parentId, isNull);
      expect(env.category(market).sortOrder, 2);
    });

    test('an edit on the same level keeps the place; nothing changed writes '
        'nothing', () async {
      final food = await env.create('Ăn uống');
      await env.create('Nhà cửa');
      await env.save('Ăn uống ngoài', categoryId: food);
      expect(env.category(food).name, 'Ăn uống ngoài');
      expect(env.category(food).sortOrder, 0);

      final calls = env.writer.calls.length;
      expect(
        await env.save('Ăn uống ngoài', categoryId: food),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls, hasLength(calls));
    });

    test('a category with a live subcategory takes no parent', () async {
      final food = await env.create('Ăn uống');
      final home = await env.create('Nhà cửa');
      await env.create('Đi chợ', parentId: food);
      final calls = env.writer.calls.length;

      expect(
        await env.save('Ăn uống', parentId: home, categoryId: food),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.writer.calls, hasLength(calls));
      // Other edits still go.
      expect(
        await env.save('Ăn', categoryId: food),
        const Ok<void, Failure>(null),
      );
    });

    test('refuses a parent that is itself, a child, of the other kind or '
        'deleted, and an unknown parent', () async {
      final food = await env.create('Ăn uống');
      final market = await env.create('Đi chợ', parentId: food);
      final salary = await env.create('Lương', kind: CategoryKind.income);
      final other = await env.create('Khác');

      expect(
        await env.save('Khác', parentId: other, categoryId: other),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.save('X', parentId: market),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.save('X', parentId: salary),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.save('X', parentId: 'nope'),
        const Err<void, Failure>(NotFoundFailure()),
      );
    });

    test('refuses an empty or too long name and a change of kind; names may '
        'repeat', () async {
      final food = await env.create('Ăn uống');
      final calls = env.writer.calls.length;
      expect(
        await env.save('   '),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.save('a' * (categoryNameMaxLength + 1)),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(
        await env.save('Ăn uống', kind: CategoryKind.income, categoryId: food),
        const Err<void, Failure>(InvalidDataFailure()),
      );
      expect(env.writer.calls, hasLength(calls));
      expect(
        await env.save('a' * categoryNameMaxLength),
        const Ok<void, Failure>(null),
      );
      expect(await env.save('Ăn uống'), const Ok<void, Failure>(null));
    });

    test('a category shown as top-level because its parent link dangles or '
        'is nested takes a subcategory, which shows under it', () async {
      final gone = await env.create('Cũ');
      final orphan = await env.create('Mồ côi', parentId: gone);
      await env.writer.write([
        LedgerOperation(CategoryChange.delete(env.category(gone))),
      ]);
      final food = await env.create('Ăn uống');
      final market = await env.create('Đi chợ', parentId: food);
      // Written straight through the writer, as an older device might have:
      // under a subcategory, so it shows as top-level.
      await env.writer.write([
        LedgerOperation(
          CategoryChange.create(
            Category(
              id: 'nested',
              name: 'Lồng',
              kind: CategoryKind.expense,
              parentId: market,
            ),
          ),
        ),
      ]);
      final tops = [
        for (final node in categoryTree(
          env.snapshot,
          CategoryKind.expense,
        ).active)
          node.parent.id,
      ];
      expect(tops, containsAll([orphan, 'nested']));

      for (final parent in [orphan, 'nested']) {
        expect(
          parentChoices(
            env.snapshot,
            CategoryKind.expense,
          ).map((choice) => choice.id),
          contains(parent),
        );
        final child = await env.create('Con của $parent', parentId: parent);
        expect(parentOf(env.snapshot, env.category(child))?.id, parent);
        final node = categoryTree(
          env.snapshot,
          CategoryKind.expense,
        ).active.singleWhere((node) => node.parent.id == parent);
        expect(node.children.map((c) => c.id), [child]);
      }
    });

    test('an unknown category is NotFound', () async {
      expect(
        await env.save('X', categoryId: 'nope'),
        const Err<void, Failure>(NotFoundFailure()),
      );
    });
  });

  group('SetCategoryHidden', () {
    test('hiding a child takes it out of the pickers, keeps its label and '
        'writes only it', () async {
      final food = await env.create('Ăn uống');
      final market = await env.create('Đi chợ', parentId: food);

      expect(
        await env.useCases.setHidden(env.snapshot, market, hidden: true),
        const Ok<void, Failure>(null),
      );
      expect(env.lastChanges.map((c) => c.id), [market]);
      expect(env.doc(market)!['hidden'], true);
      final pickable = pickableCategories(
        env.snapshot,
        CategoryKind.expense,
        subcategoriesEnabled: true,
      );
      expect(pickable.single.children, isEmpty);
      expect(categoryLabel(env.snapshot, market), 'Ăn uống › Đi chợ');
      final tree = categoryTree(env.snapshot, CategoryKind.expense);
      expect(tree.hidden.single.category.id, market);
      expect(tree.hidden.single.parent?.id, food);
    });

    test('hiding a parent takes its children out too without changing their '
        'flag; unhiding brings them back', () async {
      final food = await env.create('Ăn uống');
      final market = await env.create('Đi chợ', parentId: food);

      await env.useCases.setHidden(env.snapshot, food, hidden: true);
      expect(env.lastChanges.map((c) => c.id), [food]);
      expect(env.category(market).hidden, isFalse);
      expect(
        pickableCategories(
          env.snapshot,
          CategoryKind.expense,
          subcategoriesEnabled: true,
        ),
        isEmpty,
      );

      await env.useCases.setHidden(env.snapshot, food, hidden: false);
      final pickable = pickableCategories(
        env.snapshot,
        CategoryKind.expense,
        subcategoriesEnabled: true,
      );
      expect(pickable.single.parent.id, food);
      expect(pickable.single.children.single.id, market);
    });

    test('the same value writes nothing; an unknown ID is NotFound', () async {
      final food = await env.create('Ăn uống');
      final calls = env.writer.calls.length;
      expect(
        await env.useCases.setHidden(env.snapshot, food, hidden: false),
        const Ok<void, Failure>(null),
      );
      expect(env.writer.calls, hasLength(calls));
      expect(
        await env.useCases.setHidden(env.snapshot, 'nope', hidden: true),
        const Err<void, Failure>(NotFoundFailure()),
      );
    });
  });

  group('ReorderCategories', () {
    test('renumbers the parents and writes only the ones that moved', () async {
      final a = await env.create('A');
      final b = await env.create('B');
      final c = await env.create('C');

      expect(
        await env.useCases.reorder(env.snapshot, CategoryKind.expense, null, [
          b,
          a,
          c,
        ]),
        const Ok<void, Failure>(null),
      );
      expect(
        env.lastChanges.map((change) => change.id),
        unorderedEquals([a, b]),
      );
      expect(
        categoryTree(
          env.snapshot,
          CategoryKind.expense,
        ).active.map((node) => node.parent.id),
        [b, a, c],
      );
    });

    test('reorders the children of one parent only', () async {
      final food = await env.create('Ăn uống');
      final x = await env.create('X', parentId: food);
      final y = await env.create('Y', parentId: food);

      expect(
        await env.useCases.reorder(env.snapshot, CategoryKind.expense, food, [
          y,
          x,
        ]),
        const Ok<void, Failure>(null),
      );
      expect(
        categoryTree(
          env.snapshot,
          CategoryKind.expense,
        ).active.single.children.map((c) => c.id),
        [y, x],
      );
    });

    test('the IDs must be exactly the shown categories of the level', () async {
      final food = await env.create('Ăn uống');
      final home = await env.create('Nhà cửa');
      final market = await env.create('Đi chợ', parentId: food);
      final hidden = await env.create('Ẩn');
      await env.useCases.setHidden(env.snapshot, hidden, hidden: true);
      final calls = env.writer.calls.length;

      for (final ids in [
        [food],
        [food, home, hidden],
        [food, home, market],
        [food, food],
      ]) {
        expect(
          await env.useCases.reorder(
            env.snapshot,
            CategoryKind.expense,
            null,
            ids,
          ),
          const Err<void, Failure>(InvalidDataFailure()),
          reason: '$ids',
        );
      }
      expect(
        await env.useCases.reorder(
          env.snapshot,
          CategoryKind.expense,
          'nope',
          const [],
        ),
        const Err<void, Failure>(NotFoundFailure()),
      );
      expect(env.writer.calls, hasLength(calls));
      expect(
        await env.useCases.reorder(env.snapshot, CategoryKind.expense, null, [
          home,
          food,
        ]),
        const Ok<void, Failure>(null),
      );
    });
  });
}
