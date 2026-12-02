import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';

// Exchange rates and the one function that converts money (AD-10).
//
// A rate is a decimal string such as `"25000.5"`: how many major units of
// the target currency one major unit of the source currency is worth. Rates
// are stored in `fx_to_main` and `to_fx_to_main` and are never a `double`.

final RegExp _rateFormat = RegExp(r'^[0-9]+(\.[0-9]+)?$');
final RegExp _nonZeroDigit = RegExp('[1-9]');

/// Whether [rate] is a valid rate: plain digits with at most one `.` and
/// digits on both sides of it (no sign, exponent, comma or spaces), and
/// larger than zero.
bool isValidRate(String rate) =>
    _rateFormat.hasMatch(rate) && rate.contains(_nonZeroDigit);

/// Converts [amount] to [toCurrency] at [rate], the number of major units of
/// [toCurrency] for one major unit of the currency of [amount].
///
/// The product is exact (whole numbers of any size), moved by the difference
/// in decimals between the two currencies ([minorDigitsOf]), and rounded half
/// to even, the same way for negative amounts: 2.5 minor units become 2, 3.5
/// become 4 and −2.5 become −2.
///
/// - The same currency returns [amount] unchanged, whatever [rate] is.
/// - An invalid [rate] ([isValidRate]) or a result beyond [maxMinorAmount]
///   either way returns [InvalidDataFailure].
///
/// This is the only function that converts between currencies.
Result<Money, Failure> convertMoney(
  Money amount, {
  required String rate,
  required String toCurrency,
}) {
  if (amount.currency == toCurrency) return Ok(amount);
  if (!isValidRate(rate)) return const Err(InvalidDataFailure());
  final parts = rate.split('.');
  final rateDecimals = parts.length == 2 ? parts[1].length : 0;
  final rateUnits = BigInt.parse(parts.join());
  // minor(to) = minor(from) × rateUnits × 10^(digits(to) − digits(from) −
  // rateDecimals).
  final exponent =
      minorDigitsOf(toCurrency) - minorDigitsOf(amount.currency) - rateDecimals;
  var numerator = BigInt.from(amount.minor) * rateUnits;
  var denominator = BigInt.one;
  if (exponent >= 0) {
    numerator *= BigInt.from(10).pow(exponent);
  } else {
    denominator = BigInt.from(10).pow(-exponent);
  }
  final result = _divideHalfEven(numerator, denominator);
  if (result.abs() > BigInt.from(maxMinorAmount)) {
    return const Err(InvalidDataFailure());
  }
  return Ok(Money(result.toInt(), toCurrency));
}

/// [numerator] / [denominator] rounded half to even; [denominator] > 0.
BigInt _divideHalfEven(BigInt numerator, BigInt denominator) {
  // `~/` rounds toward zero; the remainder has the sign of the numerator.
  final quotient = numerator ~/ denominator;
  final twiceRemainder = numerator.remainder(denominator).abs() * BigInt.two;
  final roundAway =
      twiceRemainder > denominator ||
      (twiceRemainder == denominator && quotient.isOdd);
  if (!roundAway) return quotient;
  return numerator.isNegative ? quotient - BigInt.one : quotient + BigInt.one;
}
