import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';

// Gold quantities as people type and read them (Story 16.2, AD-31).
//
// A quantity is a `Money` in a gold code, so the digits after the decimal mark
// come from the unit (chi 2, luong 3, gram 2) and everything stays integer.

/// The short name of [unit] in [language]: `chỉ`, `lượng`, `g` in Vietnamese
/// and `chi`, `luong`, `g` in English.
String goldUnitSymbol(GoldUnit unit, AppLanguage language) =>
    switch ((unit, language)) {
      (GoldUnit.chi, AppLanguage.vi) => 'chỉ',
      (GoldUnit.chi, AppLanguage.en) => 'chi',
      (GoldUnit.luong, AppLanguage.vi) => 'lượng',
      (GoldUnit.luong, AppLanguage.en) => 'luong',
      (GoldUnit.gram, _) => 'g',
    };

/// The unit of the gold code [code], or `null` when it is not a gold code.
GoldUnit? goldUnitOfCode(String code) => switch (parseCurrencyCode(code)) {
  Ok(value: GoldCurrencyCode(:final unit)) => unit,
  _ => null,
};

/// Reads [text] typed in [language] as a quantity of the gold code [code]:
/// the decimal mark of the language, no thousands marks needed, and no more
/// digits after it than the unit has (`0,5` chi is 50; `0,555` chi is
/// [AmountInputError.tooManyFractionDigits]). Integer maths only.
Result<Money, AmountInputError> parseGoldQuantity(
  String text,
  String code,
  AppLanguage language,
) => parseMoneyInput(text, code, language);

/// [quantity] as the field shows it, digits only: no sign, no unit, no
/// grouping, with the decimal mark of [language] and without trailing zeros
/// (`12,5`, `0,05`, `3`). Empty for zero.
String goldQuantityText(Money quantity, AppLanguage language) {
  if (quantity.minor == 0) return '';
  final digits = minorDigitsOf(quantity.currency);
  final padded = quantity.minor.abs().toString().padLeft(digits + 1, '0');
  final whole = padded.substring(0, padded.length - digits);
  final fraction = padded
      .substring(padded.length - digits)
      .replaceFirst(RegExp(r'0+$'), '');
  final mark = language == AppLanguage.vi ? ',' : '.';
  final text = fraction.isEmpty ? whole : '$whole$mark$fraction';
  return quantity.minor < 0 ? '$minusSign$text' : text;
}

/// The same [quantity] in the other two units, for the line "= 1,25 lượng =
/// 46,88 g": half-even rounded, display only. Empty when [quantity] is not
/// gold.
List<Money> goldUnitEquivalents(Money quantity) {
  final unit = goldUnitOfCode(quantity.currency);
  if (unit == null) return const [];
  // The uuid of the type, the same for the other units.
  final id = quantity.currency.split('-').skip(2).join('-');
  return [
    for (final other in GoldUnit.values)
      if (other != unit)
        Money(
          convertGoldQuantity(quantity.minor, from: unit, to: other),
          'XAU-${other.codeName}-$id',
        ),
  ];
}

/// How much gold [amount] buys at [price] (the main currency per whole unit,
/// a rate string): `amount / price` in the minor units of [goldCode], rounded
/// half to even. `null` when [amount] is not above zero, [price] is not a
/// valid rate or the result is beyond the largest amount.
Money? goldQuantityFor(Money amount, String price, String goldCode) {
  if (amount.minor <= 0 || !isValidRate(price)) return null;
  final parts = price.split('.');
  final priceDecimals = parts.length == 2 ? parts[1].length : 0;
  final priceUnits = BigInt.parse(parts.join());
  // quantity minor = amount minor / 10^digits(amount) / (priceUnits /
  // 10^priceDecimals) × 10^digits(gold).
  final numerator =
      BigInt.from(amount.minor) *
      BigInt.from(10).pow(minorDigitsOf(goldCode) + priceDecimals);
  final denominator =
      priceUnits * BigInt.from(10).pow(minorDigitsOf(amount.currency));
  var quotient = numerator ~/ denominator;
  final twice = numerator.remainder(denominator) * BigInt.two;
  if (twice > denominator || (twice == denominator && quotient.isOdd)) {
    quotient += BigInt.one;
  }
  if (quotient <= BigInt.zero || quotient > BigInt.from(maxMinorAmount)) {
    return null;
  }
  return Money(quotient.toInt(), goldCode);
}

/// How the rate of a transfer between a gold account and an account in the
/// main currency is shown (Story 16.2): as the price of one unit of gold in
/// the main currency.
enum GoldPriceView {
  /// Not a gold trade: the rate is the usual source-to-destination rate.
  none,

  /// Gold goes out for money: the rate is the price, source to destination.
  sell,

  /// Money goes out for gold: the price is the destination-to-source rate,
  /// the inverse of the stored source-to-destination one.
  buy,
}

/// The [GoldPriceView] of a transfer from [source] to [destination] (currency
/// codes) in a household whose main currency is [main].
GoldPriceView goldPriceViewOf({
  required String source,
  required String destination,
  required String main,
}) {
  if (isGoldCode(source) && destination == main) return GoldPriceView.sell;
  if (isGoldCode(destination) && source == main) return GoldPriceView.buy;
  return GoldPriceView.none;
}
