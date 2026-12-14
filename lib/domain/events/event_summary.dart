// The Overview of an event (Story 15.5): what Tổng reads like, how the gift
// money not in the book yet may be split, and the rows of the three charts.
// Pure functions of `eventTotals`, never stored (AD-30).

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// How Tổng = Thu − Chi reads: never "profit" or "loss", only the sign.
enum SummaryNetState {
  /// No income and no expense yet: shown as "—".
  none,

  /// Thu is above Chi: `+`, `income-text`.
  positive,

  /// Chi is above Thu: `−`, `expense-text`.
  negative,

  /// Thu equals Chi (with some of each): no sign, neutral.
  zero,
}

/// The state of Tổng of [totals]. An event with no Thu and no Chi has "no
/// Giao dịch yet".
SummaryNetState summaryNetState(EventTotals totals) {
  if (totals.income.minor == 0 && totals.spent.minor == 0) {
    return SummaryNetState.none;
  }
  final net = totals.net.minor;
  if (net > 0) return SummaryNetState.positive;
  if (net < 0) return SummaryNetState.negative;
  return SummaryNetState.zero;
}

/// How the gift money not in the book yet may be recorded in parts: the whole
/// difference, or what the guests who gave cash, or who gave by transfer,
/// account for (never more than the difference).
@immutable
final class GiftDifferenceSplit {
  /// Creates the split.
  const new({required this.whole, required this.cash, required this.transfer});

  /// The whole difference.
  final Money whole;

  /// The gifts received in cash, at most [whole].
  final Money cash;

  /// The gifts received by transfer, at most [whole].
  final Money transfer;

  /// Whether the cash part differs from [whole].
  bool get offersCash => cash != whole;

  /// Whether the transfer part differs from [whole].
  bool get offersTransfer => transfer != whole;

  /// Whether there is anything to choose besides the whole difference: a part
  /// equal to it is not offered again.
  bool get hasChoice => offersCash || offersTransfer;

  @override
  bool operator ==(Object other) =>
      other is GiftDifferenceSplit &&
      other.whole == whole &&
      other.cash == cash &&
      other.transfer == transfer;

  @override
  int get hashCode => Object.hash(whole, cash, transfer);

  // Amounts stay out of logs.
  @override
  String toString() => 'GiftDifferenceSplit()';
}

/// The suggested split of [difference] (above 0) over [guests], or `null`
/// when the guests did not give both in cash and by transfer: then there is
/// nothing to choose and the whole difference is recorded. Gifts in another
/// currency than [difference] and deleted guests are left out.
GiftDifferenceSplit? splitGiftDifference(
  Iterable<EventGuest> guests,
  Money difference,
) {
  if (difference.minor <= 0) return null;
  var cash = 0;
  var transfer = 0;
  for (final guest in guests) {
    if (guest.deletedAt != null ||
        guest.gift.currency != difference.currency ||
        guest.gift.minor <= 0) {
      continue;
    }
    switch (guest.giftVia) {
      case GiftVia.cash:
        cash += guest.gift.minor;
      case GiftVia.transfer:
        transfer += guest.gift.minor;
      case null:
        break;
    }
  }
  if (cash <= 0 || transfer <= 0) return null;
  int capped(int value) => value > difference.minor ? difference.minor : value;
  return GiftDifferenceSplit(
    whole: difference,
    cash: Money(capped(cash), difference.currency),
    transfer: Money(capped(transfer), difference.currency),
  );
}

/// The gold lines the reconcile strip shows (Story 16.5): the gold codes the
/// guest list holds, with what is recorded and the difference, in the order
/// of [EventTotals.gold]. Gold that is only recorded, with none on the list,
/// is in Thu and Tổng and has no line here.
List<EventGoldRow> goldReconcileRows(EventTotals totals) => [
  for (final row in totals.gold)
    if (row.listed.minor > 0) row,
];

/// The accounts a gold income of [goldCode] may go to, in the order of the
/// book: the Household gold accounts of that type and the member's own
/// private funds in it (the snapshot holds no one else's), as far as a new
/// transaction may use them.
List<Account> goldRecordAccounts(LedgerSnapshot snapshot, String goldCode) => [
  for (final account in pickableAccounts(snapshot))
    if (account.currency == goldCode) account,
];

