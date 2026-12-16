import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_fraud.dart';
import 'package:our_money/domain/admin/admin_promo.dart';
import 'package:our_money/domain/admin/admin_stats.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/admin_api.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// The name of the first admin Command.
const String adminGetSessionCommand = 'adminGetSession';

/// The name of the Command that returns the daily stats.
const String adminGetStatsCommand = 'adminGetStats';

/// The name of the Command that searches users by email.
const String adminSearchUsersCommand = 'adminSearchUsers';

/// The name of the Command that returns one user's details.
const String adminGetUserCommand = 'adminGetUser';

/// The name of the Command that gives Premium.
const String adminGrantPlanCommand = 'adminGrantPlan';

/// The name of the Command that revokes a gift or promo source.
const String adminRevokeEntitlementCommand = 'adminRevokeEntitlement';

/// The name of the Command that locks or unlocks an account.
const String adminSetUserDisabledCommand = 'adminSetUserDisabled';

/// The name of the Command that blocks or allows code redemption.
const String adminSetRedeemBlockedCommand = 'adminSetRedeemBlocked';

/// The name of the Command that makes a batch of promo codes.
const String adminCreatePromoBatchCommand = 'adminCreatePromoBatch';

/// The name of the Command that lists promo batches.
const String adminListPromoBatchesCommand = 'adminListPromoBatches';

/// The name of the Command that disables a promo batch or code.
const String adminSetPromoDisabledCommand = 'adminSetPromoDisabled';

/// The name of the Command that lists the open fraud flags.
const String adminListFraudFlagsCommand = 'adminListFraudFlags';

/// The name of the Command that dismisses or resolves a fraud flag.
const String adminResolveFraudFlagCommand = 'adminResolveFraudFlag';

/// The [AdminApi] over the callable admin Commands and the ID token of
/// Firebase Auth.
class FunctionsAdminApi implements AdminApi {
  /// Creates the API. [functions] and [auth] default to the instances of the
  /// default Firebase app, read only when needed.
  new({FirebaseFunctions? functions, FirebaseAuth? auth})
    : _functionsOverride = functions,
      _authOverride = auth;

  final FirebaseFunctions? _functionsOverride;
  final FirebaseAuth? _authOverride;

  @override
  Future<bool> hasAdminClaim({bool refresh = false}) async {
    final user = (_authOverride ?? FirebaseAuth.instance).currentUser;
    if (user == null) return false;
    try {
      return _isAdmin(await user.getIdTokenResult(refresh));
    } on Object {
      // Offline: the cached token answers.
      try {
        return _isAdmin(await user.getIdTokenResult());
      } on Object {
        return false;
      }
    }
  }

  bool _isAdmin(IdTokenResult token) => token.claims?['admin'] == true;

  @override
  Future<Result<AdminSession, AdminFailure>> getSession() async {
    try {
      final functions =
          _functionsOverride ??
          FirebaseFunctions.instanceFor(region: functionsRegion);
      final result = await functions
          .httpsCallable(adminGetSessionCommand)
          .call<Object?>();
      final data = result.data;
      final admin = data is Map && data['admin'] == true;
      return admin
          ? const Ok(AdminSession(admin: true))
          : const Err(AdminFailure.permissionDenied);
    } on FirebaseFunctionsException catch (error) {
      return Err(adminFailureOf(error));
    } on Object {
      return const Err(AdminFailure.unknown);
    }
  }

  @override
  Future<Result<AdminStats, AdminFailure>> getStats({
    required String from,
    required String to,
  }) async {
    try {
      final functions =
          _functionsOverride ??
          FirebaseFunctions.instanceFor(region: functionsRegion);
      final result = await functions
          .httpsCallable(adminGetStatsCommand)
          .call<Object?>({'from': from, 'to': to});
      return Ok(AdminStats.fromMap(result.data));
    } on FirebaseFunctionsException catch (error) {
      return Err(adminFailureOf(error));
    } on Object {
      return const Err(AdminFailure.unknown);
    }
  }

  /// Calls the Command [name] with [data]; `Ok` holds the answer's data.
  Future<Result<Object?, AdminFailure>> _call(
    String name,
    Map<String, Object?> data,
  ) async {
    try {
      final functions =
          _functionsOverride ??
          FirebaseFunctions.instanceFor(region: functionsRegion);
      final result = await functions.httpsCallable(name).call<Object?>(data);
      return Ok(result.data);
    } on FirebaseFunctionsException catch (error) {
      return Err(adminFailureOf(error));
    } on Object {
      return const Err(AdminFailure.unknown);
    }
  }

