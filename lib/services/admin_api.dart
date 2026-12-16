import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_stats.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/core/result.dart';

/// The admin console's way to the server (Story 18.3, AD-34): the claim of
/// the signed-in user and the admin Commands. The console never reads
/// Firestore itself.
abstract interface class AdminApi {
  /// Whether the ID token of the signed-in user has `admin: true`. With
  /// [refresh] the token is renewed first, so a claim set after sign-in
  /// shows; offline, the cached token answers.
  Future<bool> hasAdminClaim({bool refresh = false});

  /// Calls `adminGetSession`: `Ok` when the server accepts the caller as an
  /// admin.
  Future<Result<AdminSession, AdminFailure>> getSession();

  /// Calls `adminGetStats`: the daily stats from [from] to [to] (Vietnam
  /// days, `YYYY-MM-DD`); the server returns at most the last 90 days.
  /// Reads only, so it needs no recent sign-in.
  Future<Result<AdminStats, AdminFailure>> getStats({
    required String from,
    required String to,
  });

  /// Calls `adminSearchUsers` (Story 18.5): users whose email is [query] or
  /// starts with it (3 characters at least), at most 20.
  Future<Result<List<AdminUserHit>, AdminFailure>> searchUsers({
    required String query,
  });

  /// Calls `adminGetUser`: the details of the user [uid].
  Future<Result<AdminUserDetail, AdminFailure>> getUser({required String uid});

  /// Calls `adminGrantPlan`: gives [uid] Premium for [duration]. Needs a
  /// recent sign-in ([AdminFailure.reauth] otherwise).
  Future<Result<void, AdminFailure>> grantPlan({
    required String uid,
    required AdminGrantDuration duration,
    required String reason,
  });

  /// Calls `adminRevokeEntitlement`: revokes a gift or promo source.
  Future<Result<void, AdminFailure>> revokeEntitlement({
    required String entitlementId,
    required String reason,
  });

  /// Calls `adminSetUserDisabled`: locks or unlocks the account [uid].
  Future<Result<void, AdminFailure>> setUserDisabled({
    required String uid,
    required bool disabled,
    required String reason,
  });

  /// Calls `adminSetRedeemBlocked`: blocks or allows code redemption.
  Future<Result<void, AdminFailure>> setRedeemBlocked({
    required String uid,
    required bool blocked,
    required String reason,
  });
}

/// The [AdminApi] of a build without an admin console: nobody is an admin.
class NoAdminApi implements AdminApi {
  /// Creates the API.
  const new();

  @override
  Future<bool> hasAdminClaim({bool refresh = false}) async => false;

  @override
  Future<Result<AdminSession, AdminFailure>> getSession() async =>
      const Err(AdminFailure.permissionDenied);

  @override
  Future<Result<AdminStats, AdminFailure>> getStats({
    required String from,
    required String to,
  }) async => const Err(AdminFailure.permissionDenied);

  @override
  Future<Result<List<AdminUserHit>, AdminFailure>> searchUsers({
    required String query,
  }) async => const Err(AdminFailure.permissionDenied);

  @override
  Future<Result<AdminUserDetail, AdminFailure>> getUser({
    required String uid,
  }) async => const Err(AdminFailure.permissionDenied);

  @override
  Future<Result<void, AdminFailure>> grantPlan({
    required String uid,
    required AdminGrantDuration duration,
    required String reason,
  }) async => const Err(AdminFailure.permissionDenied);

  @override
  Future<Result<void, AdminFailure>> revokeEntitlement({
    required String entitlementId,
    required String reason,
  }) async => const Err(AdminFailure.permissionDenied);

  @override
  Future<Result<void, AdminFailure>> setUserDisabled({
    required String uid,
    required bool disabled,
    required String reason,
  }) async => const Err(AdminFailure.permissionDenied);

  @override
  Future<Result<void, AdminFailure>> setRedeemBlocked({
    required String uid,
    required bool blocked,
    required String reason,
  }) async => const Err(AdminFailure.permissionDenied);
}
