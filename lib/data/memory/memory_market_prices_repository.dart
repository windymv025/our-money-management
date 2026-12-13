import 'dart:async';

import 'package:our_money/domain/money/market_prices_repository.dart';
import 'package:our_money/domain/money/market_snapshot.dart';

/// [MarketPricesRepository] in memory, for tests and the contract tests:
/// the snapshot is whatever [publish] last set, and a new listener gets it
/// first (as the device cache does).
final class MemoryMarketPricesRepository implements MarketPricesRepository {
  /// Creates the repository holding [initial], or no price yet.
  new([MarketSnapshot initial = const MarketSnapshot()]) : _current = initial;

  MarketSnapshot _current;
  final StreamController<MarketSnapshot> _changes =
      StreamController<MarketSnapshot>.broadcast(sync: true);

  /// How many listeners are open now.
  int get listenerCount => _listeners;
  int _listeners = 0;

  /// Sets the snapshot, as the server writing `market_prices/latest` would.
  void publish(MarketSnapshot snapshot) {
    _current = snapshot;
    _changes.add(snapshot);
  }

  @override
  Stream<MarketSnapshot> watch() {
    late final StreamController<MarketSnapshot> controller;
    StreamSubscription<MarketSnapshot>? subscription;
    controller = StreamController<MarketSnapshot>(
      onListen: () {
        _listeners += 1;
        controller.add(_current);
        subscription = _changes.stream.listen(controller.add);
      },
      onCancel: () {
        _listeners -= 1;
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }
}
