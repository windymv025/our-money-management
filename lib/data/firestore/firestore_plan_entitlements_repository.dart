import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart'
    show FirebaseFunctions, FirebaseFunctionsException;
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// The root collection of the plan sources (AD-33).
const String entitlementsCollection = 'entitlements';

/// Name of the Command that applies a source to a household.
const String applyEntitlementCommand = 'applyEntitlement';

/// Name of the Command that redeems a promo code (Story 18.6).
const String redeemCodeCommand = 'redeemCode';

/// The request data of `redeemCode`.
Map<String, Object?> redeemCodePayload({
  required String code,
  required String deviceId,
  String? householdId,
}) => {'code': code, 'device_id': deviceId, 'household_id': householdId};

/// Fixed `reason` of every [PlanCommandFailedError] report.
const String planCommandFailedReason = 'plan command failed';

/// Reported when `applyEntitlement` fails for an unexpected reason or the
/// entitlements cannot be read. Holds the error code only (AD-15).
@immutable
final class PlanCommandFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The error code, or `unexpected`.
  final String code;

  @override
  String toString() => 'PlanCommandFailedError($code)';
}

/// The request data of `applyEntitlement`.
Map<String, Object> applyEntitlementPayload({
  required String entitlementId,
  required String householdId,
}) => {'entitlement_id': entitlementId, 'household_id': householdId};

/// The [Failure] for an `applyEntitlement` error [code]: no connection; the
/// user may not apply it there (`permission-denied`); the source was revoked
/// or expired (`failed-precondition`); anything else is rejected.
Failure applyEntitlementFailureFromCode(String code) {
  if (isCommandNetworkErrorCode(code)) return const NetworkRequiredFailure();
  return switch (code) {
    'permission-denied' => const PermissionDeniedFailure(),
    'failed-precondition' => const ConflictFailure(),
    _ => const SyncRejectedFailure(),
  };
}

DateTime? _timeOf(Object? value) =>
    value is Timestamp ? value.toDate().toUtc() : null;

/// The entitlement in the data of `entitlements/{id}`, or `null` when it is
/// not well formed (no valid source or tier).
PlanEntitlement? entitlementFromData(String id, Map<String, dynamic> data) {
  final kind = PlanSourceKind.fromKey(data['source']);
  final tier = PlanTier.fromKey(data['tier']);
  if (kind == null || tier == null || tier == PlanTier.free) return null;
  final applied = data['applied_hid'];
  return PlanEntitlement(
    id: id,
    kind: kind,
    tier: tier,
    appliedHouseholdId: applied is String && applied.isNotEmpty
        ? applied
        : null,
    startsAt: _timeOf(data['starts_at']),
    expiresAt: _timeOf(data['expires_at']),
    revokedAt: _timeOf(data['revoked_at']),
  );
}

/// [PlanEntitlementsRepository] on `entitlements` (read, filtered on
/// `owner_uid`) and the `applyEntitlement` Command. Offline, [apply] fails at
/// once with [NetworkRequiredFailure]. Never throws.
class FirestorePlanEntitlementsRepository
    implements PlanEntitlementsRepository {
  /// Creates the repository. [firestore] and [functions] default to the
  /// instances of the default Firebase app, read only when needed.
  new({
    this.reporter,
    this.connectivity,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    this.isWeb = kIsWeb,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions;

  /// Receives failures, with their error code only.
  final ErrorReporter? reporter;

  /// Checked before the Command ([mayReachCommands]).
  final ConnectivityService? connectivity;

  /// Whether the app runs on web ([isWebOfflineError]).
  final bool isWeb;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: functionsRegion);

  @override
  Stream<List<PlanEntitlement>> watchOwn(String uid) => _firestore
      .collection(entitlementsCollection)
      .where('owner_uid', isEqualTo: uid)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ?entitlementFromData(doc.id, doc.data()),
        ],
      )
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stack, sink) {
            if (!(error is FirebaseException &&
                error.code == 'permission-denied')) {
              _report(error is FirebaseException ? error.code : 'unexpected');
            }
            sink.add(const []);
          },
        ),
      );

  @override
  Future<Result<void, Failure>> apply({
    required String entitlementId,
    required String householdId,
  }) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      await _functions
          .httpsCallable(applyEntitlementCommand)
          .call<Object?>(
            applyEntitlementPayload(
              entitlementId: entitlementId,
              householdId: householdId,
            ),
          );
      return const Ok(null);
    } on FirebaseException catch (error) {
      if (isWebOfflineError(
        isWeb: isWeb,
        code: error.code,
        message: error.message,
      )) {
        return const Err(NetworkRequiredFailure());
      }
      final failure = applyEntitlementFailureFromCode(error.code);
      if (failure is SyncRejectedFailure) _report(error.code);
      return Err(failure);
    } on Object {
      _report('unexpected');
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Future<Result<RedeemOutcome, RedeemFailure>> redeemCode({
    required String code,
    required String deviceId,
    String? householdId,
  }) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(RedeemFailure.networkRequired);
    }
    try {
      final result = await _functions
          .httpsCallable(redeemCodeCommand)
          .call<Object?>(
            redeemCodePayload(
              code: code,
              deviceId: deviceId,
              householdId: householdId,
            ),
          );
      return Ok(RedeemOutcome.fromMap(result.data));
    } on FirebaseFunctionsException catch (error) {
      if (isWebOfflineError(
            isWeb: isWeb,
            code: error.code,
            message: error.message,
          ) ||
          isCommandNetworkErrorCode(error.code)) {
        return const Err(RedeemFailure.networkRequired);
      }
      final details = error.details;
      if (error.code == 'failed-precondition' && details is Map) {
        return Err(RedeemFailure.fromKind(details['kind']));
      }
      _report(error.code);
      return const Err(RedeemFailure.unknown);
    } on Object {
      _report('unexpected');
      return const Err(RedeemFailure.unknown);
    }
  }

  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              PlanCommandFailedError(code),
              StackTrace.current,
              reason: planCommandFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the plan screen.
    }
  }
}
