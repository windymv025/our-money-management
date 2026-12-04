import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _from = CalendarDay(2026, 11, 5);
final CalendarDay _to = CalendarDay(2026, 12, 4);
final CalendarDay _day = CalendarDay(2026, 11, 24);

/// The categories of the matrix: "Ăn uống" with "Đi chợ" under it, "Phí",
/// "Đi lại", and the income category "Lương".
final List<Category> _categories = [
  category('food', name: 'Ăn uống'),
  category('market', name: 'Đi chợ', parentId: 'food'),
  category('fee', name: 'Phí', sortOrder: 3),
  category('travel', name: 'Đi lại', sortOrder: 2),
  category('salary', name: 'Lương', kind: CategoryKind.income),
];

/// The matrix day: 392.000 "Đi chợ", 5.000.000 "Lương", a transfer of
/// 2.000.000 and its fee of 3.300 "Phí".
List<Transaction> _matrix() => [
  expense(
    'chi',
    amount: vnd(392000),
    categoryId: 'market',
    account: owned('wallet'),
    occurredOn: _day,
  ),
  income('thu', amount: vnd(5000000), account: owned('bank'), occurredOn: _day),
  transfer(
    'ck',
    amount: vnd(2000000),
    from: owned('bank'),
    to: owned('momo'),
    occurredOn: _day,
  ),
  expense(
    'ck-fee',
    amount: vnd(3300),
    categoryId: 'fee',
    account: owned('bank'),
    origin: TransactionOrigin.fee,
    feeOf: 'ck',
    occurredOn: _day,
  ),
];

LedgerSnapshot _ledger(
  List<Transaction> transactions, {
  List<Category>? categories,
}) => LedgerSnapshot(
  accounts: [
    account('wallet', name: 'Ví'),
    account('bank', name: 'Techcombank'),
    account('momo', name: 'MoMo'),
  ],
  categories: categories ?? _categories,
  transactions: transactions,
);

CategoryBreakdown _breakdown(
  LedgerSnapshot snapshot, {
  CategoryKind kind = CategoryKind.expense,
  bool subcategories = true,
}) => categoryBreakdown(
  snapshot,
  from: _from,
  to: _to,
  mainCurrency: 'VND',
  kind: kind,
  subcategories: subcategories,
);

/// Checks that the rows of both kinds add up to [incomeExpenseTotals].
void _expectAddsUp(LedgerSnapshot snapshot, {bool subcategories = true}) {
  final totals = incomeExpenseTotals(
    snapshot,
    from: _from,
    to: _to,
    mainCurrency: 'VND',
  );
  for (final (kind, expected) in [
    (CategoryKind.expense, totals.expense),
    (CategoryKind.income, totals.income),
  ]) {
    final breakdown = _breakdown(
      snapshot,
      kind: kind,
      subcategories: subcategories,
    );
    expect(breakdown.total, expected, reason: kind.name);
    expect(
      breakdown.rows.fold(0, (sum, row) => sum + row.amount),
      expected,
      reason: kind.name,
    );
    for (final row in breakdown.rows) {
      if (row.children.isEmpty) continue;
      expect(
        row.children.fold(0, (sum, line) => sum + line.amount),
        row.amount,
        reason: row.categoryId,
      );
    }
  }
}

/// The ID and amount of each row.
List<(String, int)> _amounts(CategoryBreakdown breakdown) => [
  for (final row in breakdown.rows) (row.categoryId, row.amount),
];

Transaction _expense(
  String id,
  int amount,
  String categoryId, {
  AccountRef? account,
  String? fxToMain,
  CalendarDay? on,
  bool inUsd = false,
}) => expense(
  id,
  amount: inUsd ? usd(amount) : vnd(amount),
  categoryId: categoryId,
  account: account ?? owned('wallet'),
  occurredOn: on ?? _day,
  fxToMain: fxToMain,
);

