import 'package:meta/meta.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The planned and the real cost of one category of an event.
@immutable
final class EventBudgetVsActual {
  /// Creates the pair.
  const new({
    required this.categoryId,
    required this.planned,
    required this.actual,
  });

  /// The category, as it stands now (a deleted one resolved).
  final String categoryId;

  /// The sum of the budget items of the category.
  final Money planned;

  /// What the event's expenses in the category cost, refunds taken off.
  final Money actual;

  @override
  bool operator ==(Object other) =>
      other is EventBudgetVsActual &&
      other.categoryId == categoryId &&
      other.planned == planned &&
      other.actual == actual;

  @override
  int get hashCode => Object.hash(categoryId, planned, actual);

  @override
  String toString() => 'EventBudgetVsActual($categoryId)';
}

/// Every number of an event (Story 15.1, AD-30), computed and never stored.
/// All money is in the main currency.
@immutable
final class EventTotals {
  /// Creates the totals.
  const new({
    required this.income,
    required this.spent,
    required this.net,
    required this.guestGiftTotal,
    required this.giftDifference,
    required this.guestCount,
    required this.attendeeCount,
    required this.spentByCategory,
    required this.giftByRelation,
    required this.budgetVsActual,
    this.budgetRemaining,
    this.budgetOver,
  });

  /// Thu: the income linked to the event.
  final Money income;

  /// Chi: the expenses linked to the event, refunds taken off.
  final Money spent;

  /// Tổng = [income] − [spent], signed.
  final Money net;

  /// The gift money of the guests on the list (in-kind gifts count for
  /// nothing).
  final Money guestGiftTotal;

  /// [guestGiftTotal] − [income]: the gift money not in the book yet when
  /// positive.
  final Money giftDifference;

  /// What is left of the budget, or `null` without a budget; zero when
  /// [spent] reached it.
  final Money? budgetRemaining;

  /// What [spent] is above the budget, or `null` without a budget; zero when
  /// within it.
  final Money? budgetOver;

  /// How many guests the event has.
  final int guestCount;

  /// The guests who come plus their companions.
  final int attendeeCount;

  /// What the event's expenses cost, by category ID.
  final Map<String, Money> spentByCategory;

  /// The gift money of the guests, by relation (the text as first written,
  /// compared without case and surrounding spaces).
  final Map<String, Money> giftByRelation;

  /// The planned and the real cost of each category that has a budget item.
  final List<EventBudgetVsActual> budgetVsActual;
}

/// The totals of [event] over [snapshot], in [mainCurrency].
///
/// - Thu and Chi count the event's income and expenses that are shown
///   ([ledgerVisibility], [balanceContribution]): not deleted, not of a
///   deleted account, and, because [snapshot] holds only what the member may
///   read, not the other members' private funds. A transfer and a fee never
///   count. An amount in another currency goes through its stored
///   `fxToMain` ([convertMoney]); one that cannot be converted is left out.
/// - Chi is split by [effectiveCategoryId].
/// - Guests that are deleted, and every guest of a deleted event, do not
///   count. Only a gift in [mainCurrency] counts (a guest has no rate), and
///   an in-kind gift counts in no total.
EventTotals eventTotals(
  Event event,
  LedgerSnapshot snapshot, {
  required String mainCurrency,
}) {
  Money zero() => Money(0, mainCurrency);
  final categories = <String, Category>{
    for (final category in snapshot.categories) category.id: category,
  };

  var income = 0;
  var spent = 0;
  final spentByCategory = <String, Money>{};
  for (final transaction in snapshot.transactions) {
    final (kind, eventId, categoryId) = switch (transaction) {
      Income(:final eventId, :final categoryId) => (1, eventId, categoryId),
      Expense(:final eventId, :final categoryId, :final feeOf) => (
        feeOf == null ? -1 : 0,
        eventId,
        categoryId,
      ),
      Transfer() => (0, null, ''),
    };
    if (kind == 0 || eventId != event.id) continue;
    if (balanceContribution(transaction, snapshot).isEmpty) continue;
    final amount = _inMain(
      transaction.amount,
      transaction.fxToMain,
      mainCurrency,
    );
    if (amount == null) continue;
    if (kind > 0) {
      income += amount;
    } else {
      spent += amount;
      final key = effectiveCategoryId(categoryId, categories);
      spentByCategory[key] = Money(
        (spentByCategory[key]?.minor ?? 0) + amount,
        mainCurrency,
      );
    }
  }

  final eventDeleted =
      event.deletedAt != null || snapshot.event(event.id)?.deletedAt != null;
  final guests = eventDeleted
      ? const <EventGuest>[]
      : [
          for (final guest in snapshot.eventGuests)
            if (guest.eventId == event.id && guest.deletedAt == null) guest,
        ];
  var giftTotal = 0;
  var attendees = 0;
  final giftByRelation = <String, Money>{};
  final relationKeys = <String, String>{};
  for (final guest in guests) {
    if (guest.attendance == GuestAttendance.yes) {
      attendees += 1 + guest.companions;
    }
    if (guest.gift.currency != mainCurrency || guest.gift.minor == 0) continue;
    giftTotal += guest.gift.minor;
    final relation = guest.relation.trim();
    final key = relationKeys.putIfAbsent(
      relation.toLowerCase(),
      () => relation,
    );
    giftByRelation[key] = Money(
      (giftByRelation[key]?.minor ?? 0) + guest.gift.minor,
      mainCurrency,
    );
  }

  final budget = event.budget;
  final hasBudget = budget != null && budget.currency == mainCurrency;
  final planned = <String, int>{};
  for (final item in event.budgetItems) {
    final categoryId = item.categoryId;
    if (categoryId == null || item.amount.currency != mainCurrency) continue;
    final key = effectiveCategoryId(categoryId, categories);
    planned[key] = (planned[key] ?? 0) + item.amount.minor;
  }

  return EventTotals(
    income: Money(income, mainCurrency),
    spent: Money(spent, mainCurrency),
    net: Money(income - spent, mainCurrency),
    guestGiftTotal: Money(giftTotal, mainCurrency),
    giftDifference: Money(giftTotal - income, mainCurrency),
    budgetRemaining: hasBudget
        ? Money(_atLeastZero(budget.minor - spent), mainCurrency)
        : null,
    budgetOver: hasBudget
        ? Money(_atLeastZero(spent - budget.minor), mainCurrency)
        : null,
    guestCount: guests.length,
    attendeeCount: attendees,
    spentByCategory: Map.unmodifiable(spentByCategory),
    giftByRelation: Map.unmodifiable(giftByRelation),
    budgetVsActual: List.unmodifiable([
      for (final MapEntry(:key, :value) in planned.entries)
        EventBudgetVsActual(
          categoryId: key,
          planned: Money(value, mainCurrency),
          actual: spentByCategory[key] ?? zero(),
        ),
    ]),
  );
}

int _atLeastZero(int value) => value < 0 ? 0 : value;

/// [amount] in [mainCurrency] minor units through [fxToMain], or `null` when
/// it cannot be converted.
int? _inMain(Money amount, String? fxToMain, String mainCurrency) {
  if (amount.currency == mainCurrency) return amount.minor;
  if (fxToMain == null) return null;
  return switch (convertMoney(
    amount,
    rate: fxToMain,
    toCurrency: mainCurrency,
  )) {
    Ok(:final value) => value.minor,
    Err() => null,
  };
}