  Future<Result<void, AdminFailure>> _callVoid(
    String name,
    Map<String, Object?> data,
  ) async => switch (await _call(name, data)) {
    Ok() => const Ok(null),
    Err(:final error) => Err(error),
  };

  @override
  Future<Result<List<AdminUserHit>, AdminFailure>> searchUsers({
    required String query,
  }) async => switch (await _call(adminSearchUsersCommand, {'query': query})) {
    Ok(:final value) => Ok([
      if (value is Map && value['users'] is List)
        for (final entry in value['users'] as List) AdminUserHit.fromMap(entry),
    ]),
    Err(:final error) => Err(error),
  };

  @override
  Future<Result<AdminUserDetail, AdminFailure>> getUser({
    required String uid,
  }) async => switch (await _call(adminGetUserCommand, {'uid': uid})) {
    Ok(:final value) => Ok(AdminUserDetail.fromMap(value)),
    Err(:final error) => Err(error),
  };

  @override
  Future<Result<void, AdminFailure>> grantPlan({
    required String uid,
    required AdminGrantDuration duration,
    required String reason,
  }) => _callVoid(adminGrantPlanCommand, {
    'uid': uid,
    'tier': 'premium',
    'duration': duration.wire,
    'reason': reason,
  });

  @override
  Future<Result<void, AdminFailure>> revokeEntitlement({
    required String entitlementId,
    required String reason,
  }) => _callVoid(adminRevokeEntitlementCommand, {
    'entitlement_id': entitlementId,
    'reason': reason,
  });

  @override
  Future<Result<void, AdminFailure>> setUserDisabled({
    required String uid,
    required bool disabled,
    required String reason,
  }) => _callVoid(adminSetUserDisabledCommand, {
    'uid': uid,
    'disabled': disabled,
    'reason': reason,
  });

  @override
  Future<Result<void, AdminFailure>> setRedeemBlocked({
    required String uid,
    required bool blocked,
    required String reason,
  }) => _callVoid(adminSetRedeemBlockedCommand, {
    'uid': uid,
    'blocked': blocked,
    'reason': reason,
  });

  @override
  Future<Result<AdminCreatedBatch, AdminFailure>> createPromoBatch({
    required AdminPromoBatchInput input,
    required String reason,
  }) async => switch (await _call(adminCreatePromoBatchCommand, {
    'prefix': input.prefix,
    'count': input.count,
    'duration': input.duration.wire,
    'redeem_by': input.redeemBy,
    'max_uses': input.maxUses,
    'reason': reason,
  })) {
    Ok(:final value) => Ok(AdminCreatedBatch.fromMap(value)),
    Err(:final error) => Err(error),
  };

  @override
  Future<Result<AdminPromoList, AdminFailure>> listPromoBatches({
    String? batchId,
  }) async => switch (await _call(adminListPromoBatchesCommand, {
    'batch_id': batchId,
  })) {
    Ok(:final value) => Ok(AdminPromoList.fromMap(value)),
    Err(:final error) => Err(error),
  };

  @override
  Future<Result<void, AdminFailure>> setPromoDisabled({
    required String reason,
    String? batchId,
    String? code,
  }) => _callVoid(adminSetPromoDisabledCommand, {
    'batch_id': batchId,
    'code': code,
    'reason': reason,
  });

  @override
  Future<Result<List<AdminFraudFlag>, AdminFailure>> listFraudFlags() async =>
      switch (await _call(
        adminListFraudFlagsCommand,
        const <String, Object?>{},
      )) {
        Ok(:final value) => Ok(adminFraudFlagsFromMap(value)),
        Err(:final error) => Err(error),
      };

  @override
  Future<Result<void, AdminFailure>> resolveFraudFlag({
    required String id,
    required AdminFlagResolution status,
    required String note,
  }) => _callVoid(adminResolveFraudFlagCommand, {
    'id': id,
    'status': status.wire,
    'note': note,
  });
}

/// The [AdminFailure] of a failed admin Command: `unauthenticated` with the
/// reason `reauth` asks to sign in again.
AdminFailure adminFailureOf(FirebaseFunctionsException error) {
  if (error.code == 'unauthenticated' &&
      error.details is Map &&
      (error.details as Map)['reason'] == 'reauth') {
    return AdminFailure.reauth;
  }
  if (error.code == 'permission-denied') return AdminFailure.permissionDenied;
  if (error.code == 'not-found') return AdminFailure.notFound;
  if (error.code == 'failed-precondition') {
    return AdminFailure.failedPrecondition;
  }
  if (error.code == 'invalid-argument') return AdminFailure.invalid;
  if (isCommandNetworkErrorCode(error.code)) {
    return AdminFailure.networkRequired;
  }
  return AdminFailure.unknown;
}
