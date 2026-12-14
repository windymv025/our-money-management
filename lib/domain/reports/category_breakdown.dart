// The report "by category" (Báo cáo › Danh mục, FR-24, UX-DR125): the
// income or the expense of a range, category by category, in two levels,
// with the share of each top-level category and its chart colour. Pure
// functions of a ledger snapshot, computed every time, never stored
// (AD-11).

import 'package:meta/meta.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// How many colours the category palette has (`chart-1` to `chart-8`).
const int chartPaletteSize = 8;

/// The index of `chart-8` in the palette, the colour of "Khác" only.
const int otherChartIndex = chartPaletteSize - 1;

/// How many palette colours the other categories take in turn: `chart-1`
/// to `chart-7`, `chart-8` being kept for "Khác".
const int _sharedChartColors = chartPaletteSize - 1;

/// The names of the category that always takes `chart-8`, as
/// [foldForSearch] folds them.
const Set<String> _otherNames = {'khac', 'other'};

/// The colour of a category in a chart (UX-DR19, UX-DR20): `chart-<index +
/// 1>` of the palette, with a 45° hatch on top when [hatched] (the colours
/// are taken again from the 8th category on, so the colour alone never
/// tells two categories apart).
@immutable
final class ChartSlot {
  /// Creates the slot of `chart-<index + 1>`.
  const new(this.index, {this.hatched = false})
    : assert(index >= 0 && index < chartPaletteSize, 'chart-1 to chart-8');

  /// The colour: 0 for `chart-1` to 7 for `chart-8`.
  final int index;

  /// Whether a 45° hatch covers the colour.
  final bool hatched;

  @override
  bool operator ==(Object other) =>
      other is ChartSlot && other.index == index && other.hatched == hatched;

  @override
  int get hashCode => Object.hash(index, hatched);

  @override
  String toString() =>
      'ChartSlot(chart-${index + 1}${hatched ? ', hatched' : ''})';
}

/// The colour at [place] in a palette that keeps no colour for "Khác" (the
/// reports by account and by creator): `chart-(place + 1)` for the first
/// [chartPaletteSize] places, then the same colours again from `chart-1`,
/// hatched.
ChartSlot chartSlotAt(int place) {
  assert(place >= 0, 'a place is 0 or more');
  return place < chartPaletteSize
      ? ChartSlot(place)
      : ChartSlot((place - chartPaletteSize) % chartPaletteSize, hatched: true);
}

/// A row of a report drawn as a chart: what one category, account or
/// creator ([id]) adds ([amount]), its whole [percent] of the rows above 0
/// and its colour ([slot]).
abstract interface class ChartShare {
  /// The category, account or creator of the row.
  String get id;

  /// What its transactions add, in minor units of the main currency; 0 or
  /// less when refunds outweigh it.
  int get amount;

  /// Its whole share of the rows above 0 ([wholePercents]), or `null` for a
  /// row of 0 or less.
  int? get percent;

  /// Its colour in the chart and on its marker.
  ChartSlot get slot;
}

/// The income or the expense ([kind]) of a range as the rows of a chart
/// ([rows], largest first, adding up to [total]).
abstract interface class ChartBreakdown {
  /// Income or expense.
  CategoryKind get kind;

  /// The rows, largest first.
  List<ChartShare> get rows;

  /// What the rows add up to.
  int get total;

  /// The largest row above 0 (the chart's "Chi lớn nhất"), or `null` when
  /// no row is above 0.
  ChartShare? get largest;
}

/// A line under a top-level row of the report: a subcategory, or what was
/// recorded on the parent itself ("Chỉ …", [parentOwn]).
@immutable
final class SubcategoryShare {
  /// Creates the line of [categoryId].
  const new(this.categoryId, this.amount, {this.parentOwn = false});

  /// The subcategory, or the parent for [parentOwn].
  final String categoryId;

  /// What its transactions add, in minor units of the main currency;
  /// negative when refunds outweigh it.
  final int amount;

  /// Whether this is what was recorded on the parent itself.
  final bool parentOwn;

  @override
  bool operator ==(Object other) =>
      other is SubcategoryShare &&
      other.categoryId == categoryId &&
      other.amount == amount &&
      other.parentOwn == parentOwn;

  @override
  int get hashCode => Object.hash(categoryId, amount, parentOwn);

