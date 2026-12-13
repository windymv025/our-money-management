import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';

part 'gold_type.freezed.dart';

// Gold types and the value of gold (Story 16.1, AD-31, AD-10).
//
// A gold type is a commodity currency: its code is `XAU-<unit>-<uuid v7>`, a
// quantity is a `Money` in that code, and its conversion price is the
// `fx_to_main` of its document. A value is never stored.

/// The longest label of a gold type.
const int maxGoldLabelLength = 40;

/// Where the rate of a gold type came from.
enum RateSource {
  /// Typed by a person.
  manual('manual'),

  /// Taken from a market price the owner applied.
  market('market');

  new(this.wireName);

  /// The value stored in `rate_source`.
  final String wireName;

  /// The source stored as [value], or `null`.
  static RateSource? fromWire(Object? value) {
    for (final source in values) {
      if (source.wireName == value) return source;
    }
    return null;
  }
}

/// Who can see a gold type.
@freezed
sealed class GoldTypeVisibility with _$GoldTypeVisibility {
  /// A Household gold type: every member sees it.
  const factory shared() = SharedGoldType;

  /// A private gold type: only the member with [membershipId] sees it.
  const factory private(String membershipId) = PrivateGoldType;
}

/// A gold type (Loại vàng). The code, the unit and the kind never change.
@freezed
abstract class GoldType with _$GoldType {
  /// Creates a gold type.
  const factory({
    required String code,
    required String label,
    required GoldUnit unit,
    required String fxToMain,
    required GoldTypeVisibility visibility,

    /// The key of the market price this type follows, if any.
    String? priceKey,
    @Default(RateSource.manual) RateSource rateSource,
    DateTime? rateSourceAt,

    /// `server_updated_at`: when the document last changed; `null` for a
    /// type not stored yet or while its write is pending.
    DateTime? changedAt,
  }) = _GoldType;
}

/// A gold type as a person typed it, checked.
typedef GoldTypeInput = ({String label, String fxToMain});

/// Checks the [label] (1 to [maxGoldLabelLength] characters once trimmed) and
/// the conversion price [priceText] of a gold type, which [normalizeRateInput]
/// turns into the canonical decimal string. Anything else gives
/// [InvalidDataFailure].
Result<GoldTypeInput, Failure> validateGoldTypeInput({
  required String label,
  required String priceText,
}) {
  final trimmed = label.trim();
  if (trimmed.isEmpty || trimmed.runes.length > maxGoldLabelLength) {
    return const Err(InvalidDataFailure());
  }
  final price = normalizeRateInput(priceText);
  if (price == null) return const Err(InvalidDataFailure());
  return Ok((label: trimmed, fxToMain: price));
}

/// Whether [type] could be stored: a well-formed gold code whose unit is the
/// unit of the type, a label and a price [validateGoldTypeInput] gives back
/// unchanged.
bool isWellFormedGoldType(GoldType type) {
  final parsed = parseCurrencyCode(type.code);
  if (parsed is! Ok<CurrencyCode, Failure> ||
      parsed.value is! GoldCurrencyCode ||
      (parsed.value as GoldCurrencyCode).unit != type.unit) {
    return false;
  }
  final input = validateGoldTypeInput(
    label: type.label,
    priceText: type.fxToMain,
  );
  return input is Ok<GoldTypeInput, Failure> &&
      input.value.label == type.label &&
      input.value.fxToMain == type.fxToMain;
}

/// The gold type with [code]: a Household one first, then one of the
/// signed-in member's private ones; `null` when there is none.
GoldType? lookupGoldType(
  String code,
  Iterable<GoldType> shared,
  Iterable<GoldType> private,
) {
  for (final type in shared) {
    if (type.code == code) return type;
  }
  for (final type in private) {
    if (type.code == code) return type;
  }
  return null;
}

/// The text of a gold type in a file: `label (unit)`, for example
/// `SJC (chi)`. The quantity next to it is in that unit.
String goldCurrencyText(GoldType type) => '${type.label} (${type.unit.name})';

/// The currency cell of an export: [goldCurrencyText] for a gold code whose
/// type is in [types], otherwise [code] as it is.
String currencyText(String code, Map<String, GoldType> types) {
  final type = types[code];
  return type == null ? code : goldCurrencyText(type);
}

/// The gold type a file names with [text] (`label (unit)`, any case):
/// a Household type of [shared] first, then one of [private] (the
/// importer's own); `null` when there is none.
GoldType? goldTypeFromText(
  String text,
  Iterable<GoldType> shared,
  Iterable<GoldType> private,
) {
  final wanted = text.trim().toLowerCase();
  for (final list in [shared, private]) {
    for (final type in list) {
      if (goldCurrencyText(type).toLowerCase() == wanted) return type;
    }
  }
  return null;
}

/// The conversion price of [type] to the main currency: the price it carries.
/// Providers hand out Household types whose price is already the rate in
/// force (`effectiveRate`, Story 16.4).
String goldRateOf(GoldType type) => type.fxToMain;

/// What [quantity] of [type] is worth in [mainCurrency] at today's price:
/// the quantity times the price, through [convertMoney].
Result<Money, Failure> valueOfGold(
  Money quantity,
  GoldType type,
  String mainCurrency,
) {
  if (quantity.currency != type.code) return const Err(InvalidDataFailure());
  return convertMoney(
    quantity,
    rate: goldRateOf(type),
    toCurrency: mainCurrency,
  );
}

/// The value of some gold holdings and the gold codes that could not be
/// valued.
class GoldValuation {
  /// Creates the valuation.
  const new(this.value, this.unpriced);

  /// The sum of the valued holdings, in the main currency.
  final Money value;

  /// The gold codes left out because there is no such type or no usable
  /// price, once each and in the order met.
  final List<String> unpriced;
}

/// Values [holdings] (quantities in gold codes; other currencies are
/// ignored) in [mainCurrency] with [types] by code. A holding with no type
/// or no usable price is left out and its code listed in
/// [GoldValuation.unpriced].
GoldValuation valueGoldHoldings(
  Iterable<Money> holdings,
  String mainCurrency,
  Map<String, GoldType> types,
) {
  var total = 0;
  final unpriced = <String>[];
  for (final holding in holdings) {
    if (!isGoldCode(holding.currency)) continue;
    final type = types[holding.currency];
    final value = type == null
        ? null
        : valueOfGold(holding, type, mainCurrency);
    switch (value) {
      case Ok(:final value):
        total += value.minor;
      case _:
        if (!unpriced.contains(holding.currency)) {
          unpriced.add(holding.currency);
        }
    }
  }
  return GoldValuation(Money(total, mainCurrency), List.unmodifiable(unpriced));
}
