import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_stats.dart';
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
}