  // An amount is kept out of logs.
  @override
  String toString() =>
      'SubcategoryShare($categoryId${parentOwn ? ', own' : ''})';
}

/// A top-level row of the report: a category with what it and its
/// subcategories add ([amount]), its whole [percent] of the rows above 0,
/// its chart colour ([slot]) and its lines ([children]).
@immutable
final class CategoryShare implements ChartShare {
  /// Creates the row of [categoryId].
  new({
    required this.categoryId,
    required this.amount,
    required this.slot,
    this.percent,
    this.isAccount = false,
    List<SubcategoryShare> children = const [],
  }) : children = List.unmodifiable(children);

  /// The top-level category, or the ID of a category the snapshot does not
  /// have; for a row of [isAccount], the ID of the account.
  final String categoryId;

  /// Whether the row is an account that transfers into count as expense
  /// for (Story 7.7), named after the account, not a category.
  final bool isAccount;

  /// [categoryId].
  @override
  String get id => categoryId;

  /// What its transactions and those of its subcategories add, in minor
  /// units of the main currency; 0 or less when refunds outweigh it.
  @override
  final int amount;

  /// Its whole share of the rows above 0 ([wholePercents]), or `null` for a
  /// row of 0 or less.
  @override
  final int? percent;

  /// Its colour in the chart and on its marker.
  @override
  final ChartSlot slot;

  /// Its lines, largest first: a line per subcategory with transactions,
  /// and "Chỉ …" when the parent has transactions of its own and at
  /// least one subcategory has some too. Empty when the household turned
  /// subcategories off.
  final List<SubcategoryShare> children;

  /// How many subcategories have a line ("N Danh mục con"), "Chỉ …"
  /// left out.
  int get subcategoryCount =>
      children.where((child) => !child.parentOwn).length;

  @override
  bool operator ==(Object other) =>
      other is CategoryShare &&
      other.categoryId == categoryId &&
      other.isAccount == isAccount &&
      other.amount == amount &&
      other.percent == percent &&
      other.slot == slot &&
      _sameList(other.children, children);

  @override
  int get hashCode =>
      Object.hash(categoryId, amount, percent, slot, Object.hashAll(children));

  // An amount is kept out of logs.
  @override
  String toString() => 'CategoryShare($categoryId, ${children.length} lines)';
}

/// The income or the expense ([kind]) of a range by category: its [rows],
/// largest first, adding up to [total].
@immutable
final class CategoryBreakdown implements ChartBreakdown {
  /// Creates the breakdown of [kind].
  new({required this.kind, List<CategoryShare> rows = const []})
    : rows = List.unmodifiable(rows),
      total = rows.fold(0, (sum, row) => sum + row.amount);

  /// Income or expense.
  @override
  final CategoryKind kind;

  /// The top-level rows, largest first.
  @override
  final List<CategoryShare> rows;

  /// What the rows add up to: the income or the expense of the range
  /// ([incomeExpenseTotals]).
  @override
  final int total;

