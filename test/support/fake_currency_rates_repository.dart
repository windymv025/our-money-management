import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_rates.dart';

/// A [CurrencyRatesRepository] in memory: [watchRates] gives the rates now
/// and after every save; every [saveRates] call is recorded. Market rates
/// and the auto-apply switch (Story 16.4) are kept too.
class FakeCurrencyRatesRepository implements CurrencyRatesRepository {
  /// Creates the repository with [rates] already saved (as manual rates
  /// changed at [changedAt]) and auto-apply [autoApply].
  new([
    Map<String, String> rates = const {},
    this.changedAt,
    this.autoApply = false,
  ]) : _docs = {
         for (final MapEntry(:key, :value) in rates.entries)
           key: CurrencyRateDoc(rate: value, changedAt: changedAt),
       };

  /// The change time given to every rate saved or applied here.
  DateTime? changedAt;

  /// The clock that stamps the change time of a save or an apply.
  DateTime Function() now = DateTime.now;

  /// Whether auto-apply is on now.
  bool autoApply;

  final Map<String, CurrencyRateDoc> _docs;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Every [saveRates] call, in order.
  final List<Map<String, String>> saves = [];

  /// Every [applyMarketRates] call, in order.
  final List<Map<String, AppliedRate>> applies = [];

  /// The answer of every [saveRates] call; the rates only change on [Ok].
  Result<void, Failure> result = const Ok(null);

  /// The rates saved now.
  Map<String, String> get rates => {
    for (final MapEntry(:key, :value) in _docs.entries) key: value.rate,
  };

  /// The documents saved now.
  Map<String, CurrencyRateDoc> get docs => Map.unmodifiable(_docs);

  @override
  Stream<Map<String, String>> watchRates(String householdId) async* {
    yield rates;
    await for (final _ in _changes.stream) {
      yield rates;
    }
  }

  @override
  Stream<Map<String, CurrencyRateDoc>> watchRateDocs(
    String householdId,
  ) async* {
    yield docs;
    await for (final _ in _changes.stream) {
      yield docs;
    }
  }

  @override
  Stream<bool> watchAutoApply(String householdId) async* {
    yield autoApply;
    await for (final _ in _changes.stream) {
      yield autoApply;
    }
  }

  @override
  Future<Result<void, Failure>> setAutoApply(
    String householdId,
    bool value,
  ) async {
    if (result is Ok) {
      autoApply = value;
      _changes.add(null);
    }
    return result;
  }

  @override
  Future<Result<void, Failure>> applyMarketRates(
    String householdId,
    Map<String, AppliedRate> rates,
  ) async {
    applies.add(Map.of(rates));
    if (result is Ok) {
      for (final MapEntry(:key, :value) in rates.entries) {
        _docs[key] = CurrencyRateDoc(
          rate: value.rate,
          fromMarket: true,
          rateSourceAt: value.at,
          changedAt: now().toUtc(),
        );
      }
      _changes.add(null);
    }
    return result;
  }

  @override
  Future<Result<void, Failure>> saveRates(
    String householdId,
    Map<String, String> rates,
  ) async {
    saves.add(Map.of(rates));
    if (result is Ok) {
      for (final MapEntry(:key, :value) in rates.entries) {
        _docs[key] = CurrencyRateDoc(rate: value, changedAt: now().toUtc());
      }
      _changes.add(null);
    }
    return result;
  }
}
