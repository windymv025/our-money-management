import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart'
    show currenciesCollection;
import 'package:our_money/data/firestore/firestore_household_repository.dart'
    show householdsCollection;
import 'package:our_money/data/firestore/ledger_writer/gold_type_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart'
    show ledgerZonePath;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/gold_type_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Fixed `reason` of every refused gold type write report.
const String saveGoldTypeFailedReason = 'save gold type failed';

/// Reported to the `ErrorReporter` when the server refuses a gold type
/// write. Holds only the error [code], never a label or a price (AD-15).
final class SaveGoldTypeFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or `unexpected`.
  final String code;

  @override
  String toString() => 'SaveGoldTypeFailedError($code)';
}

/// [GoldTypeRepository] on `households/{hid}/currencies/{code}` (Household
/// gold types) and `households/{hid}/private/{membershipId}/currencies/
/// {code}` (the private ones, read only here).
///
/// A write is queued by the Firestore SDK and shows in the cache at once, so
/// it works offline; it does not wait for the server. Documents that are not
/// gold types (the ISO rates of Story 7.8) are ignored.
class FirestoreGoldTypeRepository implements GoldTypeRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [SaveGoldTypeFailedError] for every refused write.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _householdTypes(
    String householdId,
  ) => _firestore
      .collection(householdsCollection)
      .doc(householdId)
      .collection(currenciesCollection);

  CollectionReference<Map<String, dynamic>> _privateTypes(
    String householdId,
    String membershipId,
  ) => _firestore.collection(
    '${ledgerZonePath(householdId, membershipId)}/$currenciesCollection',
  );

  @override
  Stream<List<GoldType>> watchHouseholdTypes(String householdId) =>
      _householdTypes(householdId).snapshots().map(
        (snapshot) =>
            _typesOf(snapshot.docs, const GoldTypeVisibility.shared()),
      );

  @override
  Stream<List<GoldType>> watchPrivateTypes(
    String householdId,
    String membershipId,
  ) => _privateTypes(householdId, membershipId).snapshots().map(
    (snapshot) =>
        _typesOf(snapshot.docs, GoldTypeVisibility.private(membershipId)),
  );

  static List<GoldType> _typesOf(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    GoldTypeVisibility visibility,
  ) {
    final types = <GoldType>[];
    for (final doc in docs) {
      if (!isGoldCode(doc.id)) continue;
      final map = <String, Object?>{
        for (final entry in doc.data().entries)
          entry.key: switch (entry.value) {
            final Timestamp timestamp => timestamp.toDate().toUtc(),
            final Object? other => other,
          },
      };
      if (goldTypeFromMap(doc.id, map, visibility) case Ok(:final value)) {
        types.add(value);
      }
    }
    types.sort((a, b) => a.code.compareTo(b.code));
    return types;
  }

  @override
  Future<Result<void, Failure>> createHouseholdType(
    String householdId,
    GoldType type,
  ) async {
    if (!_valid(type)) return const Err(InvalidDataFailure());
    return _write(
      () => _householdTypes(householdId)
          .doc(type.code)
          .set(
            _toFirestore(
              goldTypeCreateMap(
                type,
                serverUpdatedAt: FieldValue.serverTimestamp(),
              ),
            ),
          ),
    );
  }

  @override
  Future<Result<void, Failure>> updateHouseholdType(
    String householdId,
    GoldType type,
  ) async {
    if (!_valid(type)) return const Err(InvalidDataFailure());
    return _write(
      () => _householdTypes(householdId)
          .doc(type.code)
          .update(
            _toFirestore(
              goldTypeUpdateMap(
                type,
                serverUpdatedAt: FieldValue.serverTimestamp(),
              ),
            ),
          ),
    );
  }

  @override
  Future<Result<void, Failure>> applyMarketPrices(
    String householdId,
    Map<String, AppliedRate> prices,
  ) async {
    if (prices.isEmpty) return const Ok(null);
    for (final MapEntry(:key, :value) in prices.entries) {
      if (!isGoldCode(key) || normalizeRateInput(value.rate) != value.rate) {
        return const Err(InvalidDataFailure());
      }
    }
    return _write(() {
      final batch = _firestore.batch();
      final collection = _householdTypes(householdId);
      for (final MapEntry(:key, :value) in prices.entries) {
        batch.update(collection.doc(key), {
          GoldTypeFields.fxToMain: value.rate,
          GoldTypeFields.rateSource: RateSource.market.wireName,
          GoldTypeFields.rateSourceAt: Timestamp.fromDate(value.at.toUtc()),
          GoldTypeFields.serverUpdatedAt: FieldValue.serverTimestamp(),
        });
      }
      return batch.commit();
    });
  }

  bool _valid(GoldType type) => isWellFormedGoldType(type);

  static Map<String, Object?> _toFirestore(Map<String, Object?> map) => {
    for (final entry in map.entries)
      entry.key: switch (entry.value) {
        final DateTime moment => Timestamp.fromDate(moment),
        final Object? other => other,
      },
  };

  /// Starts [write] and answers at once: Firestore applies it to the cache
  /// and sends it when it can. A write the server refuses is reported later.
  Result<void, Failure> _write(Future<void> Function() write) {
    try {
      unawaited(
        write().catchError((Object error) {
          _report(error is FirebaseException ? error.code : 'unexpected');
        }),
      );
      return const Ok(null);
    } on Object {
      _report('unexpected');
      return const Err(SyncRejectedFailure());
    }
  }

  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              SaveGoldTypeFailedError(code),
              StackTrace.current,
              reason: saveGoldTypeFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the screen.
    }
  }
}