  /// The largest row above 0 (the chart's "Chi lớn nhất"), or `null` when
  /// no row is above 0.
  @override
  CategoryShare? get largest {
    for (final row in rows) {
      if (row.amount > 0) return row;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is CategoryBreakdown &&
      other.kind == kind &&
      other.total == total &&
      _sameList(other.rows, rows);

  @override
  int get hashCode => Object.hash(kind, total, Object.hashAll(rows));

  // An amount is kept out of logs.
  @override
  String toString() => 'CategoryBreakdown(${kind.name}, ${rows.length} rows)';
}

/// The income ([CategoryKind.income]) or the expense of [snapshot] from
/// [from] to [to] (both days included, by `occurredOn` only, AD-9) by
/// category, in minor units of [mainCurrency] (FR-24):
///
/// - every income (expense) adds exactly its [incomeExpenseShare]: only one
///   that shows, never a transfer, a transfer fee as the expense of its
///   category, a negative amount taken off its category, an account left
///   out of the totals still counted, converted at its `fxToMain` and left
///   out without a valid rate. So the rows add up to the income (expense)
///   of [incomeExpenseTotals];
/// - a row per top-level category ([parentOf] is `null`, a subcategory of a
///   deleted parent included), adding its own transactions and those of its
///   subcategories; a category the snapshot does not have is a row of its
///   own. A row is there when at least one of its transactions counts, even
///   when they add up to 0 or less;
/// - with [subcategories] (the household setting "Danh mục con"), a row has
///   a line per subcategory with transactions, and "Chỉ …" when the
///   parent has transactions of its own and another line is there; without
///   it, no lines;
/// - for [CategoryKind.expense], a transfer counted as an expense
///   ([transferCountsAsExpense], Story 7.7) adds to a row of its own named
///   after the destination account ([CategoryShare.isAccount]);
/// - rows and lines go by amount, largest first, then by the order of the
///   categories ([compareCategories]), then by ID;
/// - each row above 0 has its [wholePercents] share of the rows above 0;
/// - each row has the colour of [categoryChartSlots];
/// - with [excludeAdjustments] (Story 4.7), balance adjustments add
///   nothing, as in [incomeExpenseShare].
CategoryBreakdown categoryBreakdown(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  required CategoryKind kind,
  required bool subcategories,
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
}) {
  final tops = <String, _Top>{};
  for (final transaction in snapshot.transactions) {
    final String categoryId;
    switch (transaction) {
      // Counted as an expense (Story 7.7): a row named after the account
      // it goes into, no subcategories.
      case Transfer(to: Owned(:final accountId))
          when kind == CategoryKind.expense &&
              transferCountsAsExpense(transaction, snapshot):
        final day = transaction.occurredOn;
        if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
        final share = incomeExpenseShare(
          transaction,
          snapshot,
          mainCurrency,
          excludeAdjustments: excludeAdjustments,
          eventScope: eventScope,
        );
        if (share == null) continue;
        tops.putIfAbsent(accountId, () => _Top(isAccount: true))
          ..amount += share.expense
          ..own += share.expense
          ..hasOwn = true;
        continue;
      case Income(categoryId: final id) when kind == CategoryKind.income:
        categoryId = id;
      case Expense(categoryId: final id) when kind == CategoryKind.expense:
        categoryId = id;
      default:
        continue;
    }
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    final share = incomeExpenseShare(
      transaction,
      snapshot,
      mainCurrency,
      excludeAdjustments: excludeAdjustments,
      eventScope: eventScope,
    );
    if (share == null) continue;
    final amount = kind == CategoryKind.income ? share.income : share.expense;
    final category = snapshot.category(categoryId);
    final parent = category == null ? null : parentOf(snapshot, category);
    final top = tops.putIfAbsent(parent?.id ?? categoryId, _Top.new)
      ..amount += amount;
    if (parent == null || !subcategories) {
      top
        ..own += amount
        ..hasOwn = true;
    } else {
      top.children.update(
        categoryId,
        (sum) => sum + amount,
        ifAbsent: () => amount,
      );
    }
  }
  if (tops.isEmpty) return CategoryBreakdown(kind: kind);

  final order = _byAmountThenOrder(snapshot);
  final ids = tops.keys.toList()
    ..sort((a, b) => order(a, tops[a]!.amount, b, tops[b]!.amount));
  final percents = wholePercents([for (final id in ids) tops[id]!.amount]);
  final slots = categoryChartSlots(snapshot, kind, ids);
  return CategoryBreakdown(
    kind: kind,
    rows: [
      for (final (index, id) in ids.indexed)
        CategoryShare(
          categoryId: id,
          amount: tops[id]!.amount,
          percent: percents[index],
          slot: slots[id]!,
          children: _lines(id, tops[id]!, order),
          isAccount: tops[id]!.isAccount,
        ),
    ],
  );
}

/// The lines of the row of [parentId]: its subcategories, and "Chỉ …"
/// (what the parent has of its own) when it has transactions of its own
/// and a subcategory has a line too.
List<SubcategoryShare> _lines(
  String parentId,
  _Top top,
  int Function(String a, int amountA, String b, int amountB) order,
) {
  if (top.children.isEmpty) return const [];
  final lines = [
    for (final MapEntry(key: id, value: amount) in top.children.entries)
      SubcategoryShare(id, amount),
    if (top.hasOwn) SubcategoryShare(parentId, top.own, parentOwn: true),
  ]..sort((a, b) => order(a.categoryId, a.amount, b.categoryId, b.amount));
  return lines;
}

/// Orders two categories by amount, largest first, then by the order of
/// the categories (one the snapshot has before one it does not), then by
/// ID.
int Function(String a, int amountA, String b, int amountB) _byAmountThenOrder(
  LedgerSnapshot snapshot,
) => (a, amountA, b, amountB) {
  final byAmount = amountB.compareTo(amountA);
  if (byAmount != 0) return byAmount;
  final categoryA = snapshot.category(a);
  final categoryB = snapshot.category(b);
  if (categoryA != null && categoryB != null) {
    final byOrder = compareCategories(categoryA, categoryB);
    if (byOrder != 0) return byOrder;
  } else if (categoryA != null) {
    return -1;
  } else if (categoryB != null) {
    return 1;
  }
  return a.compareTo(b);
};

/// What a top-level row adds while it is computed.
final class _Top {
  new({this.isAccount = false});

