import 'package:meta/meta.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';

/// An amount of money: a signed whole number of the currency's minor unit
/// ([minor]) and its ISO 4217 code ([currency]). Never a `double`.
@immutable
final class Money {
  /// Creates [minor] minor units of [currency], for example
  /// `Money(150050, 'USD')` for US$1,500.50.
  const new(this.minor, this.currency);

  /// The amount in the minor unit of [currency], negative for a debt or an
  /// outflow.
  final int minor;

  /// The ISO 4217 code, for example `VND`.
  final String currency;

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => 'Money($minor $currency)';
}

/// How many digits [currency] has after the decimal mark: 0 for VND, 2 for
/// USD, EUR and every other ISO code, and for a gold code (AD-31) 2 for chi,
/// 3 for luong and 2 for gram.
int minorDigitsOf(String currency) => switch (currency) {
  'VND' => 0,
  _ when currency.startsWith('XAU-') => switch (parseCurrencyCode(currency)) {
    Ok(:final value) => value.minorDigits,
    Err() => 2,
  },
  _ => 2,
};
