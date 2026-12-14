import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';

/// Field names of a gold type document `currencies/{code}` (Story 16.1,
/// AD-31), in the shared book and in a private zone.
abstract final class GoldTypeFields {
  /// `kind`: always `gold`.
  static const String kind = 'kind';

  /// `label`: the name, at most 40 characters.
  static const String label = 'label';

  /// `unit`: `chi`, `luong` or `gram`, as the code says.
  static const String unit = 'unit';

  /// `price_key`: the market price the type follows, or null.
  static const String priceKey = 'price_key';

  /// `fx_to_main`: the conversion price, a decimal string.
  static const String fxToMain = 'fx_to_main';

  /// `rate_source`: `manual` or `market`.
  static const String rateSource = 'rate_source';

  /// `rate_source_at`: when the price was taken from a market price.
  static const String rateSourceAt = 'rate_source_at';

  /// `server_updated_at`: the server time of the last write.
  static const String serverUpdatedAt = 'server_updated_at';
}

/// The value of `kind` of a gold type.
const String goldKind = 'gold';

/// The whole document of a new gold type. [serverUpdatedAt] is the server
/// time value of the adapter that writes it.
Map<String, Object?> goldTypeCreateMap(
  GoldType type, {
  required Object serverUpdatedAt,
}) => {
  GoldTypeFields.kind: goldKind,
  GoldTypeFields.label: type.label,
  GoldTypeFields.unit: type.unit.name,
  GoldTypeFields.priceKey: ?type.priceKey,
  GoldTypeFields.fxToMain: type.fxToMain,
  GoldTypeFields.rateSource: type.rateSource.wireName,
  GoldTypeFields.rateSourceAt: ?type.rateSourceAt?.toUtc(),
  GoldTypeFields.serverUpdatedAt: serverUpdatedAt,
};

/// The fields an edit merges: only what the rules let change (never the
/// kind or the unit).
Map<String, Object?> goldTypeUpdateMap(
  GoldType type, {
  required Object serverUpdatedAt,
}) => {
  GoldTypeFields.label: type.label,
  GoldTypeFields.priceKey: type.priceKey,
  GoldTypeFields.fxToMain: type.fxToMain,
  GoldTypeFields.rateSource: type.rateSource.wireName,
  GoldTypeFields.rateSourceAt: type.rateSourceAt?.toUtc(),
  GoldTypeFields.serverUpdatedAt: serverUpdatedAt,
};

/// Reads the gold type document [map] with the ID [code], or returns
/// [InvalidDataFailure] when it is not a gold type, its unit does not match
/// the code, or a field is missing or has the wrong type. A `rate_source_at`
/// must already be a `DateTime`.
Result<GoldType, Failure> goldTypeFromMap(
  String code,
  Map<String, Object?> map,
  GoldTypeVisibility visibility,
) {
  final parsed = parseCurrencyCode(code);
  if (parsed is! Ok<CurrencyCode, Failure> ||
      parsed.value is! GoldCurrencyCode) {
    return const Err(InvalidDataFailure());
  }
  final unit = (parsed.value as GoldCurrencyCode).unit;
  final label = map[GoldTypeFields.label];
  final price = map[GoldTypeFields.fxToMain];
  final priceKey = map[GoldTypeFields.priceKey];
  final at = map[GoldTypeFields.rateSourceAt];
  final source = RateSource.fromWire(map[GoldTypeFields.rateSource]);
  final changed = map[GoldTypeFields.serverUpdatedAt];
  if (map[GoldTypeFields.kind] != goldKind ||
      map[GoldTypeFields.unit] != unit.name ||
      label is! String ||
      price is! String ||
      (priceKey != null && priceKey is! String) ||
      (at != null && at is! DateTime) ||
      source == null) {
    return const Err(InvalidDataFailure());
  }
  return Ok(
    GoldType(
      code: code,
      label: label,
      unit: unit,
      fxToMain: price,
      visibility: visibility,
      priceKey: priceKey as String?,
      rateSource: source,
      rateSourceAt: at as DateTime?,
      changedAt: changed is DateTime ? changed : null,
    ),
  );
}