void main() {
  test('the matrix day, expense: "Ăn uống" 392.000 (99%, its one '
      'subcategory "Đi chợ"), "Phí" 3.300 (1%); no transfer', () {
    final snapshot = _ledger(_matrix());
    final breakdown = _breakdown(snapshot);

    expect(breakdown.kind, CategoryKind.expense);
    expect(_amounts(breakdown), [('food', 392000), ('fee', 3300)]);
    expect(breakdown.total, 395300);
    final food = breakdown.rows.first;
    expect(food.percent, 99);
    expect(food.subcategoryCount, 1);
    expect(food.children, [const SubcategoryShare('market', 392000)]);
    expect(breakdown.rows.last.percent, 1);
    expect(breakdown.rows.last.children, isEmpty);
    expect(breakdown.largest, food);
    _expectAddsUp(snapshot);
  });

  test('the matrix day, income: "Lương" 5.000.000, 100%', () {
    final breakdown = _breakdown(_ledger(_matrix()), kind: CategoryKind.income);

    expect(_amounts(breakdown), [('salary', 5000000)]);
    expect(breakdown.rows.single.percent, 100);
    expect(breakdown.largest!.categoryId, 'salary');
  });

  test('a refund of 50.000 on "Đi chợ" takes off its category and its '
      'parent', () {
    final snapshot = _ledger([
      ..._matrix(),
      _expense('refund', -50000, 'market'),
    ]);
    final food = _breakdown(snapshot).rows.first;

    expect(food.amount, 342000);
    expect(food.children, [const SubcategoryShare('market', 342000)]);
    _expectAddsUp(snapshot);
  });

  test('an expense on the parent itself: "Chỉ Ăn uống" next to "Đi chợ", '
      'still one subcategory', () {
    final snapshot = _ledger([..._matrix(), _expense('own', 100000, 'food')]);
    final food = _breakdown(snapshot).rows.first;

    expect(food.amount, 492000);
    expect(food.children, [
      const SubcategoryShare('market', 392000),
      const SubcategoryShare('food', 100000, parentOwn: true),
    ]);
    expect(food.subcategoryCount, 1);
    _expectAddsUp(snapshot);
  });

  test('the parent alone, without a subcategory line: no lines', () {
    final breakdown = _breakdown(_ledger([_expense('own', 100000, 'food')]));

    expect(breakdown.rows.single.children, isEmpty);
    expect(breakdown.rows.single.subcategoryCount, 0);
  });

  test('a category that adds up to less than 0: its row, no percent; the '
      'percents of the others add up to 100', () {
    final snapshot = _ledger([
      ..._matrix(),
      _expense('back', -20000, 'travel'),
    ]);
    final breakdown = _breakdown(snapshot);

    expect(_amounts(breakdown), [
      ('food', 392000),
      ('fee', 3300),
      ('travel', -20000),
    ]);
    expect([for (final row in breakdown.rows) row.percent], [99, 1, null]);
    expect(breakdown.total, 375300);
    _expectAddsUp(snapshot);
  });

  test('a row of exactly 0 is kept, without a percent', () {
    final breakdown = _breakdown(
      _ledger([
        _expense('a', 10000, 'travel'),
        _expense('b', -10000, 'travel'),
      ]),
    );

    expect(_amounts(breakdown), [('travel', 0)]);
    expect(breakdown.rows.single.percent, isNull);
    expect(breakdown.largest, isNull);
  });

  test('subcategories off: the subcategories add to their parent, no '
      'lines', () {
    final snapshot = _ledger([..._matrix(), _expense('own', 100000, 'food')]);
    final breakdown = _breakdown(snapshot, subcategories: false);

    expect(_amounts(breakdown), [('food', 492000), ('fee', 3300)]);
    expect(breakdown.rows.first.children, isEmpty);
    _expectAddsUp(snapshot, subcategories: false);
  });

  test('an account left out of the totals still counts; a deleted account '
      'does not', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('off', includeInTotal: false),
        account('gone', deletedAt: fixedMoment),
      ],
      categories: _categories,
      transactions: [
        _expense('a', 10000, 'travel', account: owned('off')),
        _expense('b', 20000, 'travel', account: owned('gone')),
      ],
    );

    expect(_amounts(_breakdown(snapshot)), [('travel', 10000)]);
    _expectAddsUp(snapshot);
  });

  test('another currency at its rate; without a rate it is left out', () {
    final snapshot = _ledger([
      _expense('rate', 1000, 'travel', inUsd: true, fxToMain: '25000'),
      _expense('none', 500, 'travel', inUsd: true),
    ]);

    expect(_amounts(_breakdown(snapshot)), [('travel', 250000)]);
    _expectAddsUp(snapshot);
  });

  test('a deleted transaction and one outside the range do not count', () {
    final snapshot = _ledger([
      expense(
        'deleted',
        amount: vnd(10000),
        categoryId: 'travel',
        account: owned('wallet'),
        occurredOn: _day,
        deletedAt: fixedMoment,
      ),
      _expense('before', 10000, 'travel', on: _from.addDays(-1)),
      _expense('after', 10000, 'travel', on: _to.addDays(1)),
      _expense('first', 1000, 'travel', on: _from),
      _expense('last', 2000, 'travel', on: _to),
    ]);

    expect(_amounts(_breakdown(snapshot)), [('travel', 3000)]);
  });

  test('the private fund of another member counts as any account', () {
    final snapshot = _ledger([
      _expense(
        'pf',
        7000,
        'travel',
        account: const AccountRef.privateFundOf('m-other'),
      ),
    ]);

    expect(_amounts(_breakdown(snapshot)), [('travel', 7000)]);
    _expectAddsUp(snapshot);
  });

  test('a category the snapshot does not have: a row of its own, coloured '
      'after every category of the kind', () {
    final snapshot = _ledger([
      ..._matrix(),
      _expense('lost', 5000, 'cat-lost'),
    ]);
    final breakdown = _breakdown(snapshot);

    expect(_amounts(breakdown), [
      ('food', 392000),
      ('cat-lost', 5000),
      ('fee', 3300),
    ]);
    // food, travel, fee are the categories of the kind: the lost one is
    // the 4th.
    expect(
      breakdown.rows.firstWhere((row) => row.categoryId == 'cat-lost').slot,
      const ChartSlot(3),
    );
    _expectAddsUp(snapshot);
  });

  test('a subcategory of a deleted parent is a row of its own', () {
    final snapshot = _ledger(
      [_expense('a', 10000, 'market'), _expense('b', 2000, 'food')],
      categories: [
        category('food', name: 'Ăn uống', deletedAt: fixedMoment),
        category('market', name: 'Đi chợ', parentId: 'food'),
      ],
    );
    final breakdown = _breakdown(snapshot);

    expect(_amounts(breakdown), [('market', 10000), ('food', 2000)]);
    expect(breakdown.rows.first.children, isEmpty);
    // "Đi chợ", live, comes before "Ăn uống", deleted.
    expect(breakdown.rows.first.slot, const ChartSlot(0));
    expect(breakdown.rows.last.slot, const ChartSlot(1));
    _expectAddsUp(snapshot);
  });

  test('equal amounts go by the order of the categories, then by ID', () {
    final snapshot = _ledger(
      [
        _expense('a', 1000, 'b-cat'),
        _expense('b', 1000, 'a-cat'),
        _expense('c', 1000, 'second'),
        _expense('d', 1000, 'first'),
        _expense('e', 1000, 'zz-lost'),
        _expense('f', 1000, 'aa-lost'),
      ],
      categories: [
        category('first', name: 'Z', sortOrder: 1),
        category('second', name: 'A', sortOrder: 2),
        category('a-cat', name: 'Same', sortOrder: 3),
        category('b-cat', name: 'Same', sortOrder: 3),
      ],
    );

    expect(
      [for (final row in _breakdown(snapshot).rows) row.categoryId],
      ['first', 'second', 'a-cat', 'b-cat', 'aa-lost', 'zz-lost'],
    );
    expect(
      [for (final row in _breakdown(snapshot).rows) row.percent],
      [17, 17, 17, 17, 16, 16],
    );
  });

  test('subcategory lines go by amount, then by the order of the '
      'categories', () {
    final snapshot = _ledger(
      [
        _expense('a', 1000, 'kid-b'),
        _expense('b', 1000, 'kid-a'),
        _expense('c', 5000, 'kid-c'),
        _expense('d', 1000, 'parent'),
      ],
      categories: [
        category('parent', name: 'Cha'),
        category('kid-a', name: 'A', parentId: 'parent', sortOrder: 2),
        category('kid-b', name: 'B', parentId: 'parent', sortOrder: 1),
        category('kid-c', name: 'C', parentId: 'parent', sortOrder: 3),
      ],
    );
    final row = _breakdown(snapshot).rows.single;

    expect(row.children, [
      const SubcategoryShare('kid-c', 5000),
      const SubcategoryShare('parent', 1000, parentOwn: true),
      const SubcategoryShare('kid-b', 1000),
      const SubcategoryShare('kid-a', 1000),
    ]);
    expect(row.subcategoryCount, 3);
  });

  test('no income or expense in the range: no rows, a total of 0', () {
    final breakdown = _breakdown(
      _ledger([
        transfer('t', amount: vnd(1000), from: owned('bank'), occurredOn: _day),
      ]),
    );

    expect(breakdown.rows, isEmpty);
    expect(breakdown.total, 0);
    expect(breakdown.largest, isNull);
  });

  group('categoryChartSlots', () {
    test('10 top-level expense categories with "Khác" 5th: "Khác" chart-8; '
        'the first 7 others chart-1 to chart-7; the 8th and 9th chart-1 and '
        'chart-2, hatched', () {
      final snapshot = LedgerSnapshot(
        categories: [
          for (var i = 0; i < 10; i++)
            category('c$i', name: i == 4 ? 'Khác' : 'Cat $i', sortOrder: i),
          category('kid', name: 'Kid', parentId: 'c0'),
          category('in', name: 'In', kind: CategoryKind.income),
        ],
      );
      final slots = categoryChartSlots(
        snapshot,
        CategoryKind.expense,
        const [],
      );

      expect(slots.keys, [for (var i = 0; i < 10; i++) 'c$i']);
      expect(slots['c4'], const ChartSlot(otherChartIndex));
      expect(
        [
          for (final id in ['c0', 'c1', 'c2', 'c3']) slots[id],
        ],
        [
          const ChartSlot(0),
          const ChartSlot(1),
          const ChartSlot(2),
          const ChartSlot(3),
        ],
      );
      expect(
        [
          for (final id in ['c5', 'c6', 'c7']) slots[id],
        ],
        [const ChartSlot(4), const ChartSlot(5), const ChartSlot(6)],
      );
      expect(slots['c8'], const ChartSlot(0, hatched: true));
      expect(slots['c9'], const ChartSlot(1, hatched: true));
    });

    test('"Other", "khac" and " KHÁC " are "Khác" too; hidden categories '
        'keep their place; the colours go round again after 14', () {
      final snapshot = LedgerSnapshot(
        categories: [
          category('other', name: 'Other'),
          category('khac', name: ' KHÁC ', sortOrder: 1),
          category('hidden', name: 'Hidden', sortOrder: 2, hidden: true),
          for (var i = 0; i < 15; i++)
            category('c$i', name: 'Cat', sortOrder: 10 + i),
        ],
      );
      final slots = categoryChartSlots(
        snapshot,
        CategoryKind.expense,
        const [],
      );

      expect(slots['other'], const ChartSlot(otherChartIndex));
      expect(slots['khac'], const ChartSlot(otherChartIndex));
      expect(slots['hidden'], const ChartSlot(0));
      // Place 14 (c13) goes round to chart-1, hatched.
      expect(slots['c12'], const ChartSlot(6, hatched: true));
      expect(slots['c13'], const ChartSlot(0, hatched: true));
    });

    test('the same category keeps its colour whatever the amounts', () {
      final snapshot = _ledger(_matrix());
      final big = _ledger([..._matrix(), _expense('x', 9000000, 'fee')]);

      expect(
        _breakdown(snapshot).rows.firstWhere((r) => r.categoryId == 'fee').slot,
        _breakdown(big).rows.firstWhere((r) => r.categoryId == 'fee').slot,
      );
      // food (order 0), travel (2), fee (3).
      expect(
        _breakdown(big).rows.firstWhere((r) => r.categoryId == 'fee').slot,
        const ChartSlot(2),
      );
    });
  });

  group('wholePercents', () {
    test('largest remainder: [392000, 3300] → [99, 1]', () {
      expect(wholePercents([392000, 3300]), [99, 1]);
    });

    test('equal remainders go to the first: [1, 1, 1] → [34, 33, 33]', () {
      expect(wholePercents([1, 1, 1]), [34, 33, 33]);
    });

    test('they add up to 100', () {
      for (final amounts in [
        [1, 2, 3, 4, 5, 6, 7],
        [999, 1, 1, 1],
        [123456789, 987654321, 5],
        [3, 3, 3, 3, 3, 3],
      ]) {
        final percents = wholePercents(amounts);
        expect(
          percents.fold(0, (sum, percent) => sum + percent!),
          100,
          reason: '$amounts',
        );
      }
    });

    test('0 or less: no percent; all 0 or less: none at all', () {
      expect(wholePercents([50, -10, 0, 50]), [50, null, null, 50]);
      expect(wholePercents([-5, 0]), [null, null]);
      expect(wholePercents(const []), isEmpty);
    });

    test('one amount: 100', () {
      expect(wholePercents([42]), [100]);
    });
  });

  test('excludeAdjustments: a balance adjustment adds nothing to its '
      'category; the rows still add up to the totals', () {
    final snapshot = _ledger([
      ..._matrix(),
      income(
        'adjust-up',
        amount: vnd(50000),
        account: owned('wallet'),
        occurredOn: _day,
        origin: TransactionOrigin.adjustment,
      ),
      expense(
        'adjust-down',
        amount: vnd(7000),
        categoryId: 'travel',
        account: owned('wallet'),
        occurredOn: _day,
        origin: TransactionOrigin.adjustment,
      ),
    ]);
    for (final exclude in [false, true]) {
      final totals = incomeExpenseTotals(
        snapshot,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        excludeAdjustments: exclude,
      );
      for (final kind in CategoryKind.values) {
        final breakdown = categoryBreakdown(
          snapshot,
          from: _from,
          to: _to,
          mainCurrency: 'VND',
          kind: kind,
          subcategories: true,
          excludeAdjustments: exclude,
        );
        expect(
          breakdown.total,
          kind == CategoryKind.income ? totals.income : totals.expense,
          reason: '$kind, exclude: $exclude',
        );
      }
    }
    final kept = _breakdown(snapshot);
    expect(kept.rows.map((row) => row.id), contains('travel'));
    expect(_breakdown(snapshot, kind: CategoryKind.income).total, 5050000);
    final left = categoryBreakdown(
      snapshot,
      from: _from,
      to: _to,
      mainCurrency: 'VND',
      kind: CategoryKind.expense,
      subcategories: true,
      excludeAdjustments: true,
    );
    expect(left.rows.map((row) => row.id), ['food', 'fee']);
  });

  test('chartSlotAt: chart-1 to chart-8, then hatched from chart-1', () {
    expect(
      [for (var i = 0; i < 8; i++) chartSlotAt(i)],
      [for (var i = 0; i < 8; i++) ChartSlot(i)],
    );
    expect(chartSlotAt(8), const ChartSlot(0, hatched: true));
    expect(chartSlotAt(15), const ChartSlot(7, hatched: true));
    expect(chartSlotAt(16), const ChartSlot(0, hatched: true));
  });

  test('a row is a ChartShare by its category', () {
    final ChartBreakdown breakdown = _breakdown(_ledger(_matrix()));
    expect(breakdown.rows.first.id, 'food');
    expect(breakdown.largest?.id, 'food');
  });

  test('no amount in toString', () {
    final breakdown = _breakdown(_ledger(_matrix()));

    expect(breakdown.toString(), isNot(contains('392')));
    expect(breakdown.rows.first.toString(), isNot(contains('392')));
    expect(
      breakdown.rows.first.children.first.toString(),
      isNot(contains('392')),
    );
  });

  test('equal breakdowns are equal', () {
    expect(_breakdown(_ledger(_matrix())), _breakdown(_ledger(_matrix())));
    expect(
      _breakdown(_ledger(_matrix())).hashCode,
      _breakdown(_ledger(_matrix())).hashCode,
    );
    expect(
      _breakdown(_ledger(_matrix())),
      isNot(_breakdown(_ledger(_matrix()), subcategories: false)),
    );
  });
}
