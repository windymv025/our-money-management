import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_fraud.dart';
import 'package:our_money/domain/admin/admin_promo.dart';
import 'package:our_money/domain/admin/admin_stats.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/admin_api.dart';

/// One call to a user action of [FakeAdminApi]: its [name] (`grantPlan`,
/// `revokeEntitlement`, `setUserDisabled`, `setRedeemBlocked`) and its
/// arguments.
class AdminActionCall {
  /// Creates the record.
  const new(this.name, this.args);

  /// The method called.
  final String name;

  /// The named arguments of the call.
  final Map<String, Object?> args;
}

/// An [AdminApi] for tests: the claim is [admin], `getSession` answers the
/// first of [sessionAnswers] each call (the last one repeats), `getStats`
/// answers [stats], `searchUsers` [searchResult], `getUser` [userResult], each
/// user action the first of [actionAnswers] (the last one repeats), and the
/// calls are recorded.
class FakeAdminApi implements AdminApi {
  /// Creates the fake.
  new({
    this.admin = true,
    List<Result<AdminSession, AdminFailure>>? sessionAnswers,
    this.stats = const Ok(AdminStats([])),
    this.searchResult = const Ok([]),
    this.userResult = const Err(AdminFailure.notFound),
    List<Result<void, AdminFailure>>? actionAnswers,
    this.createBatchResult = const Ok(
      AdminCreatedBatch(batchId: '', codes: []),
    ),
    this.promoList = const Ok(AdminPromoList()),
    this.fraudFlags = const Ok([]),
  }) : sessionAnswers = sessionAnswers ?? [const Ok(AdminSession(admin: true))],
       actionAnswers = actionAnswers ?? [const Ok(null)];

  /// Whether the ID token has the claim.
  bool admin;

  /// The answers of `getSession`, in order; the last one repeats.
  final List<Result<AdminSession, AdminFailure>> sessionAnswers;

  /// What `getStats` answers; may be changed between calls.
  Result<AdminStats, AdminFailure> stats;

  /// What `searchUsers` answers; may be changed between calls.
  Result<List<AdminUserHit>, AdminFailure> searchResult;

  /// What `getUser` answers; may be changed between calls.
  Result<AdminUserDetail, AdminFailure> userResult;

  /// The answers of the user actions, in order; the last one repeats.
  final List<Result<void, AdminFailure>> actionAnswers;

  /// What `createPromoBatch` answers when its action answer is `Ok`.
  Result<AdminCreatedBatch, AdminFailure> createBatchResult;

  /// What `listPromoBatches` answers.
  Result<AdminPromoList, AdminFailure> promoList;

  /// What `listFraudFlags` answers; may be changed between calls.
  Result<List<AdminFraudFlag>, AdminFailure> fraudFlags;

  /// Number of `listFraudFlags` calls.
  int fraudListCalls = 0;

  /// The batch input of every `createPromoBatch` call.
  final List<AdminPromoBatchInput> createdBatches = [];

  /// The `batchId` of every `listPromoBatches` call.
  final List<String?> promoListCalls = [];

  /// The `(from, to)` of every `getStats` call.
  final List<(String, String)> statsCalls = [];

  /// The query of every `searchUsers` call.
  final List<String> searchCalls = [];

  /// The uid of every `getUser` call.
  final List<String> userCalls = [];

  /// Every user action called, in order.
  final List<AdminActionCall> actionCalls = [];

  /// Number of `getSession` calls.
  int sessionCalls = 0;

  /// The `refresh` argument of every `hasAdminClaim` call.
  final List<bool> claimRefreshes = [];

  @override
  Future<bool> hasAdminClaim({bool refresh = false}) async {
    claimRefreshes.add(refresh);
    return admin;
  }

  @override
  Future<Result<AdminSession, AdminFailure>> getSession() async {
    final index = sessionCalls < sessionAnswers.length
        ? sessionCalls
        : sessionAnswers.length - 1;
    sessionCalls++;
    return sessionAnswers[index];
  }

  @override
  Future<Result<AdminStats, AdminFailure>> getStats({
    required String from,
    required String to,
  }) async {
    statsCalls.add((from, to));
    return stats;
  }

  @override
  Future<Result<List<AdminUserHit>, AdminFailure>> searchUsers({
    required String query,
  }) async {
    searchCalls.add(query);
    return searchResult;
  }

  @override
  Future<Result<AdminUserDetail, AdminFailure>> getUser({
    required String uid,
  }) async {
    userCalls.add(uid);
    return userResult;
  }

  Result<void, AdminFailure> _action(String name, Map<String, Object?> args) {
    final index = actionCalls.length < actionAnswers.length
        ? actionCalls.length
        : actionAnswers.length - 1;
    actionCalls.add(AdminActionCall(name, args));
    return actionAnswers[index];
  }

  @override
  Future<Result<void, AdminFailure>> grantPlan({
    required String uid,
    required AdminGrantDuration duration,
    required String reason,
  }) async => _action('grantPlan', {
    'uid': uid,
    'duration': duration,
    'reason': reason,
  });

  @override
  Future<Result<void, AdminFailure>> revokeEntitlement({
    required String entitlementId,
    required String reason,
  }) async => _action('revokeEntitlement', {
    'entitlementId': entitlementId,
    'reason': reason,
  });

  @override
  Future<Result<void, AdminFailure>> setUserDisabled({
    required String uid,
    required bool disabled,
    required String reason,
  }) async => _action('setUserDisabled', {
    'uid': uid,
    'disabled': disabled,
    'reason': reason,
  });

  @override
  Future<Result<void, AdminFailure>> setRedeemBlocked({
    required String uid,
    required bool blocked,
    required String reason,
  }) async => _action('setRedeemBlocked', {
    'uid': uid,
    'blocked': blocked,
    'reason': reason,
  });

  @override
  Future<Result<AdminCreatedBatch, AdminFailure>> createPromoBatch({
    required AdminPromoBatchInput input,
    required String reason,
  }) async {
    createdBatches.add(input);
    return switch (_action('createPromoBatch', {'reason': reason})) {
      Err(:final error) => Err(error),
      Ok() => createBatchResult,
    };
  }

  @override
  Future<Result<AdminPromoList, AdminFailure>> listPromoBatches({
    String? batchId,
  }) async {
    promoListCalls.add(batchId);
    return promoList;
  }

  @override
  Future<Result<void, AdminFailure>> setPromoDisabled({
    required String reason,
    String? batchId,
    String? code,
  }) async => _action('setPromoDisabled', {
    'batchId': batchId,
    'code': code,
    'reason': reason,
  });

  @override
  Future<Result<List<AdminFraudFlag>, AdminFailure>> listFraudFlags() async {
    fraudListCalls++;
    return fraudFlags;
  }

  @override
  Future<Result<void, AdminFailure>> resolveFraudFlag({
    required String id,
    required AdminFlagResolution status,
    required String note,
  }) async =>
      _action('resolveFraudFlag', {'id': id, 'status': status, 'note': note});
}
