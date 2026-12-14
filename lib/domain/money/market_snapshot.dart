import 'package:freezed_annotation/freezed_annotation.dart';

part 'market_snapshot.freezed.dart';

// The shared price snapshot (Story 16.3, AD-31): gold prices and exchange
// rates the server fetched from public sources into `market_prices/latest`.
// They are suggestions only; a household's rate changes only by the owner's
// Apply or auto-apply (AD-10). Every price is a decimal string in VND.

/// The gold price of one product, in VND for 1 chi.
@freezed
abstract class MarketGoldPrice with _$MarketGoldPrice {
  /// Creates a gold price. [buy] is the price the seller pays, the one gold
  /// is valued by (Q-GOLD-2).
  const factory({
    required String priceKey,
    required String labelVi,
    required String labelEn,
    required String buy,
    required String sell,
    required String source,
    required DateTime fetchedAt,
    DateTime? sourceTime,
  }) = _MarketGoldPrice;
}

/// The exchange rate of one currency, in VND for 1 unit of it.
@freezed
abstract class MarketFxRate with _$MarketFxRate {
  /// Creates an exchange rate for the ISO 4217 [code].
  const factory({
    required String code,
    required String vndPerUnit,
    required String source,
    required DateTime fetchedAt,
    DateTime? sourceTime,
  }) = _MarketFxRate;
}

/// How one source of prices is doing.
@freezed
abstract class MarketSourceStatus with _$MarketSourceStatus {
  /// Creates the status of the source [id].
  const factory({
    required String id,
    required bool ok,
    required int consecutiveFailures,
    DateTime? lastSuccessAt,
  }) = _MarketSourceStatus;
}

/// What `market_prices/latest` says. It holds nothing about a user.
@freezed
abstract class MarketSnapshot with _$MarketSnapshot {
  /// Creates a snapshot. With no argument it is the snapshot of an app
  /// where the server never fetched a price: it shows nothing. [updatedAt]
  /// is when the server last took a price.
  const factory({
    @Default({}) Map<String, MarketGoldPrice> gold,
    @Default({}) Map<String, MarketFxRate> fx,
    @Default({}) Map<String, MarketSourceStatus> sources,
    DateTime? updatedAt,
  }) = _MarketSnapshot;

  const new _();

  /// Whether there is no price at all.
  bool get isEmpty => gold.isEmpty && fx.isEmpty;
}
