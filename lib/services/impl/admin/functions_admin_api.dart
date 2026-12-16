import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_stats.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/admin_api.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;

/// The name of the first admin Command.
const String adminGetSessionCommand = 'adminGetSession';

/// The name of the Command that returns the daily stats.
const String adminGetStatsCommand = 'adminGetStats';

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
  if (isCommandNetworkErrorCode(error.code)) {
    return AdminFailure.networkRequired;
  }
  return AdminFailure.unknown;
}
