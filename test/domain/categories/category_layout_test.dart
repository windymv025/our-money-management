import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

import '../../support/ledger_fixtures.dart';

final DateTime _deleted = DateTime.utc(2026, 11, 2);

List<String> _ids(Iterable<Category> categories) => [
  for (final category in categories) category.id,
];

/// The tree as `parent: [children]` strings, by ID.
List<String> _active(CategoryTree tree) => [
  for (final node in tree.active)
    '${node.parent.id}: ${_ids(node.children).join(',')}',
];

List<String> _hidden(CategoryTree tree) => [
  for (final entry in tree.hidden)
    [
      '${entry.parent?.id ?? '-'}/${entry.category.id}:',
      _ids(entry.children).join(','),
    ].join(' '),
];

void main() {
  // "Ăn uống" (food) with "Đi chợ" (market), "Nhà cửa" (home), and an
  // income category.
  LedgerSnapshot snapshotOf(Iterable<Category> categories) =>
      LedgerSnapshot(categories: categories);

  final food = category('food', name: 'Ăn uống');
  final home = category('home', name: 'Nhà cửa', sortOrder: 1);
  final market = category('market', name: 'Đi chợ', parentId: 'food');
  final salary = category('salary', name: 'Lương', kind: CategoryKind.income);

  group('categoryTree', () {
    test('lists the parents in order, each with its children in order, per '
        'kind', () {
      final snapshot = snapshotOf([
        home,
        market,
        food,
        category('snack', name: 'Snack', parentId: 'food', sortOrder: 1),
        category('coffee', name: 'Coffee', parentId: 'food', sortOrder: 1),
        salary,
      ]);

      final expenses = categoryTree(snapshot, CategoryKind.expense);
      expect(_active(expenses), ['food: market,coffee,snack', 'home: ']);
      expect(expenses.hidden, isEmpty);
      expect(expenses.isEmpty, isFalse);

      final incomes = categoryTree(snapshot, CategoryKind.income);
      expect(_active(incomes), ['salary: ']);
    });

    test('orders by (sortOrder, name, id)', () {
      final snapshot = snapshotOf([
        category('b', name: 'B', sortOrder: 2),
        category('a2', name: 'A', sortOrder: 1),
        category('a1', name: 'A', sortOrder: 1),
        category('z', name: 'Z'),
      ]);
      expect(
        _ids(
          categoryTree(
            snapshot,
            CategoryKind.expense,
          ).active.map((node) => node.parent),
        ),
        ['z', 'a1', 'a2', 'b'],
      );
    });

    test('leaves deleted categories out', () {
      final snapshot = snapshotOf([
        food,
        market.copyWith(deletedAt: _deleted),
        home.copyWith(deletedAt: _deleted),
      ]);
      expect(_active(categoryTree(snapshot, CategoryKind.expense)), ['food: ']);
    });

    test('a hidden child leaves its parent and goes to the hidden section', () {
      final snapshot = snapshotOf([food, home, market.copyWith(hidden: true)]);
      final tree = categoryTree(snapshot, CategoryKind.expense);
      expect(_active(tree), ['food: ', 'home: ']);
      expect(_hidden(tree), ['food/market: ']);
    });

    test('a hidden parent goes to the hidden section with all its live '
        'children; its shown children leave the list too', () {
      final snapshot = snapshotOf([
        food.copyWith(hidden: true),
        home,
        market,
        category('snack', parentId: 'food', sortOrder: 1, hidden: true),
        category('gone', parentId: 'food', deletedAt: _deleted),
      ]);
      final tree = categoryTree(snapshot, CategoryKind.expense);
      expect(_active(tree), ['home: ']);
      expect(_hidden(tree), ['-/food: market,snack']);
    });

    test('the hidden section is in tree order', () {
      final snapshot = snapshotOf([
        food,
        market.copyWith(hidden: true),
        home.copyWith(hidden: true),
        category('car', name: 'Xe', sortOrder: 2),
        category('fuel', parentId: 'car', hidden: true),
      ]);
      expect(_hidden(categoryTree(snapshot, CategoryKind.expense)), [
        'food/market: ',
        '-/home: ',
        'car/fuel: ',
      ]);
    });

    test('misplaced data shows as a parent: a missing, deleted or other-kind '
        'parent, a parent that is itself a child, or itself', () {
      final snapshot = snapshotOf([
        food,
        market,
        category('orphan', parentId: 'missing', sortOrder: 5),
        category('dead', parentId: 'deadParent', sortOrder: 6),
        category('deadParent', deletedAt: _deleted),
        category('cross', parentId: 'salary', sortOrder: 7),
        salary,
        category('deep', parentId: 'market', sortOrder: 8),
        category('self', parentId: 'self', sortOrder: 9),
      ]);
      expect(_active(categoryTree(snapshot, CategoryKind.expense)), [
        'food: market',
        'orphan: ',
        'dead: ',
        'cross: ',
        'deep: ',
        'self: ',
      ]);
      expect(_active(categoryTree(snapshot, CategoryKind.income)), [
        'salary: ',
      ]);
    });

    test('parent links alternate levels: three deep, the third is a '
        'subcategory of the second; a loop counts as top-level', () {
      final snapshot = snapshotOf([
        food,
        market,
        category('deep', parentId: 'market', sortOrder: 2),
        category('deeper', parentId: 'deep'),
        category('loopA', parentId: 'loopB', sortOrder: 3),
        category('loopB', parentId: 'loopA', sortOrder: 4),
        category('intoLoop', parentId: 'loopA'),
      ]);
      expect(_active(categoryTree(snapshot, CategoryKind.expense)), [
        'food: market',
        'deep: deeper',
        'loopA: intoLoop',
        'loopB: ',
      ]);
    });

    test('isEmpty only when the kind has no live category', () {
      expect(
        categoryTree(snapshotOf([salary]), CategoryKind.expense).isEmpty,
        isTrue,
      );
      final allHidden = categoryTree(
        snapshotOf([salary.copyWith(hidden: true)]),
        CategoryKind.income,
      );
      expect(allHidden.isEmpty, isFalse);
      expect(allHidden.active, isEmpty);
      expect(allHidden.hidden, hasLength(1));
      expect(
        categoryTree(
          snapshotOf([salary.copyWith(deletedAt: _deleted)]),
          CategoryKind.income,
        ).isEmpty,
        isTrue,
      );
    });
  });

  group('pickableCategories', () {
    List<String> pick(LedgerSnapshot snapshot, {bool sub = true}) => [
      for (final entry in pickableCategories(
        snapshot,
        CategoryKind.expense,
        subcategoriesEnabled: sub,
      ))
        '${entry.parent.id}: ${_ids(entry.children).join(',')}',
    ];

    test('offers the shown parents with their shown children', () {
      expect(pick(snapshotOf([food, home, market, salary])), [
        'food: market',
        'home: ',
      ]);
    });

    test('a hidden child is not offered', () {
      expect(pick(snapshotOf([food, market.copyWith(hidden: true)])), [
        'food: ',
      ]);
    });

    test('a hidden parent and its children are not offered; unhiding the '
        'parent brings the shown children back', () {
      final hiddenParent = snapshotOf([food.copyWith(hidden: true), market]);
      expect(pick(hiddenParent), isEmpty);
      expect(pick(snapshotOf([food, market])), ['food: market']);
    });

    test('with subcategories off, only the parents', () {
      expect(pick(snapshotOf([food, home, market]), sub: false), [
        'food: ',
        'home: ',
      ]);
    });
  });

  group('categoryLabel', () {
    test('"Parent › Child" for a child, the name for a parent', () {
      final snapshot = snapshotOf([food, market]);
      expect(categoryLabel(snapshot, 'market'), 'Ăn uống › Đi chợ');
      expect(categoryLabel(snapshot, 'food'), 'Ăn uống');
    });

    test('hidden and deleted categories keep their label', () {
      final snapshot = snapshotOf([
        food.copyWith(hidden: true),
        market.copyWith(hidden: true),
        home.copyWith(deletedAt: _deleted),
      ]);
      expect(categoryLabel(snapshot, 'market'), 'Ăn uống › Đi chợ');
      expect(categoryLabel(snapshot, 'home'), 'Nhà cửa');
    });

    test('a child of a deleted parent reads as its own name; null for an '
        'unknown ID', () {
      final snapshot = snapshotOf([food.copyWith(deletedAt: _deleted), market]);
      expect(categoryLabel(snapshot, 'market'), 'Đi chợ');
      expect(categoryLabel(snapshot, 'nope'), isNull);
    });
  });

  group('parentChoices', () {
    test('the shown live parents of the kind, in order', () {
      final snapshot = snapshotOf([
        home,
        food,
        market,
        salary,
        category('off', hidden: true, sortOrder: 3),
        category('gone', deletedAt: _deleted),
      ]);
      expect(_ids(parentChoices(snapshot, CategoryKind.expense)), [
        'food',
        'home',
      ]);
      expect(_ids(parentChoices(snapshot, CategoryKind.income)), ['salary']);
    });

    test('leaves out the category edited, keeps its hidden parent', () {
      final snapshot = snapshotOf([food.copyWith(hidden: true), home, market]);
      expect(
        _ids(
          parentChoices(snapshot, CategoryKind.expense, editingId: 'market'),
        ),
        ['food', 'home'],
      );
      expect(
        _ids(parentChoices(snapshot, CategoryKind.expense, editingId: 'home')),
        isEmpty,
      );
    });
  });

  test('hasLiveChildren counts live children only', () {
    expect(hasLiveChildren(snapshotOf([food, market]), 'food'), isTrue);
    expect(
      hasLiveChildren(
        snapshotOf([food, market.copyWith(deletedAt: _deleted)]),
        'food',
      ),
      isFalse,
    );
    expect(
      hasLiveChildren(
        snapshotOf([food, market.copyWith(hidden: true)]),
        'food',
      ),
      isTrue,
    );
  });

  test('the hidden category sections are collapsed by default', () {
    for (final kind in CategoryKind.values) {
      final key = hiddenCategoriesKeyOf(kind);
      expect(isSectionCollapsed(key, const {}), isTrue);
      expect(isSectionCollapsed(key, {key}), isFalse);
    }
    expect(hiddenExpenseCategoriesKey, '_hidden_categories_expense');
    expect(hiddenIncomeCategoriesKey, '_hidden_categories_income');
  });
}