/// The category of the income of event [eventId] recorded last (by
/// `occurredAt`, then ID), as it stands now (a deleted one resolved), or
/// `null` when the event has no income. A deleted transaction does not count.
String? lastGiftCategoryId(LedgerSnapshot snapshot, String eventId) {
  Income? last;
  for (final transaction in snapshot.transactions) {
    if (transaction is! Income ||
        transaction.eventId != eventId ||
        transaction.deletedAt != null) {
      continue;
    }
    if (last == null) {
      last = transaction;
      continue;
    }
    final byTime = transaction.occurredAt.compareTo(last.occurredAt);
    if (byTime > 0 || (byTime == 0 && transaction.id.compareTo(last.id) > 0)) {
      last = transaction;
    }
  }
  if (last == null) return null;
  final categories = <String, Category>{
    for (final category in snapshot.categories) category.id: category,
  };
  return effectiveCategoryId(last.categoryId, categories);
}

/// A slice of the donut "Chi theo Danh mục".
@immutable
final class EventCategoryShare implements ChartShare {
  /// Creates the slice.
  const new({
    required this.id,
    required this.amount,
    required this.percent,
    required this.slot,
  });

  @override
  final String id;

  @override
  final int amount;

  @override
  final int? percent;

  @override
  final ChartSlot slot;

  @override
  bool operator ==(Object other) =>
      other is EventCategoryShare &&
      other.id == id &&
      other.amount == amount &&
      other.percent == percent &&
      other.slot == slot;

  @override
  int get hashCode => Object.hash(id, amount, percent, slot);

  // An amount is kept out of logs.
  @override
  String toString() => 'EventCategoryShare($id)';
}

/// The slices of the donut: the categories of [totals] with a Chi above 0,
/// the largest first (ties by ID), each with its whole percent and the
/// colour `chart-<place + 1>` ([chartSlotAt], hatched from the 9th on).
List<EventCategoryShare> chartCategoryShares(EventTotals totals) {
  final rows =
      [
        for (final MapEntry(:key, :value) in totals.spentByCategory.entries)
          if (value.minor > 0) (id: key, amount: value.minor),
      ]..sort((a, b) {
        final byAmount = b.amount.compareTo(a.amount);
        return byAmount != 0 ? byAmount : a.id.compareTo(b.id);
      });
  final percents = wholePercents([for (final row in rows) row.amount]);
  return List.unmodifiable([
    for (final (place, row) in rows.indexed)
      EventCategoryShare(
        id: row.id,
        amount: row.amount,
        percent: percents[place],
        slot: chartSlotAt(place),
      ),
  ]);
}

/// A row of the chart "Tiền mừng theo quan hệ": a relation, how many guests
/// gave and what they gave.
@immutable
final class RelationGiftRow {
  /// Creates the row.
  const new({
    required this.relation,
    required this.guestCount,
    required this.total,
  });

  /// The relation as first written; empty for guests without one.
  final String relation;

  /// How many guests of the relation gave gift money.
  final int guestCount;

  /// What they gave.
  final Money total;

  @override
  bool operator ==(Object other) =>
      other is RelationGiftRow &&
      other.relation == relation &&
      other.guestCount == guestCount &&
      other.total == total;

  @override
  int get hashCode => Object.hash(relation, guestCount, total);

  // Names and amounts stay out of logs.
  @override
  String toString() => 'RelationGiftRow($guestCount)';
}

/// The rows of the relation chart, the largest total first (ties by name):
/// the amounts are `totals.giftByRelation`, the counts those of [guests] that
/// gave gift money (a gift in the main currency above 0, as in
/// [eventTotals]).
List<RelationGiftRow> relationGiftRows(
  EventTotals totals,
  Iterable<EventGuest> guests,
) {
  final counts = <String, int>{};
  for (final guest in guests) {
    if (guest.deletedAt != null ||
        guest.gift.minor <= 0 ||
        guest.gift.currency != totals.net.currency) {
      continue;
    }
    final key = guest.relation.trim().toLowerCase();
    counts[key] = (counts[key] ?? 0) + 1;
  }
  final rows =
      [
        for (final MapEntry(:key, :value) in totals.giftByRelation.entries)
          RelationGiftRow(
            relation: key,
            guestCount: counts[key.toLowerCase()] ?? 0,
            total: value,
          ),
      ]..sort((a, b) {
        final byTotal = b.total.minor.compareTo(a.total.minor);
        return byTotal != 0 ? byTotal : a.relation.compareTo(b.relation);
      });
  return List.unmodifiable(rows);
}

/// How many of the budget lines [rows] are over their plan.
int overPlanCount(Iterable<EventBudgetVsActual> rows) =>
    rows.where((row) => row.actual.minor > row.planned.minor).length;
