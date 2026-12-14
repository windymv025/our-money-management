import 'package:our_money/domain/money/market_snapshot.dart';

// Reading the shared price snapshot (Story 16.3, AD-31).

/// Reads `market_prices/latest`. The app never fetches a price from a
/// source itself and never writes the snapshot: the server does.
abstract interface class MarketPricesRepository {
  /// The snapshot on every change, through one listener kept outside the
  /// `LedgerStore`. The device cache answers first and offline; an
  /// [MarketSnapshot] with no price means the server never fetched a price.
  Stream<MarketSnapshot> watch();
}

/// A [MarketPricesRepository] that never has a price: what the app uses
/// until Firestore is wired in, and what tests get by default.
final class UnavailableMarketPrices implements MarketPricesRepository {
  /// Creates the repository.
  const new();

  @override
  Stream<MarketSnapshot> watch() => Stream.value(const MarketSnapshot());
}
