import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

// Currency codes: ISO 4217 or a gold code (AD-31).
//
// A gold code is `XAU-<CHI|LUONG|GRAM>-<uuid v7>`. The Firestore Rules check
// the same format (`isGoldCode` in `firestore.rules`); keep the two in step.

/// The unit a gold type is counted in.
enum GoldUnit {
  /// 1 chi = 3.75 g, 2 minor digits.
  chi('CHI', 2),

  /// 1 luong = 10 chi = 37.5 g, 3 minor digits.
  luong('LUONG', 3),

  /// 1 g, 2 minor digits.
  gram('GRAM', 2);

  new(this.codeName, this.minorDigits);

  /// The unit as written in a gold code and in the `unit` field.
  final String codeName;

  /// How many digits the quantity has after the decimal mark.
  final int minorDigits;

  /// The unit with [codeName] `name`, or `null`.
  static GoldUnit? fromCodeName(String name) {
    for (final unit in values) {
      if (unit.codeName == name) return unit;
    }
    return null;
  }
}

/// A parsed currency code.
@immutable
sealed class CurrencyCode {
  const new();

  /// The code as written.
  String get code;

  /// How many digits the currency has after the decimal mark.
  int get minorDigits;

  @override
  bool operator ==(Object other) =>
      other is CurrencyCode &&
      other.runtimeType == runtimeType &&
      other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'CurrencyCode($code)';
}

/// An ISO 4217 currency such as `VND` or `USD`.
final class IsoCurrencyCode extends CurrencyCode {
  /// Creates the code; use [parseCurrencyCode] for text of unknown shape.
  const new(this.code);

  @override
  final String code;

  @override
  int get minorDigits => code == 'VND' ? 0 : 2;
}

/// A gold type code, `XAU-<unit>-<uuid v7>`.
final class GoldCurrencyCode extends CurrencyCode {
  /// Creates the code; use [parseCurrencyCode] for text of unknown shape.
  const new(this.unit, this.id);

  /// The unit of the gold type.
  final GoldUnit unit;

  /// The lower-case uuid v7 of the gold type.
  final String id;

  @override
  String get code => 'XAU-${unit.codeName}-$id';

  @override
  int get minorDigits => unit.minorDigits;
}

/// The source of the regex of a gold code (the Rules use the same text).
const String goldCodePattern =
    '^XAU-(CHI|LUONG|GRAM)-'
    r'([0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12})$';

final RegExp _goldCodeFormat = RegExp(goldCodePattern);
final RegExp _isoCodeFormat = RegExp(r'^[A-Z]{3}$');

/// Whether [code] is a well-formed gold code.
bool isGoldCode(String code) => _goldCodeFormat.hasMatch(code);

/// Reads [code] as an ISO 4217 or a gold code; anything else, such as a wrong
/// unit, a uuid that is not v7, lower case ISO letters or `XAU` alone, gives
/// [InvalidDataFailure].
Result<CurrencyCode, Failure> parseCurrencyCode(String code) {
  final gold = _goldCodeFormat.firstMatch(code);
  if (gold != null) {
    final unit = GoldUnit.fromCodeName(gold.group(1)!);
    if (unit != null) return Ok(GoldCurrencyCode(unit, gold.group(2)!));
  }
  // XAU alone is the prefix of gold codes, not a currency of the app.
  if (code != 'XAU' && _isoCodeFormat.hasMatch(code)) {
    return Ok(IsoCurrencyCode(code));
  }
  return const Err(InvalidDataFailure());
}

/// The gold code for a gold type of [unit] with uuid v7 [uuidV7], or
/// [InvalidDataFailure] when [uuidV7] is not a lower-case uuid v7.
Result<String, Failure> goldCodeFor(GoldUnit unit, String uuidV7) {
  final code = 'XAU-${unit.codeName}-$uuidV7';
  return isGoldCode(code) ? Ok(code) : const Err(InvalidDataFailure());
}

// Grams in one unit as a fraction: chi 15/4, luong 75/2, gram 1.
(int, int) _gramsPer(GoldUnit unit) => switch (unit) {
  GoldUnit.chi => (15, 4),
  GoldUnit.luong => (75, 2),
  GoldUnit.gram => (1, 1),
};

/// A quantity of [minor] minor units of unit [from], in the minor units of
/// unit [to], rounded half to even. For display only: stored amounts stay in
/// the unit of their gold type. 1.25 luong (`1250`) is 12.5 chi (`1250`) and
/// 46.88 g (`4688`).
int convertGoldQuantity(
  int minor, {
  required GoldUnit from,
  required GoldUnit to,
}) {
  if (from == to) return minor;
  final (fromNum, fromDen) = _gramsPer(from);
  final (toNum, toDen) = _gramsPer(to);
  final numerator =
      BigInt.from(minor) *
      BigInt.from(10).pow(to.minorDigits) *
      BigInt.from(fromNum * toDen);
  final denominator =
      BigInt.from(10).pow(from.minorDigits) * BigInt.from(fromDen * toNum);
  final quotient = numerator ~/ denominator;
  final twiceRemainder = numerator.remainder(denominator).abs() * BigInt.two;
  final roundAway =
      twiceRemainder > denominator ||
      (twiceRemainder == denominator && quotient.isOdd);
  if (!roundAway) return quotient.toInt();
  return (numerator.isNegative ? quotient - BigInt.one : quotient + BigInt.one)
      .toInt();
}
