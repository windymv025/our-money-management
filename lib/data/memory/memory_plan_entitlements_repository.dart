import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';

/// [PlanEntitlementsRepository] in memory: the default of the app until
/// `bootstrap` overrides it, and the fake of tests. It has no entitlements
/// unless [set]; [apply] records the call and answers [applyResult].
class MemoryPlanEntitlementsRepository implements PlanEntitlementsRepository {
  /// Creates the repository with [initial] entitlements.
  new([List<PlanEntitlement> initial = const []]) : _current = List.of(initial);

  List<PlanEntitlement> _current;
  final StreamController<List<PlanEntitlement>> _changes =
      StreamController.broadcast();

  /// What [apply] answers.
  Result<void, Failure> applyResult = const Ok(null);

  /// How long [apply] waits before it answers.
  Duration applyDelay = Duration.zero;

  /// The calls of [apply], as `(entitlementId, householdId)`.
  final List<(String, String)> applied = [];

  /// What [redeemCode] answers.
  Result<RedeemOutcome, RedeemFailure> redeemResult = const Err(
    RedeemFailure.invalid,
  );

  /// How long [redeemCode] waits before it answers.
  Duration redeemDelay = Duration.zero;

  /// The calls of [redeemCode], as `(code, deviceId, householdId)`.
  final List<(String, String, String?)> redeemed = [];

  /// Replaces the entitlements and tells every watcher.
  void set(List<PlanEntitlement> entitlements) {
    _current = List.of(entitlements);
    _changes.add(List.of(_current));
  }

  @override
  Stream<List<PlanEntitlement>> watchOwn(String uid) async* {
    yield List.of(_current);
    yield* _changes.stream;
  }

  @override
  Future<Result<void, Failure>> apply({
    required String entitlementId,
    required String householdId,
  }) async {
    applied.add((entitlementId, householdId));
    if (applyDelay > Duration.zero) await Future<void>.delayed(applyDelay);
    return applyResult;
  }

  @override
  Future<Result<RedeemOutcome, RedeemFailure>> redeemCode({
    required String code,
    required String deviceId,
    String? householdId,
  }) async {
    redeemed.add((code, deviceId, householdId));
    if (redeemDelay > Duration.zero) await Future<void>.delayed(redeemDelay);
    return redeemResult;
  }
}
