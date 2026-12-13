import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:our_money/data/firestore/firestore_household_repository.dart'
    show householdsCollection;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/services/error_reporter.dart';

/// Name of the sub-collection of secondary currencies.
const String currenciesCollection = 'currencies';

/// Field of `currencies/{code}`: the current rate, a decimal string.
const String currencyRateField = 'fx_to_main';

/// Field of `settings/currency`: the owner's switch for auto-applying market
/// prices (Story 16.4).
const String autoApplyField = 'auto_apply_market_prices';

/// Fixed `reason` of every [SaveCurrencyRatesFailedError] report.
const String saveCurrencyRatesFailedReason = 'save currency rates failed';

/// Reported to the `ErrorReporter` when the server refuses a rate change.
/// Holds only the error [code], never a rate or the household (AD-15).
@immutable
final class SaveCurrencyRatesFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'SaveCurrencyRatesFailedError($code)';
}

/// [CurrencyRatesRepository] on `households/{hid}/currencies/{code}`.
///
/// [saveRates] and [applyMarketRates] write every rate in one batch, so all
/// or none arrive. Offline, the batch waits in the Firestore queue and
/// [watchRates] shows the new rates from the cache at once. A rate that is
/// not in canonical form ([normalizeRateInput]) or an unknown code gives
/// [InvalidDataFailure] and writes nothing; a refused write gives
/// [SyncRejectedFailure] and goes to [reporter] with the error code only.
/// Never throws.
class FirestoreCurrencyRatesRepository implements CurrencyRatesRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [SaveCurrencyRatesFailedError] for every refused save.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collection(String householdId) =>
      _firestore
          .collection(householdsCollection)
          .doc(householdId)
          .collection(currenciesCollection);

  DocumentReference<Map<String, dynamic>> _currencySettings(
    String householdId,
  ) => _firestore
      .collection(householdsCollection)
      .doc(householdId)
      .collection('settings')
      .doc('currency');

  @override
  Stream<Map<String, String>> watchRates(String householdId) =>
      _collection(householdId).snapshots().map((snapshot) {
        final rates = <String, String>{};
        for (final doc in snapshot.docs) {
          final rate = doc.data()[currencyRateField];
          if (secondaryCurrencyChoices.contains(doc.id) && rate is String) {
            rates[doc.id] = rate;
          }
        }
        return rates;
      });

  @override
  Stream<Map<String, CurrencyRateDoc>> watchRateDocs(String householdId) =>
      _collection(householdId).snapshots().map((snapshot) {
        final docs = <String, CurrencyRateDoc>{};
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final rate = data[currencyRateField];
          if (!secondaryCurrencyChoices.contains(doc.id) || rate is! String) {
            continue;
          }
          final at = data['rate_source_at'];
          final changed = data['server_updated_at'];
          docs[doc.id] = CurrencyRateDoc(
            rate: rate,
            fromMarket: data['rate_source'] == 'market',
            rateSourceAt: at is Timestamp ? at.toDate().toUtc() : null,
            changedAt: changed is Timestamp ? changed.toDate().toUtc() : null,
          );
        }
        return docs;
      });

  @override
  Stream<bool> watchAutoApply(String householdId) =>
      _currencySettings(householdId)
          .snapshots()
          .map((snapshot) => snapshot.data()?[autoApplyField] == true);

  @override
  Future<Result<void, Failure>> setAutoApply(
    String householdId,
    bool value,
  ) async => _queue(
    () => _currencySettings(householdId).update({
      autoApplyField: value,
      'server_updated_at': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<Result<void, Failure>> applyMarketRates(
    String householdId,
    Map<String, AppliedRate> rates,
  ) async {
    if (rates.isEmpty) return const Ok(null);
    for (final MapEntry(:key, :value) in rates.entries) {
      if (!secondaryCurrencyChoices.contains(key) ||
          normalizeRateInput(value.rate) != value.rate) {
        return const Err(InvalidDataFailure());
      }
    }
    // Queued like a gold type write: it shows in the cache at once and does
    // not wait for the server, so Apply works offline.
    return _queue(
      () => _batchOf(householdId, {
        for (final MapEntry(:key, :value) in rates.entries)
          key: {
            currencyRateField: value.rate,
            'rate_source': 'market',
            'rate_source_at': Timestamp.fromDate(value.at.toUtc()),
            'server_updated_at': FieldValue.serverTimestamp(),
          },
      }).commit(),
    );
  }

  /// Starts [write] and answers at once: Firestore applies it to the cache
  /// and sends it when it can. A write the server refuses is reported later.
  Result<void, Failure> _queue(Future<void> Function() write) {
    try {
      unawaited(
        write().catchError((Object error) {
          _report(
            error is FirebaseException
                ? error.code
                : SaveCurrencyRatesFailedError.unexpectedCode,
          );
        }),
      );
      return const Ok(null);
    } on Object {
      _report(SaveCurrencyRatesFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  WriteBatch _batchOf(
    String householdId,
    Map<String, Map<String, Object?>> documents,
  ) {
    final batch = _firestore.batch();
    final collection = _collection(householdId);
    for (final MapEntry(:key, :value) in documents.entries) {
      batch.set(collection.doc(key), value);
    }
    return batch;
  }

  @override
  Future<Result<void, Failure>> saveRates(
    String householdId,
    Map<String, String> rates,
  ) async {
    if (rates.isEmpty) return const Ok(null);
    for (final MapEntry(:key, :value) in rates.entries) {
      if (!secondaryCurrencyChoices.contains(key) ||
          normalizeRateInput(value) != value) {
        return const Err(InvalidDataFailure());
      }
    }
    return await _writeAll(householdId, {
      for (final MapEntry(:key, :value) in rates.entries)
        key: {
          currencyRateField: value,
          'rate_source': 'manual',
          'server_updated_at': FieldValue.serverTimestamp(),
        },
    });
  }

  /// Sets each of [documents] (by currency code) in one batch.
  Future<Result<void, Failure>> _writeAll(
    String householdId,
    Map<String, Map<String, Object?>> documents,
  ) => _commit(() => _batchOf(householdId, documents).commit());

  Future<Result<void, Failure>> _commit(Future<void> Function() write) async {
    try {
      await write();
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(SaveCurrencyRatesFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Reports a refused save with the error [code] only (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              SaveCurrencyRatesFailedError(code),
              StackTrace.current,
              reason: saveCurrencyRatesFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the settings screen.
    }
  }
}
