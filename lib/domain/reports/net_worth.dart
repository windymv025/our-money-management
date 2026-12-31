import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_type.dart';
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
/// An account in a gold code (Story 16.1) is valued at the price of today in
/// [goldTypes] at every point, whatever rate its transactions kept; a gold
/// type with no usable price counts nothing.
/// Balances use [balanceContribution] and group by `occurred_on`. Nothing is
/// stored (AD-11).
List<NetWorthPoint> netWorthTrend(
  LedgerSnapshot snapshot,
  String mainCurrency, {
  required int startDay,
  required CalendarDay today,
  int maxPeriods = defaultNetWorthPeriods,
  Map<String, GoldType> goldTypes = const {},
}) {
  final ledger = _CountedLedger.of(snapshot, mainCurrency, goldTypes);

  final currentPeriod = periodOf(today, startDay: startDay);
  final periods = <Period>[currentPeriod];
  final first = ledger.earliest;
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
    final balances = {...ledger.opening};
    for (final move in ledger.moves) {
      if (move.day.isAfter(cutoff)) continue;
      balances[move.accountId] = balances[move.accountId]! + move.minor;
    }
    var assets = 0;
    var debt = 0;
    for (final MapEntry(:key, value: quantity) in balances.entries) {
      final balance = ledger.valueOf(key, quantity);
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

/// The net worth ([NetWorthPoint.net]) at the end of each of [days], in minor
/// units of [mainCurrency], by the rules of [netWorthTrend]: the balance the
/// book shows next to each day. Every entry up to a day counts, by
/// `occurred_on`, later than today too. One pass over the ledger, however
/// many days.
Map<CalendarDay, int> netWorthByDay(
  LedgerSnapshot snapshot,
  String mainCurrency, {
  required Iterable<CalendarDay> days,
  Map<String, GoldType> goldTypes = const {},
}) {
  final ledger = _CountedLedger.of(snapshot, mainCurrency, goldTypes);
  final moves = [...ledger.moves]..sort((a, b) => a.day.compareTo(b.day));
  final balances = {...ledger.opening};
  // The sum of what is not gold; gold is valued as a whole quantity.
  var plain = 0;
  for (final MapEntry(:key, :value) in balances.entries) {
    if (!ledger.isGold(key)) plain += value;
  }
  final result = <CalendarDay, int>{};
  var next = 0;
  for (final day in days.toSet().toList()..sort((a, b) => a.compareTo(b))) {
    while (next < moves.length && !moves[next].day.isAfter(day)) {
      final (:accountId, day: _, :minor) = moves[next++];
      if (ledger.isGold(accountId)) {
        balances[accountId] = balances[accountId]! + minor;
      } else {
        plain += minor;
      }
    }
    var net = plain;
    for (final id in ledger.goldCodes.keys) {
      net += ledger.valueOf(id, balances[id]!);
    }
    result[day] = net;
  }
  return result;
}

/// The accounts of a ledger that count in the net worth, with their opening
/// balances and what each transaction adds to them.
final class _CountedLedger {
  factory of(
    LedgerSnapshot snapshot,
    String mainCurrency,
    Map<String, GoldType> goldTypes,
  ) {
    final counted = <String, Account>{
      for (final account in snapshot.accounts)
        if (account.deletedAt == null &&
            account.includeInTotal &&
            account.type != AccountType.debitCard)
          account.id: account,
    };
    // The gold code of each counted gold account: its balance is a quantity
    // of gold until it is valued.
    final goldCodes = <String, String>{
      for (final account in counted.values)
        if (isGoldCode(account.initialBalance.currency))
          account.id: account.initialBalance.currency,
    };
    final opening = <String, int>{
      for (final account in counted.values)
        account.id: goldCodes.containsKey(account.id)
            ? account.initialBalance.minor
            : _openingInMain(account, mainCurrency),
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
        final goldCode = goldCodes[key.accountId];
        final minor = goldCode == null
            ? _inMain(transaction, value, mainCurrency)
            : (value.currency == goldCode ? value.minor : null);
        if (minor == null) continue;
        moves.add((
          accountId: key.accountId,
          day: transaction.occurredOn,
          minor: minor,
        ));
      }
    }
    return _CountedLedger._(
      mainCurrency: mainCurrency,
      goldTypes: goldTypes,
      goldCodes: goldCodes,
      opening: opening,
      moves: moves,
      earliest: earliest,
    );
  }

  const new _({
    required this.mainCurrency,
    required this.goldTypes,
    required this.goldCodes,
    required this.opening,
    required this.moves,
    required this.earliest,
  });

  final String mainCurrency;
  final Map<String, GoldType> goldTypes;

  /// The gold code of each counted gold account.
  final Map<String, String> goldCodes;

  /// The opening balance of each counted account: in the main currency, or a
  /// quantity of gold.
  final Map<String, int> opening;
  final List<({String accountId, CalendarDay day, int minor})> moves;

  /// The day of the first live transaction, or `null`.
  final CalendarDay? earliest;

  bool isGold(String accountId) => goldCodes.containsKey(accountId);

  /// [balance] of account [accountId] in the main currency.
  int valueOf(String accountId, int balance) {
    final code = goldCodes[accountId];
    return code == null
        ? balance
        : _goldInMain(balance, code, mainCurrency, goldTypes);
  }
}

/// [quantity] of gold [code] in the main currency at the price of its gold
/// type; 0 when there is no type or no usable price.
int _goldInMain(
  int quantity,
  String code,
  String mainCurrency,
  Map<String, GoldType> goldTypes,
) {
  final type = goldTypes[code];
  if (type == null) return 0;
  return switch (valueOfGold(Money(quantity, code), type, mainCurrency)) {
    Ok(:final value) => value.minor,
    Err() => 0,
  };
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