  final bool isAccount;
  int amount = 0;
  int own = 0;
  bool hasOwn = false;
  final Map<String, int> children = {};
}

/// The colour of each top-level category of [kind] in a chart, and of each
/// of [extraIds] (UX-DR19, UX-DR20): by category, never by rank, so a
/// category keeps its colour from one range to the next.
///
/// The categories go in the household's order: the live top-level
/// categories ([parentOf] is `null`, hidden ones included) by
/// [compareCategories], then the deleted ones by [compareCategories], then
/// the IDs of [extraIds] that are none of them, by ID. A category named
/// "Khác" or "Other" (as [foldForSearch] folds it, so with or without
/// diacritics) always takes `chart-8`. The others, by their place `i` in
/// that order without "Khác": `chart-(i + 1)` for the first 7, then the 7
/// colours again from `chart-1`, hatched.
Map<String, ChartSlot> categoryChartSlots(
  LedgerSnapshot snapshot,
  CategoryKind kind,
  Iterable<String> extraIds,
) {
  final live = <Category>[];
  final deleted = <Category>[];
  for (final category in snapshot.categories) {
    if (category.kind != kind || parentOf(snapshot, category) != null) {
      continue;
    }
    (category.deletedAt == null ? live : deleted).add(category);
  }
  live.sort(compareCategories);
  deleted.sort(compareCategories);
  final ordered = [
    for (final category in [...live, ...deleted]) category.id,
  ];
  final known = ordered.toSet();
  final extra = {
    for (final id in extraIds)
      if (!known.contains(id)) id,
  }.toList()..sort();
  final slots = <String, ChartSlot>{};
  var place = 0;
  for (final id in [...ordered, ...extra]) {
    final name = snapshot.category(id)?.name;
    if (name != null && _otherNames.contains(foldForSearch(name.trim()).text)) {
      slots[id] = const ChartSlot(otherChartIndex);
      continue;
    }
    slots[id] = place < _sharedChartColors
        ? ChartSlot(place)
        : ChartSlot(
            (place - _sharedChartColors) % _sharedChartColors,
            hatched: true,
          );
    place++;
  }
  return slots;
}

/// The whole percent of each of [amounts] in the sum of those above 0,
/// `null` for an amount of 0 or less: rounded by the largest remainder, so
/// the percents add up to exactly 100 (or there are none). Equal
/// remainders go to the amount that comes first.
///
/// For example `[392000, 3300]` gives `[99, 1]` and `[1, 1, 1]` gives
/// `[34, 33, 33]`.
List<int?> wholePercents(List<int> amounts) {
  final sum = amounts.fold(0, (sum, amount) => amount > 0 ? sum + amount : sum);
  if (sum <= 0) return List.filled(amounts.length, null);
  final percents = <int?>[];
  final remainders = <({int index, int remainder})>[];
  var given = 0;
  for (final (index, amount) in amounts.indexed) {
    if (amount <= 0) {
      percents.add(null);
      continue;
    }
    final scaled = amount * 100;
    final whole = scaled ~/ sum;
    percents.add(whole);
    given += whole;
    remainders.add((index: index, remainder: scaled % sum));
  }
  remainders.sort((a, b) {
    final byRemainder = b.remainder.compareTo(a.remainder);
    return byRemainder != 0 ? byRemainder : a.index.compareTo(b.index);
  });
  for (var i = 0; i < 100 - given; i++) {
    final index = remainders[i].index;
    percents[index] = percents[index]! + 1;
  }
  return List.unmodifiable(percents);
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
