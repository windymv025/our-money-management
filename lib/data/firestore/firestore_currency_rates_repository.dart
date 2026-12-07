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
/// [saveRates] writes every rate in one batch, so all or none arrive.
/// Offline, the batch waits in the Firestore queue and [watchRates] shows
/// the new rates from the cache at once. A rate that is not in canonical
/// form ([normalizeRateInput]) or an unknown code gives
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
    try {
      final batch = _firestore.batch();
      final collection = _collection(householdId);
      for (final MapEntry(:key, :value) in rates.entries) {
        batch.set(collection.doc(key), {
          currencyRateField: value,
          'server_updated_at': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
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
