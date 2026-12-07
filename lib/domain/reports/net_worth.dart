import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The most periods [netWorthTrend] returns by default.
const int defaultNetWorthPeriods = 12;

/// The household's assets, debt and net worth at the end of one period (the
/// `net-worth-chart` of S24), in minor units of the main currency.
@immutable
final class NetWorthPoint {
  /// Creates a point.
  const new({required this.period, required this.assets, required this.debt});

  /// The period the point is as of: its last day, or today for the current
  /// period.
  final Period period;

  /// The sum of the positive balances, 0 or more.
  final int assets;

  /// The sum of the negative balances, as a number of 0 or more.
  final int debt;

  /// [assets] minus [debt].
  int get net => assets - debt;

  @override
  bool operator ==(Object other) =>
      other is NetWorthPoint &&
      other.period == period &&
      other.assets == assets &&
      other.debt == debt;

  @override
  int get hashCode => Object.hash(period, assets, debt);

  @override
  String toString() => 'NetWorthPoint($period, assets: $assets, debt: $debt)';
}

/// The net worth trend of [snapshot]: one [NetWorthPoint] per period, oldest
/// first, from the period of the earliest transaction to the one that holds
/// [today], at most [maxPeriods] (the latest ones) and at least one.
///
/// A balance counts when its account is live and "Tính vào tổng" is on,
/// hidden accounts included; debit cards count nothing (their balance is on
/// the linked account). A point is as of the end of its period, the current
/// one as of [today], so later entries stay out. Positive balances are
/// assets, negative ones (loan, borrowed, overdraft, card debt) are debt.
///
/// Everything is in [mainCurrency]: an amount in another currency converts
/// through [convertMoney] at the rate saved on its transaction, and one
/// without a rate is left out. An opening balance in another currency converts
/// at the rate its account kept at creation, and is left out without one.
/// Balances use [balanceContribution] and group by `occurred_on`. Nothing is
/// stored (AD-11).
List<NetWorthPoint> netWorthTrend(
  LedgerSnapshot snapshot,
  String mainCurrency, {
  required int startDay,
  required CalendarDay today,
  int maxPeriods = defaultNetWorthPeriods,
}) {
  final counted = <String, Account>{
    for (final account in snapshot.accounts)
      if (account.deletedAt == null &&
          account.includeInTotal &&
          account.type != AccountType.debitCard)
        account.id: account,
  };
  final opening = <String, int>{
    for (final account in counted.values)
      account.id: _openingInMain(account, mainCurrency),
  };

  // What each transaction adds to a counted account, in the main currency.
  final moves = <({String accountId, CalendarDay day, int minor})>[];
  CalendarDay? earliest;
  for (final transaction in snapshot.transactions) {
    if (transaction.deletedAt != null) continue;
    final first = earliest;
    if (first == null || transaction.occurredOn.isBefore(first)) {
      earliest = transaction.occurredOn;
    }
    for (final MapEntry(:key, :value) in balanceContribution(
      transaction,
      snapshot,
    ).entries) {
      if (key is! Owned || !counted.containsKey(key.accountId)) continue;
      final minor = _inMain(transaction, value, mainCurrency);
      if (minor == null) continue;
      moves.add((
        accountId: key.accountId,
        day: transaction.occurredOn,
        minor: minor,
      ));
    }
  }

  final currentPeriod = periodOf(today, startDay: startDay);
  final periods = <Period>[currentPeriod];
  final first = earliest;
  if (first != null) {
    var period = currentPeriod;
    while (periods.length < maxPeriods &&
        first.utcMidnight.isBefore(period.start)) {
      final before = period.start.subtract(const Duration(days: 1));
      period = periodOf(
        CalendarDay(before.year, before.month, before.day),
        startDay: startDay,
      );
      periods.add(period);
    }
  }

  NetWorthPoint pointOf(Period period, CalendarDay cutoff) {
    final balances = {...opening};
    for (final move in moves) {
      if (move.day.isAfter(cutoff)) continue;
      balances[move.accountId] = balances[move.accountId]! + move.minor;
    }
    var assets = 0;
    var debt = 0;
    for (final balance in balances.values) {
      if (balance >= 0) {
        assets += balance;
      } else {
        debt -= balance;
      }
    }
    return NetWorthPoint(period: period, assets: assets, debt: debt);
  }

  return [
    for (final period in periods.reversed)
      pointOf(
        period,
        period == currentPeriod
            ? today
            : CalendarDay(period.end.year, period.end.month, period.end.day),
      ),
  ];
}

/// [money] of [transaction] in the main currency, or `null` when it has no
/// rate to convert at.
int? _inMain(Transaction transaction, Money money, String mainCurrency) {
  if (money.currency == mainCurrency) return money.minor;
  final rate = switch (transaction) {
    Transfer(:final amount, :final toFxToMain) =>
      money.currency == amount.currency ? transaction.fxToMain : toFxToMain,
    _ => transaction.fxToMain,
  };
  if (rate == null) return null;
  final converted = convertMoney(money, rate: rate, toCurrency: mainCurrency);
  return switch (converted) {
    Ok(:final value) => value.minor,
    Err() => null,
  };
}

/// The opening balance of [account] in the main currency: as it is, or
/// converted at the rate kept when the account was created
/// (`initialFxToMain`); 0 when it has no rate.
int _openingInMain(Account account, String mainCurrency) {
  final opening = account.initialBalance;
  if (opening.currency == mainCurrency) return opening.minor;
  final rate = account.initialFxToMain;
  if (rate == null) return 0;
  final converted = convertMoney(opening, rate: rate, toCurrency: mainCurrency);
  return switch (converted) {
    Ok(:final value) => value.minor,
    Err() => 0,
  };
}
