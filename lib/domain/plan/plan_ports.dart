import 'dart:async';

import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/announcements/announcement_ports.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';

/// The [HouseholdPlanReader] (AD-29) that also gives the full [EffectivePlan]
/// (tier, source, expiry) for S23 and S55. The Free adapter answers Free; the
/// Firestore adapter reads `households/{hid}/server/plan` and runs
/// [effectivePlan] again on the device (Story 18.1).
abstract interface class PlanReader implements HouseholdPlanReader {
  /// The Plan of [householdId], then every change, including the moment a
  /// source expires. Never fails: an unreadable plan is Free.
  Stream<EffectivePlan> watchPlan(String householdId);
}

/// The user's own Plan sources and the Command that applies one to a
/// household (S55, FR-33, FR-34).
abstract interface class PlanEntitlementsRepository {
  /// The entitlements of [uid], then every change. Empty while the plan
  /// source switch is off.
  Stream<List<PlanEntitlement>> watchOwn(String uid);

  /// Applies the entitlement [entitlementId] to the household [householdId]
  /// (`applyEntitlement`). Online only: offline gives
  /// `NetworkRequiredFailure`. `PermissionDeniedFailure` when the user may
  /// not apply it there, `ConflictFailure` when it was revoked or expired.
  Future<Result<void, Failure>> apply({
    required String entitlementId,
    required String householdId,
  });

  /// Redeems the promo [code] (`redeemCode`, Story 18.6) from this device
  /// ([deviceId]); the Premium applies to [householdId] when it is given and
  /// the user may apply there, else to the only eligible household. Online
  /// only: offline gives [RedeemFailure.networkRequired]. Never throws.
  Future<Result<RedeemOutcome, RedeemFailure>> redeemCode({
    required String code,
    required String deviceId,
    String? householdId,
  });
}

/// The [HouseholdPlanTier] of [plan]: Free, or paid for any other tier.
HouseholdPlanTier householdPlanTierOf(EffectivePlan plan) =>
    plan.isPaid ? HouseholdPlanTier.paid : HouseholdPlanTier.free;

const Duration _maxPlanTimerWait = Duration(hours: 12);

/// [summaries] as the Plan at the moment: [effectivePlan] at [clock] for each
/// summary, again when its next source expires (so an expiry takes effect
/// before the server job runs), and only when the Plan changes.
Stream<EffectivePlan> planOverTime(
  Stream<HouseholdPlanSummary> summaries, {
  DateTime Function() clock = DateTime.now,
}) {
  late StreamController<EffectivePlan> controller;
  StreamSubscription<HouseholdPlanSummary>? subscription;
  Timer? timer;
  EffectivePlan? last;

  void emit(HouseholdPlanSummary summary) {
    timer?.cancel();
    final now = clock();
    final plan = summary.at(now);
    if (plan != last) {
      last = plan;
      controller.add(plan);
    }
    // The next moment a source stops counting.
    DateTime? next;
    for (final source in summary.sources) {
      final end = source.expiresAt;
      if (end == null || !end.isAfter(now)) continue;
      if (next == null || end.isBefore(next)) next = end;
    }
    if (next != null) {
      // Capped: a web timer over ~24 days fires at once, so waits are split.
      final wait = next.difference(now);
      timer = Timer(
        wait > _maxPlanTimerWait ? _maxPlanTimerWait : wait,
        () => emit(summary),
      );
    }
  }

  controller = StreamController<EffectivePlan>(
    onListen: () {
      subscription = summaries.listen(
        emit,
        onError: controller.addError,
        onDone: () {
          timer?.cancel();
          unawaited(controller.close());
        },
      );
    },
    onPause: () => subscription?.pause(),
    onResume: () => subscription?.resume(),
    onCancel: () async {
      timer?.cancel();
      await subscription?.cancel();
    },
  );
  return controller.stream;
}
