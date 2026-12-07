import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/money.dart';

// Rates of an entry in another currency and of a transfer across currencies
// (Story 7.9, FR-11, AD-10).
//
// A rate here is a decimal string like in `fx.dart`. The rate between the two
// sides of a transfer (source to destination) is only worked out to show it;
// what is stored is `fx_to_main` and `to_fx_to_main`.

/// How many digits after the `.` a worked-out rate keeps (the limit of the
/// rules, [maxRateDecimals]).
const int _rateScale = maxRateDecimals;

/// [numerator] / [denominator] as a canonical rate string with at most
/// [maxRateDecimals] decimals (rounded half up), or `null` when it is not a
/// usable rate (zero, negative, or too long).
String? _ratio(BigInt numerator, BigInt denominator) {
  if (denominator <= BigInt.zero || numerator <= BigInt.zero) return null;
  final scaled = numerator * BigInt.from(10).pow(_rateScale);
  final quotient =
      (scaled * BigInt.two + denominator) ~/ (denominator * BigInt.two);
  final digits = quotient.toString().padLeft(_rateScale + 1, '0');
  final whole = digits.substring(0, digits.length - _rateScale);
  final fraction = digits.substring(digits.length - _rateScale);
  return normalizeRateInput('$whole.$fraction');
}

/// The rate between two amounts: how many major units of [to]'s currency one
/// major unit of [from]'s currency is worth, as the amounts say. `null` when
/// either amount is not above zero or the result is not a usable rate.
///
/// For display and for the rates of a transfer; the amounts are not changed.
String? derivedPairRate(Money from, Money to) {
  if (from.minor <= 0 || to.minor <= 0) return null;
  return _ratio(
    BigInt.from(to.minor) * BigInt.from(10).pow(minorDigitsOf(from.currency)),
    BigInt.from(from.minor) * BigInt.from(10).pow(minorDigitsOf(to.currency)),
  );
}

/// The rate from [from] to [to] that the household's current [rates] imply:
/// each currency's `fx_to_main` ([main] is worth 1), the rate of [from]
/// divided by the rate of [to]. `null` when a currency has no valid rate.
String? pairRateFromCurrent({
  required String from,
  required String to,
  required String main,
  required Map<String, String> rates,
}) {
  final fromRate = from == main ? '1' : normalizeRateInput(rates[from] ?? '');
  final toRate = to == main ? '1' : normalizeRateInput(rates[to] ?? '');
  if (fromRate == null || toRate == null) return null;
  final (fromUnits, fromDecimals) = _unitsOf(fromRate);
  final (toUnits, toDecimals) = _unitsOf(toRate);
  return _ratio(
    fromUnits * BigInt.from(10).pow(toDecimals),
    toUnits * BigInt.from(10).pow(fromDecimals),
  );
}

(BigInt, int) _unitsOf(String rate) {
  final parts = rate.split('.');
  return (BigInt.parse(parts.join()), parts.length == 2 ? parts[1].length : 0);
}

/// The rates a transfer across currencies stores.
typedef TransferRates = ({String? fxToMain, String toFxToMain});

/// The rates to store for a transfer of [amount] that gives [toAmount] in
/// another currency, in a household with main currency [main] and current
/// [rates]; `null` when they cannot be worked out (the same currency, an
/// amount not above zero, or a current rate missing).
///
/// - The destination is the main currency: `toFxToMain` is `"1"` and
///   `fxToMain` is what the amounts say.
/// - The source is the main currency: `fxToMain` is `null` and `toFxToMain`
///   is what the amounts say.
/// - Neither is: both are the rates of their currencies, [keepFxToMain] and
///   [keepToFxToMain] (those of a stored transfer between the same two
///   currencies) first, then the current ones.
TransferRates? transferRatesOf({
  required Money amount,
  required Money toAmount,
  required String main,
  required Map<String, String> rates,
  String? keepFxToMain,
  String? keepToFxToMain,
}) {
  if (amount.currency == toAmount.currency) return null;
  if (toAmount.currency == main) {
    final rate = derivedPairRate(amount, toAmount);
    return rate == null ? null : (fxToMain: rate, toFxToMain: '1');
  }
  if (amount.currency == main) {
    final rate = derivedPairRate(toAmount, amount);
    return rate == null ? null : (fxToMain: null, toFxToMain: rate);
  }
  final from = normalizeRateInput(keepFxToMain ?? rates[amount.currency] ?? '');
  final to = normalizeRateInput(
    keepToFxToMain ?? rates[toAmount.currency] ?? '',
  );
  return from == null || to == null ? null : (fxToMain: from, toFxToMain: to);
}
