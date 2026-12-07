import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_rates.dart';

/// A [CurrencyRatesRepository] in memory: [watchRates] gives the rates now
/// and after every save; every [saveRates] call is recorded.
class FakeCurrencyRatesRepository implements CurrencyRatesRepository {
  /// Creates the repository with [rates] already saved.
  new([Map<String, String> rates = const {}]) : _rates = {...rates};

  final Map<String, String> _rates;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Every [saveRates] call, in order.
  final List<Map<String, String>> saves = [];

  /// The answer of every [saveRates] call; the rates only change on [Ok].
  Result<void, Failure> result = const Ok(null);

  /// The rates saved now.
  Map<String, String> get rates => Map.unmodifiable(_rates);

  @override
  Stream<Map<String, String>> watchRates(String householdId) async* {
    yield rates;
    await for (final _ in _changes.stream) {
      yield rates;
    }
  }

  @override
  Future<Result<void, Failure>> saveRates(
    String householdId,
    Map<String, String> rates,
  ) async {
    saves.add(Map.of(rates));
    if (result is Ok) {
      _rates.addAll(rates);
      _changes.add(null);
    }
    return result;
  }
}
